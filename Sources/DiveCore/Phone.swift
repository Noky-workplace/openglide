import Foundation

/// Orders from the owner's phone, through a Telegram bot of their own. This Mac asks Telegram for new messages, so nothing on the internet can
/// reach the Mac by itself. Only the one Telegram account that was paired may give orders. No network here, so tests can feed it.
public struct PhoneGate: Sendable {
    public enum Act: Equatable, Sendable {
        case paired(name: String)
        case order(String)
        /// It waited too long, such as while the Mac slept. The owner decides whether it still counts.
        case late(id: Int, text: String)
        case answer(question: Int, yes: Bool)
        case stop, screen, status, help
        /// Something that is not words, such as a photo or a voice message, or words someone else wrote.
        case unreadable(String)
    }
    /// A button that was pressed. Telegram shows it as busy until it is answered.
    public struct Seen: Equatable, Sendable {
        public var act: Act?, button: String?
    }

    /// The paired account. In a private chat the chat has the same number.
    public private(set) var owner: Int64?
    /// Good for one pairing, for ten minutes.
    public private(set) var code: String?
    private var codeUntil = Date.distantPast
    /// The newest updates that were dealt with, so none runs twice.
    private var done: [Int] = []
    private var kept: [(id: Int, text: String, at: Date)] = []
    /// Messages from anyone else since the start. They get no answer.
    public private(set) var strangers = 0

    /// Orders older than this are not run by themselves.
    public static let freshFor: TimeInterval = 90
    public static let codeFor: TimeInterval = 600, keptFor: TimeInterval = 900
    public static let longest = 1000

    public init(owner: Int64? = nil) { self.owner = owner }

    /// A new secret for the link in the QR code: 32 random bytes. Telegram allows 64 letters, digits, dashes and underscores.
    public mutating func offer(at now: Date) -> String {
        var random = SystemRandomNumberGenerator()
        let bytes = Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &random) })
        let made = bytes.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        code = made; codeUntil = now + Self.codeFor
        return made
    }
    public mutating func withdraw() { code = nil }
    public mutating func forget() { owner = nil; code = nil; kept = [] }

    /// One update from Telegram. Nil: nothing to do and nothing to say, which is also what every stranger gets.
    public mutating func read(_ update: [String: Any], at now: Date) -> Seen? {
        guard let id = Self.int(update["update_id"]).map(Int.init), !done.contains(id) else { return nil }
        done.append(id); if done.count > 200 { done.removeFirst(100) }
        if let press = update["callback_query"] as? [String: Any] { return pressed(press, at: now) }
        guard let m = update["message"] as? [String: Any], let from = m["from"] as? [String: Any], let who = Self.int(from["id"]), from["is_bot"] as? Bool != true,
              let chat = m["chat"] as? [String: Any], chat["type"] as? String == "private", Self.int(chat["id"]) == who else { return nil }
        let text = (m["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let owner else {
            // Only the code from this Mac's own window makes someone the owner. It works once.
            guard let code, now < codeUntil, Self.same(text, "/start " + code) else { strangers += 1; return nil }
            self.code = nil; self.owner = who
            return Seen(act: .paired(name: Self.name(from)))
        }
        guard who == owner else { strangers += 1; return nil }
        // Forwarded words are someone else's. They must never become an order by one careless tap.
        if m["forward_origin"] != nil || m["forward_date"] != nil || m["via_bot"] != nil { return Seen(act: .unreadable("I only take orders you write yourself, not forwarded messages.")) }
        guard !text.isEmpty else { return Seen(act: .unreadable(m["voice"] != nil ? "I can't hear voice messages yet. Use the microphone on your phone's keyboard, so your words arrive as text." : "I only read text.")) }
        if text.count > Self.longest { return Seen(act: .unreadable("That is too long. Use one or two sentences.")) }
        switch text.lowercased().split(separator: " ").first.map(String.init) ?? "" {
        case "/start", "/help": return Seen(act: .help)
        case "/stop": return Seen(act: .stop)
        case "/screen": return Seen(act: .screen)
        case "/status": return Seen(act: .status)
        case let c where c.hasPrefix("/"): return Seen(act: .help)
        default: break
        }
        if OpenTalk.kind(text) == .stop { return Seen(act: .stop) }
        // A message with no time counts as old.
        let sent = Self.int(m["date"]).map { Date(timeIntervalSince1970: Double($0)) } ?? .distantPast
        guard now.timeIntervalSince(sent) <= Self.freshFor else {
            kept.append((id, text, now)); if kept.count > 5 { kept.removeFirst() }
            return Seen(act: .late(id: id, text: text))
        }
        return Seen(act: .order(text))
    }

    private mutating func pressed(_ press: [String: Any], at now: Date) -> Seen? {
        guard let from = press["from"] as? [String: Any], let who = Self.int(from["id"]), let owner, who == owner else { strangers += 1; return nil }
        var seen = Seen(act: nil, button: press["id"] as? String)
        let parts = (press["data"] as? String ?? "").split(separator: ":").map(String.init), number = parts.count == 2 ? Int(parts[1]) : nil
        switch (parts.first, number) {
        case ("yes", let n?): seen.act = .answer(question: n, yes: true)
        case ("no", let n?): seen.act = .answer(question: n, yes: false)
        case ("late", let n?):
            kept.removeAll { now.timeIntervalSince($0.at) > Self.keptFor }
            if let i = kept.firstIndex(where: { $0.id == n }) { seen.act = .order(kept.remove(at: i).text) } else { seen.act = .unreadable("That order is too old now. Send it again.") }
        case ("screen", nil): seen.act = .screen
        case ("stop", nil): seen.act = .stop
        default: break
        }
        return seen
    }

    /// The same length of time for every wrong code, so nobody can guess it letter by letter.
    static func same(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }
    /// JSON numbers. True and false are not numbers here.
    static func int(_ v: Any?) -> Int64? { (v as? NSNumber).flatMap { $0 is Bool && "\($0)" != "0" && "\($0)" != "1" ? nil : $0.int64Value } }
    private static func name(_ from: [String: Any]) -> String {
        let full = [from["first_name"], from["last_name"]].compactMap { $0 as? String }.joined(separator: " ")
        return String((full.isEmpty ? from["username"] as? String ?? "your phone" : full).prefix(40))
    }
}

/// The messages to and from Telegram. The bot's token is part of every address, so no address may ever be shown or logged.
public enum PhoneWire {
    public static let host = "api.telegram.org"
    /// Seconds Telegram keeps a question for new messages open. An order arrives the moment it is sent, and an idle Mac asks once in a while.
    public static let hold = 50

    public static func valid(_ token: String) -> Bool { token.range(of: #"^[0-9]{5,20}:[A-Za-z0-9_-]{30,80}\z"#, options: .regularExpression) != nil }

    public static func call(_ method: String, _ body: [String: Any], token: String, base: String = "https://\(host)") -> URLRequest? {
        guard valid(token), let url = URL(string: "\(base)/bot\(token)/\(method)") else { return nil }
        var r = URLRequest(url: url, timeoutInterval: method == "getUpdates" ? Double(hold) + 15 : 20)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        return r
    }

    /// A picture as a file in a form.
    public static func photo(_ jpeg: Data, chat: Int64, caption: String, token: String, base: String = "https://\(host)") -> URLRequest? {
        guard valid(token), let url = URL(string: "\(base)/bot\(token)/sendPhoto") else { return nil }
        let line = "openglide-\(UUID().uuidString)"
        var r = URLRequest(url: url, timeoutInterval: 40), body = Data()
        func field(_ name: String, _ value: String) { body.append(Data("--\(line)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8)) }
        field("chat_id", "\(chat)"); field("caption", caption)
        body.append(Data("--\(line)\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"screen.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg); body.append(Data("\r\n--\(line)--\r\n".utf8))
        r.httpMethod = "POST"
        r.setValue("multipart/form-data; boundary=\(line)", forHTTPHeaderField: "Content-Type")
        r.httpBody = body
        return r
    }

    /// Plain text, with no formatting, so nothing from the screen can become a link with another name.
    public static func message(_ text: String, chat: Int64, buttons: [(String, String)] = []) -> [String: Any] {
        var out: [String: Any] = ["chat_id": chat, "text": String(text.prefix(3500)), "link_preview_options": ["is_disabled": true]]
        if !buttons.isEmpty { out["reply_markup"] = ["inline_keyboard": [buttons.map { ["text": $0.0, "callback_data": $0.1] }]] }
        return out
    }

    public static func link(bot: String, code: String) -> URL? { URL(string: "https://t.me/\(bot)?start=\(code)") }

    public enum Trouble: Equatable, Sendable {
        /// The token is wrong or was taken back.
        case refused
        /// Another program asks for this bot's messages.
        case taken
        case wait(Double)
    }
    /// What a failed answer means. `tries`: how many failed in a row.
    public static func trouble(status: Int, body: [String: Any], tries: Int) -> Trouble {
        if status == 401 || status == 404 { return .refused }
        if status == 409 { return .taken }
        if status == 429, let s = PhoneGate.int((body["parameters"] as? [String: Any])?["retry_after"]) { return .wait(Double(min(max(s, 1), 300))) }
        return .wait(min(60, pow(2, Double(min(tries, 6)))))
    }

    /// Kept together in the keychain, so no other program can change whose phone it is: the token, then the owner's number.
    public static func pack(token: String, owner: Int64?, name: String) -> String { [token, owner.map { "\($0)" } ?? "", name.replacingOccurrences(of: "\n", with: " ")].joined(separator: "\n") }
    public static func unpack(_ s: String) -> (token: String, owner: Int64?, name: String)? {
        let p = s.components(separatedBy: "\n")
        guard let t = p.first, valid(t) else { return nil }
        return (t, p.count > 1 ? Int64(p[1]) : nil, p.count > 2 ? p[2] : "")
    }
}
