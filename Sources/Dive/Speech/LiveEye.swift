import AppKit
import AVFoundation
import CoreImage
import DiveCore
import ScreenCaptureKit

/// The newest picture of the whole screen, kept fresh while OpenGlide listens. Nothing is saved, and a picture leaves this Mac only
/// during a talk. OpenGlide's own windows and password apps are left out by macOS itself.
@MainActor final class ScreenWatch {
    /// Counts up with each new picture.
    private(set) var count = 0
    private var newest: Glimpse?
    private var stream: SCStream?, output: Output?
    private var hidden = Set<pid_t>(), display = CGDirectDisplayID(0), starting = false

    private static func secrets() -> Set<pid_t> { Set(NSWorkspace.shared.runningApplications.filter { Look.secret($0.bundleIdentifier ?? "") }.map(\.processIdentifier)) }

    /// The newest picture, unless a password app came up after it was set which apps to leave out.
    var picture: Glimpse? { Self.secrets().isSubset(of: hidden) ? newest : nil }

    /// Watches the screen the front window is on. Safe to call at the start of every talk.
    func start() {
        guard #available(macOS 14, *), Look.allowed, !starting else { return }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let place = Look.windows().first { $0.pid == front }?.rect
        let wanted = place.flatMap { r in var id = CGDirectDisplayID(0), n = UInt32(0); return CGGetDisplaysWithPoint(CGPoint(x: r.midX, y: r.midY), 1, &id, &n) == .success && n > 0 ? id : nil } ?? CGMainDisplayID()
        if stream != nil, wanted == display, Self.secrets().isSubset(of: hidden) { return }
        stop(); starting = true
        Task { [weak self] in
            defer { self?.starting = false }
            guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false),
                  let screen = content.displays.first(where: { $0.displayID == wanted }) ?? content.displays.first, let self else { return }
            let out = content.applications.filter { $0.processID == getpid() || Look.secret($0.bundleIdentifier) }
            let setup = SCStreamConfiguration(), scale = min(2, 1440 / max(screen.frame.width, screen.frame.height, 1))
            setup.width = Int(screen.frame.width * scale); setup.height = Int(screen.frame.height * scale)
            setup.scalesToFit = true; setup.showsCursor = true; setup.queueDepth = 3
            setup.minimumFrameInterval = CMTime(value: 1, timescale: 3)
            let output = Output(area: screen.frame) { [weak self] g in Task { @MainActor in if let self, self.output?.area == g.area, self.stream != nil { self.newest = g; self.count += 1 } } }
            let stream = SCStream(filter: SCContentFilter(display: screen, excludingApplications: out, exceptingWindows: []), configuration: setup, delegate: nil)
            do {
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: output.queue)
                try await stream.startCapture()
            } catch { return }
            self.hidden = Set(out.map(\.processID)); self.display = screen.displayID
            self.output = output; self.stream = stream
        }
    }

    func stop() {
        newest = nil
        guard let old = stream else { return }
        stream = nil; output = nil
        Task { try? await old.stopCapture() }
    }

    private final class Output: NSObject, SCStreamOutput, @unchecked Sendable {
        let queue = DispatchQueue(label: "openglide.screen"), area: CGRect
        private let give: @Sendable (Glimpse) -> Void, context = CIContext()
        init(area: CGRect, give: @escaping @Sendable (Glimpse) -> Void) { self.area = area; self.give = give }

        func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
            guard type == .screen, let info = (CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
                  (info[.status] as? Int).flatMap(SCFrameStatus.init(rawValue:)) == .complete, let pixels = buffer.imageBuffer,
                  let jpeg = context.jpegRepresentation(of: CIImage(cvImageBuffer: pixels), colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                        options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.6]) else { return }
            // The model gives places from 0 to 1000 on both sides, whatever the real size is.
            give(Glimpse(jpeg: jpeg, width: 1000, height: 1000, area: area, whole: true))
        }
    }
}

/// A Gemini Live model that hears the owner and watches the screen while they talk, over one open connection.
/// It writes the first steps right after the last word, before the words are even written down.
@MainActor final class LiveEye {
    let watch = ScreenWatch()
    var key: String? { didSet { if key != oldValue { stop(); tired = [:]; told = false } } }
    var apps: () -> [String] = { [] }, names: () -> [String] = { [] }
    var onProblem: (String) -> Void = { _ in }
    /// Set by the self-test, which found out what works with the owner's key.
    var best: (model: String, way: LiveSight.Way)? { didSet { if best?.model != oldValue?.model || best?.way != oldValue?.way { close() } } }
    /// Counts the owner's turns. An answer belongs to one of them.
    private(set) var turn = 0
    /// Why the last turn gave nothing, as one word for the timing log.
    private(set) var trouble = ""
    /// The self-test gives its own picture.
    var fixed: Glimpse?
    /// Test mode only: another server.
    static var server: URL?

    private var session: URLSession?, socket: URLSessionWebSocketTask?, reader: Task<Void, Never>?
    private var codec = LiveSight(), isOpen = false, leaving = false, openedAt = 0.0, usedAt = 0.0
    private var using: (model: String, way: LiveSight.Way) = (LiveSight.models[0], .text)
    /// When a model may be tried again, and models that can only answer through the function.
    private var drops: [Double] = []
    private var tired: [String: Double] = [:], speakers = Set<String>(), rest = 0.0, told = false
    private var sound: [Float] = [], sent = 0, talking = false, finished = false
    /// This talk already has a turn, so more sound in it belongs to the same order.
    private var mid = false
    private var shown = -1, shownAt = 0.0
    private var reply: (turn: Int, out: AsyncThrowingStream<String, Error>.Continuation)?
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    var on: Bool { key?.isEmpty == false && now > rest }
    var connected: Bool { isOpen }
    var inUse: String { "\(using.model) \(using.way.rawValue)" }

    // MARK: the talk

    var hears: Bool { talking }

    /// All sound of this talk so far. `last` when the owner paused or let the key go. `words`: some of it was understood as words.
    func hear(_ samples: [Float], last: Bool, words: Bool = true) {
        guard on else { return }
        if samples.count < sent { clear() }
        // The turn is over. Only a talk that goes on starts another one.
        if finished { if last || samples.count <= sent { return }; finished = false }
        // A cough or a chair after an order must not end the answer to it, which is still being written.
        // All sound of a talk comes with each call, so nothing is lost by starting its turn a little later.
        if !talking, !mid, reply != nil, !words { return }
        if !talking { mid = true; talking = true; turn += 1; shown = -1; end(BrainError("The owner went on.")); codec.fresh(); wake(); if isOpen { begin() } }
        sound = samples
        push()
    }

    private func begin() { send(LiveWords.start); show() }

    private func push() {
        guard isOpen, talking else { return }
        while sent < sound.count { let to = min(sound.count, sent + 1600); send(LiveWords.sound(sound[sent..<to])); sent = to }
        show(); usedAt = now
    }

    /// A new picture, one a second at most.
    private func show(always: Bool = false) {
        if let fixed { if shown < 0 { shown = 0; send(LiveSight.picture(fixed.jpeg)) }; return }
        guard watch.count != shown, always || shown < 0 || now - shownAt >= 1, let g = watch.picture else { return }
        shown = watch.count; shownAt = now
        send(LiveSight.picture(g.jpeg))
    }

    /// The owner is done. `text` is the list of controls. Nil when nothing was heard over this connection.
    func finish(_ text: String) -> (lines: AsyncThrowingStream<String, Error>, picture: Glimpse?)? {
        guard talking, on else { return nil }
        guard isOpen else { trouble = "not connected"; return nil }
        push(); show(always: true)
        send(LiveSight.words(text)); send(LiveWords.end)
        talking = false; finished = true; trouble = ""
        let id = turn, limit = fixed == nil ? 2.5 : 8.0
        let lines = AsyncThrowingStream<String, Error> { reply = (id, $0) }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000))
            if let self, self.reply?.turn == id { self.trouble = "late"; self.end(BrainError("Gemini was too slow.")) }
        }
        return (lines, fixed ?? watch.picture)
    }

    private func end(_ error: Error? = nil) { let r = reply; reply = nil; if let error { r?.out.finish(throwing: error) } else { r?.out.finish() } }

    /// The talk is over. An answer that is still coming stays good.
    func clear() {
        // Noise, or words nobody waits for: end the turn, and leave its answer alone.
        if talking, isOpen { send(LiveWords.end) }
        talking = false; finished = false; mid = false; sound = []; sent = 0
    }

    // MARK: the connection

    /// Google ends a quiet connection after two minutes and any after about ten.
    func wake() {
        guard on, let key else { return }
        if socket != nil, reply != nil || talking && isOpen || (!leaving && now - usedAt < 100 && now - openedAt < 480) { return }
        close()
        guard let next = choice() else { rest = now + 300; return tell("Google's limit for the live screen is used up for now. Your AI goes on without it.") }
        using = next
        var request = LiveWords.request(key: key)
        if testing, let server = Self.server { request = URLRequest(url: server) }
        let session = URLSession(configuration: .ephemeral), socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = 16 << 20
        self.session = session; self.socket = socket; openedAt = now; usedAt = now
        socket.resume()
        send(LiveSight.setup(model: next.model, way: next.way, apps: apps(), names: names()))
        reader = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let text: String
                    switch try await socket.receive() {
                    case .string(let s): text = s
                    case .data(let d): text = String(decoding: d, as: UTF8.self)
                    @unknown default: continue
                    }
                    guard let self, self.socket === socket else { return }
                    self.received(text)
                } catch {
                    guard let self, self.socket === socket else { return }
                    return self.lost(socket.closeReason.map { String(decoding: $0, as: UTF8.self) } ?? "")
                }
            }
        }
    }

    private func choice() -> (model: String, way: LiveSight.Way)? {
        if let best, tired[best.model, default: 0] < now { return (best.model, speakers.contains(best.model) ? .tool : best.way) }
        return LiveSight.models.first { tired[$0, default: 0] < now }.map { ($0, speakers.contains($0) ? .tool : .text) }
    }

    private func send(_ text: String) { socket?.send(.string(text)) { _ in } }

    private func received(_ text: String) {
        for event in codec.read(text) {
            switch event {
            case .ready: isOpen = true; told = false; if talking { begin(); push() }
            // While the owner talks, words can only belong to the turn before.
            case .line(let line): if !talking { reply?.out.yield(line) }
            case .call(let id, let name): send(LiveSight.answer(id: id, name: name))
            case .ended: if !talking { end() }
            case .interrupted: break
            case .leaving: leaving = true
            }
        }
    }

    /// Closed by the server or the network. The words tell whether another model or way can work.
    private func lost(_ why: String) {
        let worked = isOpen, busy = talking
        lastRefusal = VoiceWire.scrub(why, key: key ?? "")
        close(); end(BrainError("The live screen connection ended."))
        trouble = "closed"
        switch LiveSight.refusal(why) {
        case .limit: tired[using.model] = now + 900
        case .way where !worked && using.way == .text: speakers.insert(using.model)
        case .model, .way: if !worked { tired[using.model] = now + 86400 }
        case .other: if !worked { rest = now + 60; tell("The live screen could not connect\(lastRefusal.isEmpty ? "" : ": \(lastRefusal.prefix(100))"). Your AI goes on without it.") }
        }
        // A connection that keeps failing gets a rest, whatever the reason.
        drops = drops.filter { now - $0 < 60 } + [now]
        if drops.count >= 6 { drops = []; rest = now + 120; tell("The live screen keeps losing its connection. Your AI goes on without it.") }
        // The self-test tries each way itself.
        if busy, best == nil || fixed == nil { sent = 0; wake() }
    }
    private(set) var lastRefusal = ""

    private func tell(_ text: String) { trouble = "limit"; if !told { told = true; onProblem(text) } }

    private func close() {
        reader?.cancel(); reader = nil
        let old = socket
        socket = nil; isOpen = false; leaving = false
        old?.cancel(with: .normalClosure, reason: nil)
        session?.finishTasksAndInvalidate(); session = nil
    }

    func stop() { end(CancellationError()); talking = false; finished = false; sound = []; sent = 0; close(); watch.stop() }
}

/// Finds out, with the owner's key, which Gemini Live model can do this, how fast it is and whether it hits the right place.
/// It shows Gemini a drawn picture and lets this Mac's voice say three orders. Nothing of the owner's screen or voice is in it.
@MainActor enum LiveEyeTest {
    struct Row: Codable { var model: String, way: String, right: Int, asked: Int, ms: Int?, said: [String], problem: String }

    private static let orders: [(say: String, right: (String) -> Bool)] = [
        ("Click the red circle.", { if case .point(let x, let y, _)? = Step.parse($0) { return abs(x - 750) < 90 && abs(y - 700) < 120 }; return false }),
        ("Save this please.", { Step.parse($0) == .click(2) }),
        ("Open the calendar.", { if case .open(let n)? = Step.parse($0) { return n.lowercased().contains("calendar") }; return false }),
    ]
    private static let list = [Target(role: "button", label: "Cancel"), Target(role: "button", label: "Save"), Target(role: "field", label: "Title")]

    private static func drawing() -> Data? {
        let size = NSSize(width: 1200, height: 750)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 750, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill(); NSRect(origin: .zero, size: size).fill()
        // Counted from the bottom: the red circle is at 750 from the left and 700 from the top, of 1000.
        for (color, x, y) in [(NSColor.systemRed, 900.0, 225.0), (.systemBlue, 300, 225), (.systemGreen, 600, 500)] { color.setFill(); NSBezierPath(ovalIn: NSRect(x: x - 60, y: y - 60, width: 120, height: 120)).fill() }
        for (word, x) in [("Cancel", 60.0), ("Save", 260)] {
            NSColor.lightGray.setFill(); NSRect(x: x, y: 660, width: 160, height: 56).fill()
            (word as NSString).draw(at: NSPoint(x: x + 40, y: 672), withAttributes: [.font: NSFont.systemFont(ofSize: 26), .foregroundColor: NSColor.black])
        }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.7])
    }

    /// The Mac's own voice in a file, never played. `by` names the voice.
    static func voice(_ text: String, by name: String? = nil) async -> [Float] {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("openglide-test-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: file) }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = (name.map { ["-v", $0] } ?? []) + ["-o", file.path, "--data-format=LEF32@16000", text]
        guard (try? p.run()) != nil else { return [] }
        for _ in 0..<200 where p.isRunning { try? await sleepMS(50) }
        guard let audio = try? AVAudioFile(forReading: file), let b = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length)),
              (try? audio.read(into: b)) != nil, let s = b.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: s, count: Int(b.frameLength)))
    }

    static func run(key: String, progress: (String) -> Void) async -> [Row] {
        guard let jpeg = drawing() else { return [] }
        // Each try uses the owner's free limit, so the first model that gets everything right quickly is enough.
        var sounds: [[Float]] = [], rows: [Row] = []
        for o in orders { sounds.append(await voice(o.say)) }
        for model in LiveSight.models {
            for way in LiveSight.Way.allCases {
                progress("Trying \(model)…")
                let eye = LiveEye()
                eye.key = key; eye.apps = { ["Calendar", "Notes", "Safari"] }
                eye.fixed = Glimpse(jpeg: jpeg, width: 1000, height: 1000, area: .zero, whole: true)
                eye.best = (model, way)
                var row = Row(model: model, way: way.rawValue, right: 0, asked: 0, ms: nil, said: [], problem: ""), times: [Int] = []
                for (i, o) in orders.enumerated() where !sounds[i].isEmpty {
                    eye.hear(Array(sounds[i].prefix(1600)), last: false)
                    for _ in 0..<160 where !eye.connected && eye.lastRefusal.isEmpty && eye.on { try? await sleepMS(50) }
                    guard eye.connected else { row.problem = eye.lastRefusal.isEmpty ? "no connection" : eye.lastRefusal; break }
                    // At the speed of a real voice.
                    for n in stride(from: 4800, to: sounds[i].count, by: 3200) { eye.hear(Array(sounds[i].prefix(n)), last: false); try? await sleepMS(200) }
                    eye.hear(sounds[i], last: false)
                    guard let a = eye.finish(Prompt.turn(app: "Drawing", targets: list, request: LiveSight.spoken, history: [])) else { row.problem = eye.trouble; break }
                    let from = ContinuousClock.now
                    var first: String?
                    do { for try await line in a.lines where !line.trimmingCharacters(in: .whitespaces).isEmpty { if first == nil { first = line; times.append(Int(from.duration(to: .now).ms)) } } } catch { row.problem = eye.lastRefusal.isEmpty ? eye.trouble : eye.lastRefusal }
                    row.asked += 1; row.said.append(String((first ?? "").prefix(80)))
                    if let first, o.right(first.trimmingCharacters(in: .whitespaces)) { row.right += 1 }
                    eye.clear()
                }
                eye.stop()
                if !times.isEmpty { row.ms = times.sorted()[times.count / 2] }
                rows.append(row)
                // The text way is the quicker one. The other is only for models that cannot do it.
                if row.right == orders.count { if row.ms ?? 9999 < 1500 { return rows }; break }
            }
        }
        return rows
    }

    static func best(_ rows: [Row]) -> Row? { rows.filter { $0.right > 0 }.min { ($0.right, -($0.ms ?? 9999)) > ($1.right, -($1.ms ?? 9999)) } }
}
