import Foundation

/// Google Gemini in Google's own format, with a key from Google AI Studio. That key works without a payment card, within daily limits.
/// Google's OpenAI-style address does not take the newer keys that start with "AQ.", so requests go to its own one.
/// Each request stands alone, so one object can answer several at once.
public final class GeminiSession: Brain, @unchecked Sendable {
    /// Kept in the form older settings use. Only its host is read.
    public static let address = "https://generativelanguage.googleapis.com/v1beta/openai"
    static let root = URL(string: "https://generativelanguage.googleapis.com/v1beta")!
    /// Flash-Lite has by far the largest free allowance: about 500 requests a day in December 2026, against about 20 for the larger Flash models.
    public static let quickModel = "gemini-3.5-flash-lite", strongModel = "gemini-3.8-flash"

    private let model: String, fallback: String?, key: String, system: String
    private let net: URLSession, door = Preconnect()
    private let lock = NSLock()
    private var work: [UUID: Task<Void, Never>] = [:]

    public static func serves(_ server: URL) -> Bool { server.host?.lowercased() == "generativelanguage.googleapis.com" }

    /// `fallback` answers when the free allowance of `model` is used up.
    public init(model: String, fallback: String? = nil, key: String, apps: [String] = [], configuration: URLSessionConfiguration = .ephemeral) {
        self.model = Self.plainName(model); self.key = key
        self.fallback = fallback.map(Self.plainName).flatMap { $0 == Self.plainName(model) ? nil : $0 }
        system = Prompt.instructions(apps: apps)
        configuration.urlCache = nil; configuration.httpShouldSetCookies = false
        configuration.timeoutIntervalForRequest = 45
        configuration.timeoutIntervalForResource = 90
        net = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    }
    deinit { net.invalidateAndCancel() }

    /// Google lists names as "models/gemini-...".
    static func plainName(_ s: String) -> String {
        let name = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.hasPrefix("models/") ? String(name.dropFirst(7)) : name
    }

    /// Nothing to load, and a request would count toward the daily limit.
    public func warm() {}
    public func wake() { door.open(Self.root, net) }
    public func stop() { lock.lock(); let all = work.values; work = [:]; lock.unlock(); all.forEach { $0.cancel() } }

    public func lines(for turn: String, picture: Glimpse?) -> AsyncThrowingStream<String, Error> {
        let (stream, out) = AsyncThrowingStream<String, Error>.makeStream()
        let id = UUID()
        lock.lock()
        work[id] = Task { [weak self] in
            do { try await self?.ask(turn, picture) { out.yield($0) }; out.finish() } catch { out.finish(throwing: ServerSession.plain(error)) }
            self?.forget(id)
        }
        let task = work[id]
        lock.unlock()
        out.onTermination = { if case .cancelled = $0 { task?.cancel() } }
        return stream
    }

    private func forget(_ id: UUID) { lock.lock(); work[id] = nil; lock.unlock() }

    /// The free allowance is used up, before any step ran.
    private struct Spent: Error {}

    private func ask(_ turn: String, _ picture: Glimpse?, _ say: (String) -> Void) async throws {
        let used = "Gemini's free limit is used up. Wait a minute and try again. If it still fails, the daily limit is reached and starts again at midnight Pacific time."
        do { try await once(model, turn, picture, say) } catch is Spent {
            guard let fallback else { throw BrainError(used) }
            do { try await once(fallback, turn, picture, say) } catch is Spent { throw BrainError(used) }
        }
    }

    private func once(_ model: String, _ turn: String, _ picture: Glimpse?, _ say: (String) -> Void) async throws {
        var link = URLComponents(url: Self.root.appendingPathComponent("models/\(model):streamGenerateContent"), resolvingAgainstBaseURL: false)!
        link.queryItems = [URLQueryItem(name: "alt", value: "sse")]
        var r = URLRequest(url: link.url!)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        r.httpBody = try JSONSerialization.data(withJSONObject: Self.body(model: model, system: system, turn: turn, picture: picture))
        door.used()
        Allowance.gemini.sent()
        let (bytes, answer) = try await net.bytes(for: r)
        defer { door.used() }
        // Google's own words are not shown: they can repeat part of a key.
        switch (answer as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: break
        case 400: throw BrainError("Gemini did not take the request. Check the key and the model name.")
        case 401, 403: throw BrainError("Gemini did not accept the key.")
        case 404: throw BrainError("Gemini does not have the model \(model).")
        case 429: Allowance.gemini.refused(); throw Spent()
        case 500, 503: throw BrainError("Gemini is busy. Try again in a moment.")
        case let code: throw BrainError("Gemini answered with error \(code).")
        }
        var reply = Reply(), ended = false
        for try await line in bytes.lines {
            guard line.hasPrefix("data:"), let row = try? JSONSerialization.jsonObject(with: Data(line.dropFirst(5).utf8)) as? [String: Any] else { continue }
            if row["error"] != nil { throw BrainError("Gemini stopped with an error.") }
            if (row["promptFeedback"] as? [String: Any])?["blockReason"] != nil { throw BrainError("Gemini refused this request.") }
            guard let first = (row["candidates"] as? [[String: Any]])?.first else { continue }
            for part in (first["content"] as? [String: Any])?["parts"] as? [[String: Any]] ?? [] where part["thought"] as? Bool != true {
                if let more = part["text"] as? String { reply.add(more).forEach(say) }
            }
            if let why = first["finishReason"] as? String {
                guard why == "STOP" else { throw BrainError(why == "MAX_TOKENS" ? "The AI model's answer was cut off." : "Gemini refused this request.") }
                ended = true
            }
        }
        // Half a line must never run as a step.
        guard ended else { throw BrainError("The AI model's answer broke off.") }
        reply.end().forEach(say)
    }

    static func body(model: String, system: String, turn: String, picture: Glimpse?) -> [String: Any] {
        var parts: [[String: Any]] = [["text": turn]]
        if let picture { parts.append(["inlineData": ["mimeType": "image/jpeg", "data": picture.base64]]) }
        // Thinking counts toward the limit, so it is higher than a plan needs.
        var config: [String: Any] = ["maxOutputTokens": 8_192]
        if let level = thinking(model) { config["thinkingConfig"] = ["thinkingLevel": level] }
        return ["systemInstruction": ["parts": [["text": system]]], "contents": [["role": "user", "parts": parts]], "generationConfig": config]
    }

    /// The least thinking each known model takes. Others keep Google's default.
    static func thinking(_ model: String) -> String? {
        switch model {
        case "gemini-3.5-flash-lite", "gemini-3.6-flash": "minimal"
        case "gemini-3.8-flash": "low"
        default: nil
        }
    }

    // MARK: the picker

    private static func list(key: String?, timeout: TimeInterval, configuration: URLSessionConfiguration) async throws -> (code: Int, names: [String]) {
        configuration.timeoutIntervalForRequest = timeout
        configuration.urlCache = nil; configuration.httpShouldSetCookies = false
        let net = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        defer { net.finishTasksAndInvalidate() }
        var link = URLComponents(url: root.appendingPathComponent("models"), resolvingAgainstBaseURL: false)!
        link.queryItems = [URLQueryItem(name: "pageSize", value: "1000")]
        var r = URLRequest(url: link.url!)
        if let key { r.setValue(key, forHTTPHeaderField: "x-goog-api-key") }
        let (data, answer) = try await net.data(for: r)
        let rows = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["models"] as? [[String: Any]] ?? []
        let chat = rows.filter { ($0["supportedGenerationMethods"] as? [String])?.contains("generateContent") ?? true }
        return ((answer as? HTTPURLResponse)?.statusCode ?? 0, chat.compactMap { ($0["name"] as? String).map(plainName) }.sorted())
    }

    static func models(key: String?, timeout: TimeInterval, configuration: URLSessionConfiguration) async throws -> [String] {
        do {
            let found = try await list(key: key, timeout: timeout, configuration: configuration)
            guard found.code == 200 else { throw BrainError("Gemini did not list its models. Check the key.") }
            return found.names
        } catch { throw ServerSession.plain(error) }
    }

    /// Reads the model list, which is free and does not count toward the daily limit.
    static func check(key: String?, model: String, timeout: TimeInterval, configuration: URLSessionConfiguration) async -> KeyCheck {
        guard let key = key?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return KeyCheck(ok: false, line: "Type or paste a key first.") }
        do {
            let found = try await list(key: key, timeout: timeout, configuration: configuration)
            // Google answers 400 to a key it does not know.
            if found.code == 400 { return KeyCheck(ok: false, line: "The server did not accept this key.") }
            if let bad = ServerSession.refusal(found.code) { return KeyCheck(ok: false, line: bad) }
            let wanted = plainName(model)
            if !wanted.isEmpty, !found.names.isEmpty, !found.names.contains(wanted) { return KeyCheck(ok: false, line: "The key works, but Gemini has no model \(wanted.prefix(60)).") }
            return KeyCheck(ok: true, line: wanted.isEmpty || found.names.isEmpty ? "The key works." : "The key works and the model is there.")
        } catch {
            return KeyCheck(ok: false, line: KeyHelp.scrub(ServerSession.plain(error).localizedDescription, key: key))
        }
    }
}

/// Whether there is room in a free plan to start a plan early and maybe throw it away.
/// Google allows about 15 requests a minute, and half of that stays free for real requests.
public final class Allowance: @unchecked Sendable {
    static let gemini = Allowance()
    static let perMinute = 7, pause: TimeInterval = 3600
    private let lock = NSLock()
    private var times: [TimeInterval] = [], until: TimeInterval = 0

    func sent(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) { lock.withLock { times = times.filter { now - $0 < 60 } + [now] } }
    /// Google said the limit is reached. It may be the daily one, so nothing starts early for an hour.
    func refused(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) { lock.withLock { until = now + Self.pause } }
    func spare(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool { lock.withLock { now >= until && times.filter { now - $0 < 60 }.count < Self.perMinute } }
}
