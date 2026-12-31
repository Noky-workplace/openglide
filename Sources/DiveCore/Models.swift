import Foundation

/// Which AI plans the requests that simple commands cannot handle.
public struct ModelChoice: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case claude, chatgpt, local, api }
    public var kind: Kind
    public var address: String
    public var model: String
    /// Takes over for hard requests. Empty means the same model.
    public var strong: String

    public init(_ kind: Kind, address: String = "", model: String = "", strong: String = "") {
        self.kind = kind; self.address = address; self.model = model; self.strong = strong
    }

    /// Next turns a request may start early and throw away. A local model answers one at a time, so there it would only be in the way.
    /// Gemini's free plan counts requests per minute and per day, so there it depends on what is left, see `Allowance`.
    public var earlyTurns: Int { if isGemini { return Allowance.gemini.spare() ? 1 : 0 }; return switch kind { case .claude: 2; case .chatgpt: 2; case .api: 1; case .local: 0 } }
    /// Plans started while the owner is still talking. Each one costs usage, or slows a local model down.
    public var earlyPlans: Int { if isGemini { return Allowance.gemini.spare() ? 2 : 0 }; return switch kind { case .claude, .chatgpt: 6; case .api: 1; case .local: 0 } }

    /// A Claude plan model that thinks before each answer needs no second AI to think about hard orders.
    /// A plan the owner already pays for, with a small quick model for the first step.
    public var hasSmall: Bool { kind == .claude || kind == .chatgpt }
    /// The quickest GPT model of a ChatGPT plan (December 2026).
    public static let smallGPT = "gpt-6-luna"
    /// A small quick session with rules of its own.
    public func small(_ claude: String, folder: URL, rules: String, effort: String?) -> Brain {
        kind == .chatgpt ? CodexSession(model: Self.smallGPT, effort: "low", folder: folder, rules: rules, fast: true)
            : ClaudeSession(model: claude, quick: true, folder: folder, rules: rules, oneLine: true, effort: effort)
    }
    public var thinksFirst: Bool { let m = model.trimmingCharacters(in: .whitespaces); return !m.isEmpty && ClaudeSession.thinksFirst(m) }

    public static let presets: [(name: String, kind: Kind, address: String, model: String)] = [
        ("Ollama", .local, "http://localhost:11434/v1", ""), ("LM Studio", .local, "http://localhost:1234/v1", ""),
        ("OpenAI", .api, "https://api.openai.com/v1", ""), ("OpenRouter", .api, "https://openrouter.ai/api/v1", ""),
        // OpenRouter picks one of its free models for each request.
        ("OpenRouter, free models", .api, "https://openrouter.ai/api/v1", "openrouter/free"),
        ("DeepSeek", .api, "https://api.deepseek.com", "deepseek-flash"),
        // Alibaba's keys work only in the region they were made in.
        ("Qwen, Singapore", .api, "https://dashscope-intl.aliyuncs.com/compatible-mode/v1", "qwen3.8-flash"),
        ("Qwen, Hong Kong", .api, "https://cn-hongkong.dashscope.aliyuncs.com/compatible-mode/v1", "qwen3.8-flash"),
        ("Qwen, mainland China", .api, "https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen3.8-flash"),
        ("Kimi", .api, "https://api.moonshot.cn/v1", "kimi-k3.2-flash"),
        ("GLM", .api, "https://open.bigmodel.cn/api/paas/v4", "glm-5v-turbo"),
        ("Doubao", .api, "https://ark.cn-beijing.volces.com/api/v3", "doubao-seed-2-2-turbo-261215"),
        // The newer MiniMax models cannot skip thinking.
        ("MiniMax", .api, "https://api.minimax.cn/v1", "MiniMax-M3"),
        ("Gemini", .api, GeminiSession.address, GeminiSession.quickModel),
    ]

    /// The server to call. "Local" must be this Mac, and any other server must be encrypted,
    /// because the names on screen go there.
    public func server() throws -> URL {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)), let host = url.host?.lowercased(),
              let scheme = url.scheme?.lowercased(), url.user == nil, url.password == nil, url.query == nil, url.fragment == nil
        else { throw BrainError("That server address is not valid.") }
        let here = ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host)
        if kind == .local, !here { throw BrainError("A local model must run on this Mac, at localhost.") }
        guard scheme == "https" || (scheme == "http" && here) else { throw BrainError("The server address must start with https.") }
        return url
    }

    /// Claude with the owner's own Anthropic API key: Anthropic's own format, with the rules cached. Billed per token.
    public static func claudeKey(model: String = AnthropicSession.quickModel, strong: String = AnthropicSession.strongModel) -> ModelChoice {
        ModelChoice(.api, address: AnthropicSession.address, model: model, strong: strong)
    }
    public var isClaudeKey: Bool { kind == .api && (try? server()).map(AnthropicSession.serves) == true }

    /// Google Gemini with a free key from Google AI Studio.
    public static func gemini(model: String = GeminiSession.quickModel, strong: String = GeminiSession.strongModel) -> ModelChoice {
        ModelChoice(.api, address: GeminiSession.address, model: model, strong: strong)
    }
    public var isGemini: Bool { kind == .api && (try? server()).map(GeminiSession.serves) == true }

    /// Keys are saved per server, so a key never goes to another one.
    public var keyName: String? { (try? server()).flatMap { u in u.host.map { $0.lowercased() + (u.port.map { ":\($0)" } ?? "") } } }

    /// Three places: two quick ones and a strong one. Quick ones may be the same object when it can answer twice at once.
    public func brains(folder: URL, apps: [String], key: String?) throws -> (fast: Brain, spare: Brain, strong: Brain) {
        switch kind {
        case .claude:
            // Empty means the tested default. The owner can pick Opus or Haiku for the quick lanes in the OpenGlide window.
            let pick = model.trimmingCharacters(in: .whitespaces), hard = strong.trimmingCharacters(in: .whitespaces)
            let quick = pick.isEmpty ? ClaudeSession.quickModel : pick
            return (ClaudeSession(model: quick, quick: true, folder: folder, apps: apps),
                    ClaudeSession(model: quick, quick: true, folder: folder, apps: apps),
                    ClaudeSession(model: hard.isEmpty ? ClaudeSession.strongModel : hard, quick: false, folder: folder, apps: apps, deeper: ClaudeSession.thinksFirst(quick)))
        case .chatgpt:
            // Low effort in Codex's Fast mode, and medium for tangled orders only, see `CodexSession.effort`.
            let quick = CodexSession(model: model, effort: "low", folder: folder, apps: apps, fast: true)
            return (quick, quick, CodexSession(model: strong.isEmpty ? model : strong, effort: "high", folder: folder, apps: apps))
        case .api where isClaudeKey:
            guard let key, !key.isEmpty else { throw BrainError("Paste your Anthropic API key first.") }
            let pick = model.trimmingCharacters(in: .whitespaces), hard = strong.trimmingCharacters(in: .whitespaces)
            let quick = AnthropicSession(model: pick.isEmpty ? AnthropicSession.quickModel : pick, key: key, strong: false, apps: apps)
            return (quick, quick, AnthropicSession(model: hard.isEmpty ? AnthropicSession.strongModel : hard, key: key, strong: true, apps: apps))
        case .api where isGemini:
            guard let key, !key.isEmpty else { throw BrainError("Paste your free Gemini key first.") }
            let pick = model.trimmingCharacters(in: .whitespaces), hard = strong.trimmingCharacters(in: .whitespaces)
            let quick = pick.isEmpty ? GeminiSession.quickModel : pick
            let light = GeminiSession(model: quick, key: key, apps: apps)
            return (light, light, GeminiSession(model: hard.isEmpty ? quick : hard, fallback: quick, key: key, apps: apps))
        case .local, .api:
            let url = try server()
            if model.trimmingCharacters(in: .whitespaces).isEmpty { throw BrainError("Choose a model first.") }
            let quick = ServerSession(url, model: model, key: key, local: kind == .local, apps: apps)
            return (quick, quick, ServerSession(url, model: strong.isEmpty ? model : strong, key: key, local: kind == .local, apps: apps))
        }
    }
}

/// Turns pieces of a reply into whole lines and leaves out <think> blocks, whose words could look like steps.
struct Reply {
    private var text = "", thinking = false

    mutating func add(_ more: String) -> [String] {
        text += more
        var out: [String] = []
        while let cut = text.firstIndex(of: "\n") {
            if let line = keep(String(text[..<cut])) { out.append(line) }
            text = String(text[text.index(after: cut)...])
        }
        return out
    }

    mutating func end() -> [String] { defer { text = "" }; return text.isEmpty ? [] : keep(text).map { [$0] } ?? [] }

    private mutating func keep(_ line: String) -> String? {
        var rest = line[...], said = "", hid = false
        while true {
            if thinking {
                hid = true
                guard let end = rest.range(of: "</think>") else { break }
                thinking = false; rest = rest[end.upperBound...]
            } else if let start = rest.range(of: "<think>") {
                said += rest[..<start.lowerBound]; thinking = true; rest = rest[start.upperBound...]
            } else if let end = rest.range(of: "</think>") {
                // Some models leave out the opening mark.
                hid = true; said = ""; rest = rest[end.upperBound...]
            } else { said += rest; break }
        }
        return hid && said.trimmingCharacters(in: .whitespaces).isEmpty ? nil : said
    }
}
