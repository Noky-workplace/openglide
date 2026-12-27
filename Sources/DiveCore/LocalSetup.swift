import Foundation

/// The free AI that runs on this Mac: which Ollama model to download, and which installed model to use.
public enum LocalSetup {
    /// Best first. OpenGlide needs about 16K of context on top of the download, see `ServerSession.context`.
    static let preferred = ["qwen3.5:9b", "qwen3.5:4b", "qwen3.5", "gemma4", "qwen3:8b"]
    static let small = "qwen3.5:4b", large = "qwen3.5:9b"

    /// The larger model needs 16 GB of memory.
    public static func model(memory: UInt64) -> String { memory >= 16 * 1_073_741_824 ? large : small }

    /// The model to fill in from the ones a local server has. Models that only make embeddings cannot chat. Nil when none can.
    public static func pick(from names: [String]) -> String? {
        let chat = names.filter { $0.range(of: #"(?i)embed|bge-|minilm|rerank"#, options: .regularExpression) == nil }
        for want in preferred { if let hit = chat.first(where: { $0 == want || $0.hasPrefix(want + ":") || $0.hasPrefix(want + "-") }) { return hit } }
        return chat.first
    }

    /// A Terminal script that installs Ollama when it is missing, starts it and downloads the model. The owner sees every command.
    static func script(memory: UInt64) -> String {
        let model = model(memory: memory)
        return """
        #!/bin/zsh
        echo "OpenGlide: setting up a free AI model that runs on this Mac"
        echo "This downloads Ollama and the model \(model), several GB in all."
        export PATH="/opt/homebrew/bin:/usr/local/bin:/Applications/Ollama.app/Contents/Resources:$PATH"
        command -v ollama >/dev/null || curl -fsSL https://ollama.com/install.sh | sh
        command -v ollama >/dev/null || { echo "Ollama did not install. Get it from https://ollama.com/download, open it once, then press Set Up again."; exit 1; }
        up() { curl -fsS -o /dev/null http://localhost:11434/api/version 2>/dev/null; }
        up || open -a Ollama 2>/dev/null || (nohup ollama serve >/dev/null 2>&1 &)
        for i in {1..30}; do up && break; sleep 1; done
        up || { echo "Ollama did not start. Open the Ollama app, then press Set Up again."; exit 1; }
        ollama pull \(model) || { echo "The model did not download. Check your internet connection and free disk space, then press Set Up again."; exit 1; }
        echo; echo "Done. Go back to OpenGlide. You can close this window."
        """
    }
}
