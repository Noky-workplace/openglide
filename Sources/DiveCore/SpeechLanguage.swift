import Foundation

/// The language OpenGlide listens in. Apple's on-device dictation hears it while the owner talks,
/// and Parakeet or SenseVoice, when installed for it, writes the final words. Either way the audio stays on this Mac, unless AI listening is on: then Gemini hears it.
public struct SpeechLanguage: Hashable, Sendable, Identifiable {
    /// A BCP-47 tag, such as cs-CZ.
    public let id: String
    /// The language's name in that language.
    public let name: String
    public init(_ id: String, _ name: String) { self.id = id; self.name = name }

    /// The model that hears this language on this Mac. Parakeet v2 hears English only, v3 hears 25 European languages.
    /// SenseVoice hears Mandarin, Cantonese and English, also mixed.
    public enum Model: String, Sendable, CaseIterable {
        case v2, v3, sense
        public var title: String { self == .sense ? "SenseVoice" : "Parakeet" }
        /// What setting it up takes.
        public var size: String { self == .sense ? "About 0.5 GB" : "About 2.5 GB" }
        /// The Hugging Face repository, or for SenseVoice the archive on GitHub.
        public var repository: String { self == .sense ? "sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17" : "mlx-community/parakeet-tdt-0.6b-\(rawValue)" }
        /// Pinned like Support/setup-speech, so the files on disk are the ones that were checked.
        public var revision: String {
            switch self {
            case .v2: "8ae155301e23d820d82aa60d24817c900e69e487"
            case .v3: "ed2b7e8c15f9aaa0b5772e2efb986255eaef7e15"
            case .sense: "7d1efa2138a65b0b488df37f8b89e3d91a60676e416f515b952358d83dfd347e"   // SHA-256 of the archive
            }
        }
        /// The model's folder in the Hugging Face cache.
        public var cacheFolder: String { "models--" + repository.replacingOccurrences(of: "/", with: "--") }
    }

    /// The languages of Parakeet v3, from its model card.
    static let v3: Set<String> = ["bg", "hr", "cs", "da", "nl", "en", "et", "fi", "fr", "de", "el", "hu", "it", "lv", "lt", "mt", "pl", "pt", "ro", "sk", "sl", "es", "sv", "ru", "uk"]

    /// The two-letter code, such as cs. Cantonese and Mandarin share zh.
    public var code: String {
        let code = String(id.prefix { $0 != "-" }).lowercased()
        return ["yue", "cmn"].contains(code) ? "zh" : code
    }
    /// The name macOS has for it: Google writes Cantonese yue-Hant-HK, Apple zh-HK.
    public var dictation: String { id.hasPrefix("yue") ? "zh-HK" : id.hasPrefix("cmn") ? "zh-CN" : id }
    /// SenseVoice writes every Chinese word in Simplified. A Mac set to Traditional shows its buttons in Traditional.
    public func wantsTraditional(_ macLanguages: [String]) -> Bool {
        guard code == "zh" else { return false }
        if id.hasPrefix("yue") { return true }
        let mac = macLanguages.first { $0.lowercased().hasPrefix("zh") || $0.lowercased().hasPrefix("yue") }?.lowercased() ?? ""
        return mac.contains("hant") || mac.hasSuffix("-tw") || mac.hasSuffix("-hk")
    }
    /// English keeps v2, which every English test of OpenGlide ran on.
    public var model: Model? { code == "en" ? .v2 : code == "zh" ? .sense : Self.v3.contains(code) ? .v3 : nil }

    public static let key = "speechLanguage"
    public static let english = SpeechLanguage("en-US", "English (US)")
    static let chinese = [SpeechLanguage("yue-Hant-HK", "廣東話 (Cantonese)"), SpeechLanguage("cmn-Hans-CN", "普通话 (Mandarin)")]
    /// Languages that macOS can dictate on the Mac, a model here hears, and Words has safety and spoken words for.
    /// Parakeet v3 hears more (Danish, Greek, Swedish, Ukrainian…): a language joins this list with its words in Words.
    public static let all: [SpeechLanguage] = [
        english, SpeechLanguage("en-GB", "English (UK)"),
        SpeechLanguage("cs-CZ", "Čeština"), SpeechLanguage("de-DE", "Deutsch"), SpeechLanguage("es-ES", "Español"),
        SpeechLanguage("fr-FR", "Français"), SpeechLanguage("it-IT", "Italiano"), SpeechLanguage("nl-NL", "Nederlands"),
        SpeechLanguage("pl-PL", "Polski"), SpeechLanguage("pt-BR", "Português (Brasil)"), SpeechLanguage("pt-PT", "Português (Portugal)"),
        SpeechLanguage("sk-SK", "Slovenčina"),
    ] + chinese
    /// The second language with AI listening. The codes are from Google's list.
    public static let second: [SpeechLanguage] = chinese + all.filter { $0.code != "zh" }
    /// The second language for an owner who never chose one: the Chinese their Mac is set up for. Empty when there is none.
    public static func likely(_ macLanguages: [String]) -> String {
        for tag in macLanguages.map({ $0.lowercased() }) {
            if tag.hasPrefix("yue") || tag.hasPrefix("zh") && (tag.hasSuffix("-hk") || tag.hasSuffix("-mo")) { return "yue-Hant-HK" }
            if tag.hasPrefix("zh") || tag.hasPrefix("cmn") { return "cmn-Hans-CN" }
        }
        return ""
    }
    /// Names and words the owner typed, one per line or with commas between them.
    public static func names(_ typed: String) -> [String] {
        var seen = Set<String>()
        return Array(typed.components(separatedBy: CharacterSet(charactersIn: ",，、;\n")).map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }.prefix(60))
    }

    /// The two-letter codes of `all`.
    public static let codes = Set(all.map(\.code))

    /// The saved language. English until the owner picks another, so an update never changes how OpenGlide hears.
    public static func saved(_ stored: String?) -> SpeechLanguage { all.first { $0.id == stored } ?? english }
    public static var current: SpeechLanguage { saved(UserDefaults.standard.string(forKey: key)) }
}
