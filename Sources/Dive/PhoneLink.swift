import AppKit
import Combine
import CoreImage.CIFilterBuiltins
import DiveCore
import IOKit.ps
import IOKit.pwr_mgt
import SwiftUI

/// Orders from the owner's phone through their own Telegram bot. This Mac asks Telegram for messages; nothing listens here.
/// Who may give orders is decided in PhoneGate. Every order takes the same way as a typed one, with the same safety checks.
@MainActor final class PhoneLink: ObservableObject {
    static let shared = PhoneLink()

    enum State: Equatable {
        case off, connecting
        /// The bot works. The phone that opens this link first becomes the owner's.
        case pairing(bot: String, link: URL)
        case linked(bot: String, name: String)
    }
    @Published private(set) var state = State.off
    /// Why it does not work now. Orders come through again by themselves when it is a lost connection.
    @Published private(set) var problem = ""
    /// The screen stays on while the Mac is plugged in, so it does not sleep or lock and the phone can reach it. Off at first.
    @Published var keepsAwake = UserDefaults.standard.bool(forKey: "phoneAwake") { didSet {
        if !testing { UserDefaults.standard.set(keepsAwake, forKey: "phoneAwake") }
        power()
    } }

    /// Test mode only: a stand-in for Telegram on this Mac.
    static var server = "https://" + PhoneWire.host
    private static let on = "phoneLink"

    private weak var engine: Engine?
    private var gate = PhoneGate(), token = "", name = "", bot = ""
    private var reader: Task<Void, Never>?, turn = 0
    private let net: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.waitsForConnectivity = false; c.timeoutIntervalForResource = 120
        return URLSession(configuration: c)
    }()
    private var bag = Set<AnyCancellable>()
    /// The requests the phone started, and how they ended.
    private var mine = Set<Int>(), results: [Int: (line: String, failed: Bool)] = [:]
    /// The number of the last question that went to the phone.
    private var asked = 0
    private var awake: IOPMAssertionID?, busy: NSObjectProtocol?

    init() {}
    /// For the --render-ui pictures.
    init(preview: State, problem: String = "") { state = preview; self.problem = problem }

    // MARK: on and off

    func start(_ engine: Engine) {
        self.engine = engine
        engine.onPhoneEnded = { [weak self] id, line, failed in if let self, self.mine.contains(id) { self.results[id] = (line, failed) } }
        engine.$question.sink { [weak self] q in if let q { self?.ask(q) } }.store(in: &bag)
        guard !testing, UserDefaults.standard.bool(forKey: Self.on) else { return }
        state = .connecting
        turn += 1
        let now = turn
        Task { [weak self] in
            // macOS can ask the owner before it gives the key to a new version. The app must not stand still meanwhile.
            let kept = await Task.detached { KeyStore.read(PhoneWire.host) }.value
            guard let self, now == self.turn else { return }
            guard let (token, owner, name) = kept.flatMap(PhoneWire.unpack) else { self.state = .off; self.problem = "The bot's token is not in the keychain. Paste it again."; return }
            self.gate = PhoneGate(owner: owner); self.token = token; self.name = name
            self.run()
        }
    }

    /// The owner pasted the token of their bot.
    func connect(_ typed: String) {
        let typed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PhoneWire.valid(typed) else { problem = "That is not a bot token. BotFather's message has it: numbers, a colon, then a long mix of letters."; return }
        close()
        gate = PhoneGate(); token = typed; name = ""
        do { try keep() } catch { problem = error.localizedDescription; token = ""; return }
        run()
    }

    /// Nobody can give orders any more, and the token leaves this Mac.
    func unlink() {
        close()
        gate.forget(); token = ""; name = ""; bot = ""; problem = ""; state = .off
        if !testing { KeyStore.remove(PhoneWire.host); UserDefaults.standard.set(false, forKey: Self.on) }
    }

    /// A new code, after the last one ran out.
    func offer() {
        guard gate.owner == nil, !bot.isEmpty else { return }
        let code = gate.offer(at: Date())
        if testing { try? code.write(to: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("phone-code.txt"), atomically: true, encoding: .utf8) }
        if let link = PhoneWire.link(bot: bot, code: code) { state = .pairing(bot: bot, link: link) }
    }

    private func close() {
        turn += 1
        reader?.cancel(); reader = nil
        if !mine.isEmpty { _ = engine?.voiceStop(mine) }
        mine = []; results = [:]
        power()
    }

    private func keep() throws {
        guard !testing else { return }
        try KeyStore.save(PhoneWire.pack(token: token, owner: gate.owner, name: name), for: PhoneWire.host)
        UserDefaults.standard.set(true, forKey: Self.on)
    }

    // MARK: asking Telegram

    private func run() {
        turn += 1; problem = ""; state = .connecting
        let now = turn
        reader?.cancel()
        reader = Task { [weak self] in
            var tries = 0, next: Int64?
            while !Task.isCancelled {
                guard let self, now == self.turn else { return }
                if self.bot.isEmpty || self.state == .connecting {
                    let me = await self.call("getMe")
                    guard now == self.turn, !Task.isCancelled else { return }
                    if let bot = (me.result as? [String: Any])?["username"] as? String {
                        self.bot = bot; self.problem = ""; tries = 0
                        if self.gate.owner == nil { self.offer() } else { self.state = .linked(bot: bot, name: self.name) }
                        self.power()
                    } else { tries += 1; if await self.failed(me, tries) { continue } else { return } }
                }
                var ask: [String: Any] = ["timeout": PhoneWire.hold, "allowed_updates": ["message", "callback_query"]]
                if let next { ask["offset"] = next }
                let got = await self.call("getUpdates", ask)
                guard now == self.turn, !Task.isCancelled else { return }
                guard let rows = got.result as? [[String: Any]] else { tries += 1; if await self.failed(got, tries) { continue } else { return } }
                if !self.problem.isEmpty { self.problem = "" }
                tries = 0
                self.power()
                for row in rows {
                    if let id = row["update_id"] as? NSNumber { next = max(next ?? 0, id.int64Value + 1) }
                    guard let seen = self.gate.read(row, at: Date()) else { continue }
                    // The next question to Telegram goes out at once, so "stop" gets through while an order runs.
                    Task { await self.act(seen, now) }
                }
            }
        }
    }

    /// Says why, and waits. False: trying again cannot help.
    private func failed(_ a: Answer, _ tries: Int) async -> Bool {
        switch PhoneWire.trouble(status: a.status, body: a.body, tries: tries) {
        case .refused:
            state = .off; problem = "Telegram did not accept this token. Copy it again from BotFather."; power()
            return false
        case .taken: problem = "Another program is using this bot. Make a new bot only for OpenGlide."; try? await sleepMS(20_000)
        case .wait(let seconds):
            if tries > 1 { problem = "No connection to Telegram. Trying again." }
            try? await sleepMS(Int(seconds * 1000))
        }
        return !Task.isCancelled
    }

    private struct Answer { var status = 0, body: [String: Any] = [:]; var result: Any? { status == 200 && body["ok"] as? Bool == true ? body["result"] : nil } }

    @discardableResult private func call(_ method: String, _ body: [String: Any] = [:]) async -> Answer {
        guard let r = PhoneWire.call(method, body, token: token, base: Self.server) else { return Answer(status: 401) }
        return await send(r)
    }
    /// The errors of a failed connection hold the address, and with it the token. Only the number of the answer goes on.
    private func send(_ r: URLRequest) async -> Answer {
        guard let (data, response) = try? await net.data(for: r) else { return Answer() }
        return Answer(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:])
    }

    private func tell(_ text: String, _ buttons: [(String, String)] = []) async {
        guard let chat = gate.owner else { return }
        let body = PhoneWire.message(tr(text), chat: chat, buttons: buttons.map { (tr($0.0), $0.1) })
        // One more try, so a result is not lost in a short gap.
        if await call("sendMessage", body).result == nil { try? await sleepMS(2000); await call("sendMessage", body) }
    }

    // MARK: what the phone wants

    private static let help = """
    Write what your Mac should do, such as “open Safari and search for ramen” or 打開備忘錄.
    /screen sends a picture of the screen
    /status says what is running
    /stop stops everything
    """

    private func act(_ seen: PhoneGate.Seen, _ now: Int) async {
        guard now == turn, let engine else { return }
        var toast = ""
        if case .answer(let n, let yes)? = seen.act {
            if n == asked, engine.question != nil, let by = engine.askedBy, mine.contains(by) { engine.reply(yes); toast = yes ? "Yes" : "No, not done" }
            else { toast = "That question is over." }
        }
        if let id = seen.button { Task { await call("answerCallbackQuery", toast.isEmpty ? ["callback_query_id": id] : ["callback_query_id": id, "text": tr(toast)]) } }
        switch seen.act {
        case nil, .answer?: return
        case .paired(let who)?:
            name = who
            do { try keep() } catch { problem = error.localizedDescription }
            state = .linked(bot: bot, name: who); power()
            await call("setMyCommands", ["commands": [["command": "screen", "description": tr("Picture of the screen")], ["command": "status", "description": tr("What is running")], ["command": "stop", "description": tr("Stop everything")]]])
            await tell("Your phone is linked to this Mac. Nobody else can give it orders.\n\n" + Self.help)
        case .help?: await tell(Self.help)
        case .unreadable(let why)?: await tell(why)
        case .status?: await tell(Self.blocked ?? (engine.voiceRunning == 0 ? "Nothing is running. Your Mac is ready." : engine.voiceStatus()))
        case .stop?: await tell(engine.phoneStop() ? "Stopped." : "Nothing was running.")
        case .screen?: await picture()
        case .late(let id, let text)?:
            await tell("Your Mac was not reachable when you sent this, so I did not do it: “\(text)”", [("Do it now", "late:\(id)")])
        case .order(let text)?: await order(text)
        }
    }

    /// Why nothing can be done on this Mac now.
    private static var blocked: String? {
        let s = CGSessionCopyCurrentDictionary() as? [String: Any] ?? [:]
        if s["CGSSessionScreenIsLocked"] as? Bool == true { return "Your Mac is on but locked, so nothing was done. I can't unlock it. You have to do that at the Mac." }
        if s["kCGSSessionOnConsoleKey"] as? Bool == false { return "Another user is signed in at your Mac now, so nothing was done." }
        if !AXIsProcessTrusted() { return "OpenGlide may not click or type on your Mac: Accessibility is off in System Settings." }
        return nil
    }

    private func order(_ text: String) async {
        guard let engine else { return }
        // A dark screen that is not locked comes back on. macOS needs a moment to say that it is locked after all.
        if CGDisplayIsAsleep(CGMainDisplayID()) != 0 {
            var id = IOPMAssertionID(0)
            IOPMAssertionDeclareUserActivity("OpenGlide: an order from the phone" as CFString, kIOPMUserActiveLocal, &id)
            try? await sleepMS(1500)
        }
        if let why = Self.blocked { return await tell(why) }
        if engine.question != nil {
            guard let by = engine.askedBy, mine.contains(by) else { return await tell("OpenGlide is waiting for a Yes or No at the Mac. Try again in a moment.") }
            if OpenTalk.approves(text) { return engine.reply(true) }
            if OpenTalk.refuses(text) { return engine.reply(false) }
        }
        let ids = engine.phoneOrder(text)
        guard !ids.isEmpty else { return await tell(engine.status.isEmpty ? "That did not start. Try again." : engine.status) }
        mine.formUnion(ids)
        let from = ContinuousClock.now
        var told = false
        while ids.contains(where: engine.voiceRunning) {
            try? await sleepMS(150)
            if !told, engine.question == nil, from.duration(to: .now) > .seconds(5) { told = true; await tell("Working on it: “\(text)”", [("Stop", "stop")]) }
        }
        let ends = ids.map { results.removeValue(forKey: $0) ?? ("Stopped.", true) }
        mine.subtract(ids)
        await tell(ends.map { ($0.failed ? "⚠️ " : "✅ ") + $0.line }.joined(separator: "\n"), Look.allowed ? [("Show screen", "screen")] : [])
    }

    /// A risky step of an order from the phone. The question also shows on the Mac, and either place can answer.
    private func ask(_ question: String) {
        guard let by = engine?.askedBy, mine.contains(by) else { return }
        asked += 1
        let n = asked
        Task { await tell("❓ " + question, [("Yes", "yes:\(n)"), ("No", "no:\(n)")]) }
    }

    /// Only when the owner asks for it. Password apps are left out, as in every picture.
    private func picture() async {
        if let why = Self.blocked { return await tell(why) }
        guard let chat = gate.owner else { return }
        do {
            let shot = try await Look.take(0, .infinite, whole: true)
            guard let r = PhoneWire.photo(shot.jpeg, chat: chat, caption: NSWorkspace.shared.frontmostApplication?.localizedName ?? "", token: token, base: Self.server) else { return }
            if await send(r).result == nil { await tell("The picture could not be sent. Try again.") }
        } catch { await tell(Look.allowed ? "macOS did not give me a picture." : "OpenGlide may not take pictures: switch on Screen Recording for it in System Settings on your Mac.") }
    }

    // MARK: staying reachable

    private static var pluggedIn: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let kind = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return kind as String == kIOPSACPowerValue
    }

    /// Looked at again after every answer from Telegram, about once a minute, so unplugging ends it.
    private func power() {
        let linked = if case .linked = state { true } else { false }
        if linked, busy == nil { busy = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Orders from the phone") }
        if !linked, let b = busy { ProcessInfo.processInfo.endActivity(b); busy = nil }
        let want = linked && keepsAwake && Self.pluggedIn
        if want, awake == nil {
            var id = IOPMAssertionID(0)
            if IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "OpenGlide: reachable from the phone" as CFString, &id) == kIOReturnSuccess { awake = id }
        } else if !want, let id = awake { IOPMAssertionRelease(id); awake = nil }
    }

    // MARK: test mode

    func test(_ base: String) { Self.server = base; connect("123456789:" + String(repeating: "t", count: 35)) }
}

/// The Phone page: make a bot, paste its token, scan the code.
struct PhonePage: View {
    @ObservedObject var phone: PhoneLink
    let asks: Bool
    @State private var token = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Phone").font(.pageTitle).accessibilityAddTraits(.isHeader)
            Text("Send orders to this Mac from anywhere, through Telegram.").font(.system(size: 13)).foregroundStyle(.secondary)
        }
        switch phone.state {
        case .off: setup
        case .connecting:
            SettingsSection("Connection") {
                SettingRow("Connecting to Telegram", symbol: "iphone", tint: .blue, detail: phone.problem.isEmpty ? nil : phone.problem) { ProgressView().controlSize(.small) }
                RowDivider(); cancel("Cancel")
            }
        case .pairing(let bot, let link): pairing(bot, link)
        case .linked(let bot, let name): linked(bot, name)
        }
    }

    @ViewBuilder private var setup: some View {
        SettingsSection("Set up once", footer: "The bot is yours alone and free. Its token stays in this Mac's keychain. Never send the token to anyone.") {
            SettingRow("1. Make a bot", symbol: "plus.bubble.fill", tint: .blue, detail: "In Telegram, send /newbot to BotFather and pick any name. It answers with a token.") {
                Button("Open BotFather") { NSWorkspace.shared.open(URL(string: "https://t.me/BotFather")!) }
            }
            RowDivider()
            SettingRow("2. Paste its token", symbol: "key.fill", tint: .orange) {
                SecureField("Token", text: $token, prompt: Text("123456789:AA…")).textFieldStyle(.roundedBorder).labelsHidden().frame(width: 200).onSubmit(connect)
                Button("Connect", action: connect).buttonStyle(.borderedProminent).tint(.dive).disabled(token.isEmpty)
            }
        }
        if !phone.problem.isEmpty { Notice(text: phone.problem) }
        privacy
    }

    @ViewBuilder private func pairing(_ bot: String, _ link: URL) -> some View {
        SettingsSection("3. Link your phone", footer: "The code works once, for ten minutes. The first phone that uses it becomes the only one that can give orders, so show it to nobody.") {
            VStack(spacing: Space.m) {
                if let code = Self.code(link) {
                    Image(nsImage: code).interpolation(.none).resizable().frame(width: 190, height: 190)
                        .padding(Space.m).background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityLabel("QR code that links your phone")
                }
                Text("Scan this with your phone's camera, then tap Start in Telegram.").font(.system(size: 13)).multilineTextAlignment(.center)
                HStack(spacing: Space.s) {
                    Button("New Code") { phone.offer() }
                    Button("Cancel") { phone.unlink() }
                }
            }
            .frame(maxWidth: .infinity).padding(Space.l)
        }
        if !phone.problem.isEmpty { Notice(text: phone.problem) }
        privacy
    }

    @ViewBuilder private func linked(_ bot: String, _ name: String) -> some View {
        SettingsSection("Connection") {
            SettingRow("Linked to \(name.isEmpty ? "your phone" : name)", symbol: "iphone", tint: .green, detail: "Write to @\(bot) in Telegram. Nobody else can give orders.") {
                Button("Unlink") { phone.unlink() }
            }
        }
        if !phone.problem.isEmpty { Notice(text: phone.problem) }
        SettingsSection("When you are away", footer: "OpenGlide can't wake a sleeping Mac or unlock a locked one. With this on, leave the lid open and the charger in. Anyone standing at the Mac can then use it too.") {
            ToggleRow(title: "Keep this Mac awake", symbol: "bolt.fill", tint: .orange, detail: "The screen stays on while the charger is in, so the Mac does not sleep or lock by itself.", isOn: $phone.keepsAwake)
            RowDivider()
            SettingRow("Risky steps", symbol: "hand.raised.fill", tint: .orange,
                       detail: asks ? "Your phone gets a Yes or No question first." : "Run without asking, as you chose under Actions & Safety.") {}
        }
        privacy
    }

    private var privacy: some View {
        Text("Your orders, OpenGlide's answers and the pictures you ask for go through Telegram, which can read them. Anyone who gets into your Telegram account can control this Mac, so turn on two-step verification there.")
            .font(.rowDetail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func cancel(_ title: String) -> some View { HStack { Spacer(); Button(title) { phone.unlink() } }.padding(Space.m) }
    private func connect() { let t = token; token = ""; phone.connect(t) }

    private static func code(_ link: URL) -> NSImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(link.absoluteString.utf8); f.correctionLevel = "M"
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        let rep = NSCIImageRep(ciImage: out), image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }
}
