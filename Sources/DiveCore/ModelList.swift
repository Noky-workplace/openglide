import Foundation

/// The models a plan or server offers: the ones it recommends first, then every other one it can run.
public struct ModelList: Equatable, Sendable {
    public var main: [String]
    /// Models the plan hides from its own menu. They run, but may be slower or follow steps less well.
    public var other: [String]

    public init(main: [String] = [], other: [String] = []) { self.main = main; self.other = other }

    public var isEmpty: Bool { main.isEmpty && other.isEmpty }
    public var count: Int { main.count + other.count }

    /// One plain line when the chosen model is not a recommended one.
    public func note(for model: String) -> String? {
        let m = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return !m.isEmpty && other.contains(m) ? "\(m) is not a recommended model. Requests may be slower." : nil
    }

    /// Codex `model/list` rows, default first. Hidden rows go to `other`, except Codex's own review helpers, which cannot plan steps.
    public static func codex(_ rows: [[String: Any]]) -> ModelList {
        var main: [(String, Bool)] = [], other: [String] = []
        for row in rows {
            guard let name = row["model"] as? String ?? row["id"] as? String, !name.isEmpty else { continue }
            if row["hidden"] as? Bool == true {
                if !name.contains("review"), !other.contains(name) { other.append(name) }
            } else if !main.contains(where: { $0.0 == name }) { main.append((name, row["isDefault"] as? Bool == true)) }
        }
        return ModelList(main: main.filter(\.1).map(\.0) + main.filter { !$0.1 }.map(\.0), other: other.filter { o in !main.contains { $0.0 == o } })
    }
}

/// A prompt the owner pastes into their own AI (Claude Code, Codex or any assistant), so it can walk them through
/// setting up another model. Field and button names match the AI Model page exactly.
public enum SetupPrompt {
    public static let text = """
    Help me set up OpenGlide, a Mac app I control by voice, to use a different AI model. Walk me through it one step at a time and wait for me after each step.

    What OpenGlide needs:
    - A server that speaks the OpenAI chat completions format (it calls <Address>/chat/completions with streaming). For example: OpenAI (https://api.openai.com/v1), OpenRouter (https://openrouter.ai/api/v1), DeepSeek (https://api.deepseek.com), Qwen from Alibaba Cloud (https://dashscope-intl.aliyuncs.com/compatible-mode/v1 for Singapore, https://cn-hongkong.dashscope.aliyuncs.com/compatible-mode/v1 for Hong Kong, https://dashscope.aliyuncs.com/compatible-mode/v1 for mainland China; a key works only in its own region), Kimi (https://api.moonshot.cn/v1), GLM from Zhipu (https://open.bigmodel.cn/api/paas/v4), Doubao from Volcengine (https://ark.cn-beijing.volces.com/api/v3), MiniMax (https://api.minimax.cn/v1), or a local Ollama (http://localhost:11434/v1) or LM Studio (http://localhost:1234/v1) on this Mac.
    - For a free start, I can pick "Google Gemini" under "Provider" with a free key from https://aistudio.google.com/apikey (OpenGlide's address for it is https://generativelanguage.googleapis.com/v1beta/openai). Google may use what is sent on the free plan to improve its products.
    - A fast model that follows short instructions well. A model that can read images helps when "Look at pictures" is on.
    - If I have a ChatGPT plan instead, I can pick "ChatGPT plan" and choose a model under "Model". Models under "Other models" also work but may be slower.
    - If I have an Anthropic API key, I can pick "Claude API key (fast)" under "Provider" instead. It talks to Anthropic directly and has its own "API key" field with the same buttons.

    Where it goes in OpenGlide:
    1. Click the OpenGlide icon in the menu bar and choose "Show OpenGlide".
    2. Open the "AI Model" page.
    3. Under "Provider", choose "Google Gemini" for the free key, "API key" for another server on the internet, or "Local model" for Ollama or LM Studio on this Mac.
    4. Fill in the fields:
       - "Address": the base URL. The "Presets" button fills in OpenAI, OpenRouter, its free models, DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax, Ollama or LM Studio. It must start with https, except localhost.
       - "Model": the exact model name the server uses. The "Models" button loads the list.
       - "Hard requests": optional, a stronger model for hard requests. Empty means the same model.
       - "API key": only for "Google Gemini" and "API key". "Get a Key" opens the provider's key page. "Paste" fills it from my clipboard. "Test" checks the key for free.
    5. Click "Use This AI".

    Please help me:
    - Pick a provider and a model for my needs and budget.
    - Set up a local model, if I want one: the "Set Up" button under "Local model" installs Ollama and downloads a model.
    - Make an API key on the provider's website, if I need one.
    - Fix any error the "Test" button or OpenGlide shows.

    Important: never ask me to paste my API key into this chat, and never put it in a file or a command. I paste the key only into the "API key" field in OpenGlide, which keeps it in my macOS keychain.
    """

    /// The window's own language decides what the buttons are called and what the owner likes to read.
    public static func text(in language: Interface) -> String {
        guard language == .traditional || language == .simplified else { return text }
        let names = ["Show OpenGlide", "AI Model", "Provider", "API key", "Local model", "Address", "Presets", "Model", "Models", "Hard requests", "Get a Key", "Paste", "Test", "Set Up", "Use This AI"]
        return text + "\n\nAnswer me in \(language == .traditional ? "Traditional" : "Simplified") Chinese. My OpenGlide window is in Chinese too, so these are its names: "
            + names.map { "\"\($0)\" is \"\(Chinese.shared.text($0, language))\"" }.joined(separator: ", ") + "."
    }
}
