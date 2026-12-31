import Foundation

/// Swap this to use another brain.
public protocol Brain: AnyObject {
    func lines(for turn: String, picture: Glimpse?) -> AsyncThrowingStream<String, Error>
    func warm()
    func stop()
    /// Drops a picture that is still part of the conversation.
    func forget()
    /// The owner starts to talk: get a sleeping connection ready. Free, and safe to call often.
    func wake()
    /// Reads a turn in ahead of time and answers nothing, so the real one with the same beginning starts sooner. Only where that is free.
    func prime(_ turn: String)
    /// Ends a `prime` that is no longer of use.
    func unprime()
    /// Nothing is being answered, so a question starts at once. One that answers several at a time is always idle.
    var idle: Bool { get }
}
public extension Brain {
    func forget() {}
    func wake() {}
    func prime(_ turn: String) {}
    func unprime() {}
    var idle: Bool { true }
    func lines(for turn: String) -> AsyncThrowingStream<String, Error> { lines(for: turn, picture: nil) }
}

public struct BrainError: LocalizedError {
    public let errorDescription: String?
    public init(_ s: String) { errorDescription = s }
}

/// The plan or server refused the chosen model. Trying again cannot help, so it is not a BrainError.
public struct ModelRejected: LocalizedError, Equatable {
    public let model: String?
    public init(model: String?) { self.model = model }
    public var errorDescription: String? {
        "Your ChatGPT plan does not offer \(model.map { "the model \($0)" } ?? "this model"). Pick another one in AI Model."
    }
}

/// A warm `claude` process on the owner's own Claude Code login. It gets no
/// tools, no MCP servers and no settings: it can only return text.
public final class ClaudeSession: Brain, @unchecked Sendable {
    public typealias Reply = AsyncThrowingStream<String, Error>.Continuation
    /// The quick lanes. Haiku 5.5 can write its first step sooner, but on the on-screen bench (2026-12-21) it took two rounds for each
    /// sum that Sonnet 5.5 did in one, and got one wrong. Offline it planned 19 of 30 sums right, Sonnet 30 of 30.
    /// Opus 5.6 at low effort, with a picture of real screens, planned 17 of 17 orders without a clear mistake on the owner's Mac (2026-12-28, one run each)
    /// and was quicker than Opus 5.5: 1.6 against 2.0 seconds to the first words, median. Sonnet 5.5 took 1.3 seconds and got one wrong.
    public static let quickModel = "claude-sonnet-5-5", strongModel = "claude-opus-5-6"
    /// Only these can answer without thinking first. Every other model runs at low effort in the quick lanes.
    static func thinksFirst(_ model: String) -> Bool { !(model.hasPrefix("claude-sonnet-5-5") || model.hasPrefix("claude-haiku-")) }
    /// The effort for Claude Code. Nil leaves it alone, because thinking is off. A quick lane that already runs a strong model
    /// hands hard requests to the same model with more thought.
    static func effort(_ model: String, quick: Bool, deeper: Bool) -> String? { quick ? (thinksFirst(model) ? "low" : nil) : (deeper ? "medium" : "low") }
    public let model: String
    private let quick: Bool, effort: String?
    private let folder: URL
    private let system: String
    private let queue = DispatchQueue(label: "dive.claude")
    private var process: Process?
    private var input: FileHandle?
    private var buffer = Data()
    private var text = ""
    private(set) var turns = 0
    private var turnID = 0
    private var answers = 0
    private var lastWord = ContinuousClock.now
    private var reply: Reply?
    private var busy = false
    private var stale = false
    /// For a small model that writes one step line. An answer in sentences makes the next ones sentences too, so then a clean conversation starts.
    private let oneLine: Bool
    private var first: String?
    /// Why an answer was slow, in numbers only: ms to Claude's first sign of life and to the first words, tokens read, read from the cache, and written.
    private var facts: [String: Int] = [:], askedAt = ContinuousClock.now
    public var lastFacts: [String: Int] { queue.sync { facts } }
    private var limit: Int?
    private var waiting: [(String, Glimpse?, Reply, UUID)] = []

    public init(model: String, quick: Bool, folder: URL, apps: [String] = [], deeper: Bool = false, rules: String? = nil, oneLine: Bool = false, effort own: String? = nil) {
        self.model = model; self.quick = quick; self.oneLine = oneLine; effort = own ?? Self.effort(model, quick: quick, deeper: deeper); self.folder = folder; system = rules ?? Prompt.instructions(apps: apps)
    }

    public static func executable() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let nvm = "\(home)/.nvm/versions/node"
        let node = ((try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? []).sorted().reversed().map { "\(nvm)/\($0)/bin" }
        return (["\(home)/.local/bin", "\(home)/.claude/local", "/opt/homebrew/bin", "/usr/local/bin", "\(home)/.npm-global/bin", "\(home)/.bun/bin", "\(home)/.volta/bin"] + node)
            .map { $0 + "/claude" }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// The owner's plan login only. API keys and other Claude settings stay out, so no request is billed to a key.
    /// A login kept in another folder, or a long-lived plan token, still works. An npm install finds its node.
    /// The owner's own opt-out of Claude Code's non-essential traffic is kept, and private mode turns it on.
    static func environment(_ path: String, privateMode: Bool = Privacy.current,
                            from base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        let keep: Set<String> = ["CLAUDE_CONFIG_DIR", "CLAUDE_CODE_OAUTH_TOKEN", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"]
        var env = base.filter { keep.contains($0.key) || (!$0.key.hasPrefix("CLAUDE") && !$0.key.hasPrefix("ANTHROPIC")) }
        if privateMode { env.merge(Privacy.quietClaude) { _, quiet in quiet } }
        let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().deletingLastPathComponent().path
        env["PATH"] = "\((path as NSString).deletingLastPathComponent):\(real):/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        return env
    }

    /// The first turn of a session is slow, so spend it before it is needed.
    public func warm() {
        let stream = lines(for: "App: none\nTargets:\n(none)\nRequest: reply done")
        Task { do { for try await _ in stream {} } catch {} }
    }

    public func lines(for turn: String, picture: Glimpse?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { out in
            let id = UUID()
            // A turn nobody waits for any more is not sent. One that already runs ends by itself.
            out.onTermination = { [weak self] end in
                guard case .cancelled = end, let self else { return }
                self.queue.async { self.waiting.removeAll { $0.3 == id } }
            }
            queue.async { self.waiting.append((turn, picture, out, id)); self.next() }
        }
    }

    public var idle: Bool { queue.sync { !busy && waiting.isEmpty } }
    public func stop() { queue.async { self.teardown(nil) } }

    /// How many turns one conversation may hold. A new process needs about 3 seconds before its first answer, so a long one is
    /// renewed between requests, and in the middle of a request only as a last resort.
    static let long = 8, longest = 24

    /// A request ended. A conversation keeps its screens and pictures, so after some turns start a clean one.
    public func forget() {
        queue.async {
            guard self.turns >= (self.oneLine ? Self.longest - 4 : Self.long) else { return }
            self.stale = true
            if !self.busy { self.renew() }
        }
    }

    private func renew() {
        let old = process
        process = nil; input = nil
        old?.terminate()
        if waiting.isEmpty { warm() }
    }

    private func next() {
        guard !busy, !waiting.isEmpty else { return }
        let (turn, picture, out, _) = waiting.removeFirst()
        do { try start() } catch { out.finish(throwing: error); return next() }
        busy = true; text = ""; first = nil; turns += 1; reply = out
        turnID += 1; answers = 0; lastWord = .now; askedAt = .now; facts = ["turn": turns]; if let limit { facts["plan_limit"] = limit }
        watch(turnID, slow: picture != nil)
        let content: Any = picture.map { [["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": $0.base64]], ["type": "text", "text": turn]] as [[String: Any]] } ?? turn
        let message: [String: Any] = ["type": "user", "message": ["role": "user", "content": content]]
        do {
            var data = try JSONSerialization.data(withJSONObject: message)
            data.append(10)
            try input?.write(contentsOf: data)
        } catch { teardown(BrainError("Claude stopped. Try again.")) }
    }

    /// A stalled reply ends the request. Late steps must never run on a changed screen.
    private func watch(_ id: Int, slow: Bool) {
        queue.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.busy, self.turnID == id else { return }
            // The first turn of a fresh process is slower.
            let limit: Duration = self.quick && self.effort != nil ? .seconds(30) : self.quick ? (self.turns <= 1 || slow ? .seconds(20) : .seconds(12)) : .seconds(60)
            if self.lastWord.duration(to: .now) < limit { return self.watch(id, slow: slow) }
            self.teardown(BrainError("Claude took too long, so I stopped. Try again."))
            if !self.busy, self.waiting.isEmpty { self.warm() }
        }
    }

    private func start() throws {
        if process?.isRunning == true { return }
        guard let path = Self.executable() else { throw BrainError("Claude Code is not installed. Install it and sign in, or choose another AI model in the OpenGlide window.") }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let p = Process(), stdin = Pipe(), stdout = Pipe()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = ["-p", "--model", model, "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                       "--include-partial-messages", "--tools", "", "--strict-mcp-config", "--setting-sources", "",
                       "--disable-slash-commands", "--no-session-persistence", "--system-prompt", system]
            + (effort.map { ["--effort", $0] } ?? [])
        var env = Self.environment(path)
        if effort == nil { env["MAX_THINKING_TOKENS"] = "0" }
        p.environment = env
        p.currentDirectoryURL = folder
        p.standardInput = stdin; p.standardOutput = stdout; p.standardError = FileHandle.nullDevice
        _ = fcntl(stdin.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        stdout.fileHandleForReading.readabilityHandler = { [weak self, weak p] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            self?.queue.async {
                guard let self, let p, p === self.process else { return }
                if data.isEmpty {
                    self.teardown(BrainError("Claude stopped. Open Claude Code and check you are signed in."))
                } else { self.read(data) }
            }
        }
        buffer = Data(); turns = 0; stale = false
        try p.run()
        process = p; input = stdin.fileHandleForWriting
    }

    private func teardown(_ error: Error?) {
        let old = process
        process = nil; input = nil; busy = false
        if old?.isRunning == true { old?.terminate() }
        reply?.finish(throwing: error ?? CancellationError()); reply = nil
        if error == nil {
            waiting.forEach { $0.2.finish(throwing: CancellationError()) }
            waiting = []
        } else { next() }
    }

    private func say(_ line: String) {
        let plain = line.trimmingCharacters(in: .whitespaces)
        if first == nil, !plain.isEmpty { first = plain }
        reply?.yield(line)
    }

    private func read(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 10) {
            let line = Data(buffer[buffer.startIndex..<end])
            buffer = Data(buffer[buffer.index(after: end)...])
            guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            switch event["type"] as? String {
            case "stream_event":
                // A second answer in one turn is a retry. Its steps may already have run.
                if (event["event"] as? [String: Any])?["type"] as? String == "message_start" {
                    answers += 1
                    facts["start_ms"] = Int(askedAt.duration(to: .now) / .milliseconds(1))
                    if let u = ((event["event"] as? [String: Any])?["message"] as? [String: Any])?["usage"] as? [String: Any] {
                        for (k, name) in [("input_tokens", "new"), ("cache_read_input_tokens", "cached"), ("cache_creation_input_tokens", "to_cache")] { facts[name] = u[k] as? Int }
                    }
                    if answers > 1 { return teardown(BrainError("Claude's reply broke off, so I stopped. Try again.")) }
                }
                if let u = (event["event"] as? [String: Any])?["usage"] as? [String: Any], let n = u["output_tokens"] as? Int { facts["written"] = n }
                // The answer ended whole. The line that closes the turn can come a quarter of a second later, so the last step does not wait for it.
                if let e = event["event"] as? [String: Any], e["type"] as? String == "message_delta", (e["delta"] as? [String: Any])?["stop_reason"] as? String == "end_turn", !text.isEmpty { say(text); text = "" }
                guard let delta = (event["event"] as? [String: Any])?["delta"] as? [String: Any],
                      delta["type"] as? String == "text_delta", let more = delta["text"] as? String else { continue }
                if facts["words_ms"] == nil { facts["words_ms"] = Int(askedAt.duration(to: .now) / .milliseconds(1)) }
                text += more; lastWord = .now
                while let cut = text.firstIndex(of: "\n") {
                    say(String(text[..<cut]))
                    text = String(text[text.index(after: cut)...])
                }
            case "system" where event["subtype"] as? String == "api_retry":
                // Claude Code waits and asks again by itself, for example while Claude is overloaded. Numbers only, no text.
                facts["retries", default: 0] += 1
                if let n = event["error_status"] as? Int { facts["retry_status"] = n }
                if let n = event["retry_delay_ms"] as? NSNumber { facts["retry_wait_ms", default: 0] += n.intValue }
            case "rate_limit_event":
                // How near the plan is to its limit: 0 allowed, 1 nearly used up, 2 used up.
                PlanUse.claude.read(event)
                if let info = event["rate_limit_info"] as? [String: Any], let s = info["status"] as? String { limit = s == "allowed" ? 0 : s == "allowed_warning" ? 1 : 2; facts["plan_limit"] = limit }
            case "result":
                if event["is_error"] as? Bool == true {
                    reply?.finish(throwing: BrainError("Claude: \((event["result"] as? String ?? "request failed").prefix(160))"))
                } else {
                    if !text.isEmpty { say(text) }
                    if oneLine, let first, Step.parse(first) == nil, first.lowercased() != "wait" { stale = true }
                    reply?.finish()
                }
                reply = nil; busy = false
                // Old target lists only add delay and cost. Start clean.
                if turns >= Self.longest || stale { renew() }
                next()
            default: continue
            }
        }
    }
}
