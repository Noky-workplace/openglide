import Foundation

/// What to do with words from the always-on microphone, before any model sees them.
public enum OpenTalk: Equatable, Sendable {
    case ignore, stop, off, request

    // The words are in Words, by language. `words` is English plus the language picked under Listening.

    static func key(_ s: String) -> String {
        Han.spaced(s.lowercased().unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : " " }.joined().split(separator: " ").joined(separator: " "))
    }

    /// `key` without accents, the form every word list is matched in: "Stůj!" is "stuj".
    public static func plain(_ s: String) -> String { key(Words.fold(s)) }

    /// The text starts with one of `phrases`, as whole words.
    private static func starts(_ k: String, _ phrases: Set<String>) -> Bool {
        phrases.contains { k == $0 || k.hasPrefix($0 + " ") || Han.has($0) && k.hasPrefix($0) }
    }

    public static func kind(_ text: String, words: Spoken = .current) -> OpenTalk {
        let k = plain(text), bare = Han.bare(k)
        func one(of list: Set<String>) -> Bool { list.contains(k) || list.contains(bare) }
        if k.isEmpty || one(of: words.fillers) { return .ignore }
        if one(of: words.offs) { return .off }
        return one(of: words.stops) ? .stop : .request
    }

    /// How speech recognition writes the name. "Open glider" and "Open Clyde" are the same words misheard.
    /// Czech and Slovak speech can write it as it sounds: "Open glajd".
    private static let name = #"(?i)^\s*(?:(?:hey|hi|okay|ok|ahoj|hallo|hej)[, ]+|(?:喂|嘿|你好|唔該)[，, ]*)?(?:open[\s.,-]*(?:glide|glides|glider|glyde|clyde|glajd)|glide)"#

    /// The first words of a talk end the work that is running, so OpenGlide follows only what the owner says now. Fillers do not,
    /// and neither does talk without its name when it listens only after the name.
    public static func takesOver(_ text: String, needsName: Bool) -> Bool {
        let k = kind(direct(text) ?? text)
        return k == .stop || (k != .ignore && (!needsName || direct(text) != nil || calls(text)))
    }

    /// Only the name, so the request comes next.
    public static func calls(_ text: String) -> Bool { text.range(of: name + #"[\s,.!?:，。！？：]*$"#, options: .regularExpression) != nil }

    /// The request after OpenGlide's name. Then there is no doubt who the words are for.
    public static func direct(_ text: String) -> String? {
        guard let r = text.range(of: name + #"(?:\b[,.!?:，。！？： ]+(?=\S)|(?=\p{Han}))"#, options: .regularExpression) else { return nil }
        let rest = String(text[r.upperBound...])
        // "Glide down the page" is ordinary speech.
        return rest.range(of: #"(?i)^(in|into|over|through|path|down)\b"#, options: .regularExpression) == nil ? rest : nil
    }

    /// The owner means the thing under the pointer.
    public static func points(_ text: String) -> Bool {
        text.range(of: #"(?i)\b(this|that|these|those|here|there|pointing|looking at)\b"#, options: .regularExpression) != nil || Han.points(text)
    }

    /// The owner is changing the work that is running, such as "no, the other one" or "stop, use Safari instead".
    public static func corrects(_ text: String, words: Spoken = .current) -> Bool {
        // "唔好意思" is only "excuse me".
        if starts(Router.strip(plain(text), "^(?:唔好意思|不好意思)"), words.corrections) { return true }
        return key(text).range(of: #"^((oh|ok|okay|hey|sorry|please|and|but) )*(no|nope|not|stop|wait|hold on|actually|cancel|don t|do not|never mind|nevermind|i mean|i meant|wrong|instead|rather|leave (it|that)|forget (it|that))\b|\binstead\b|\bnot (that|this)( one)?$"#, options: .regularExpression) != nil
    }

    /// The words only make sense after the work that is still running, such as "then send it".
    public static func follows(_ text: String, words: Spoken = .current) -> Bool {
        if starts(plain(text), words.follows) { return true }
        return key(text).range(of: #"^(and then|then|after (that|this)|next|when|once)\b"#, options: .regularExpression) != nil
    }

    /// The owner paused in the middle of a sentence and goes on: both halves are one request. Only when the first half led to nothing,
    /// and either it stopped short, the new words carry on from it, or they came almost at once. A new command stands alone.
    /// `gap`: seconds between the end of the first half and the new words.
    public static let quickGap = 1.0
    public static func joins(_ old: String, _ new: String, gap: Double = 2, words: Spoken = .current) -> Bool {
        guard kind(old, words: words) == .request, kind(new, words: words) == .request, !corrects(new, words: words), direct(new) == nil else { return false }
        let first = plain(new).split(separator: " ").first.map(String.init) ?? ""
        if Han.begins(new) { return pause(after: old, words: words) >= 1 }
        return pause(after: old, words: words) >= 1 || carriesOn.contains(first) || gap < quickGap && !fresh.contains(first) && !needsObject.contains(first) && !Clauses.verbs.contains(first)
    }
    /// Words that begin a sentence of their own.
    private static let fresh: Set<String> = ["yeah", "yes", "no", "ok", "okay", "so", "well", "oh", "hey", "i", "i'm", "he", "she", "we", "you", "they", "it", "it's", "what", "can", "will", "is", "do", "did", "never", "actually"]
    private static let carriesOn: Set<String> = ["and", "or", "to", "in", "into", "on", "with", "for", "from", "about", "that", "which", "saying", "called", "named", "because", "then", "at", "by", "of"]

    /// A bare command word such as "open" still needs its object.
    private static let needsObject: Set<String> = ["open", "close", "search", "play", "type", "write", "click", "send", "find", "show", "make", "create", "set", "go", "switch", "scroll", "select",
                                                   "launch", "start", "quit", "delete", "add", "put", "take", "copy", "paste", "read", "turn", "press", "use", "move", "drag", "tell", "ask",
                                                   "email", "remind", "schedule", "summarize", "please", "could", "would", "where", "how", "why", "who"]
    /// A command that ends on one of these, straight after open, launch, switch to or go to, is whole.
    private static let appNames: Set<String> = ["notes", "safari", "chrome", "spotify", "mail", "slack", "finder", "terminal", "messages", "calendar", "music", "photos", "settings", "maps", "xcode",
                                                "zoom", "discord", "notion", "figma", "preview", "reminders", "whatsapp", "brave", "firefox", "arc", "telegram", "youtube", "gmail"]

    private static func opensApp(_ words: [String]) -> Bool {
        let n = words.count
        guard n >= 2, appNames.contains(words[n - 1]) else { return false }
        return ["open", "launch"].contains(words[n - 2]) || (n >= 3 && words[n - 2] == "to" && ["go", "switch"].contains(words[n - 3]))
    }

    /// Seconds of quiet that end a request: long when the sentence is plainly unfinished, short only for a bare "open <app>".
    /// Punctuation from a partial read is a guess, so it never shortens the wait.
    /// Engine treats anything under 1 as a whole request it may start planning while the owner still talks, so keep unfinished at 1 or more.
    public static func pause(after text: String, words spoken: Spoken = .current) -> Double {
        let words = plain(text).split(separator: " ").map(String.init)
        guard let last = words.last else { return 0.65 }
        if spoken.unfinished.contains(last) { return 1.8 }
        if let han = Han.pause(plain(text)) { return han }
        let tail = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if tail.hasSuffix(",") || tail.hasSuffix("，") || tail.hasSuffix("、") || tail.hasSuffix("...") || tail.hasSuffix("\u{2026}") || tail.hasSuffix("-") { return 1.6 }
        // "Play", "send" or "read" alone is often the whole order. If more follows, both halves are joined.
        if needsObject.contains(last) { return words.count == 1 ? 1.0 : 1.3 }
        return opensApp(words) ? 0.5 : 0.65
    }

    /// An open microphone hears other people and videos, so it can refuse a risky step but never approve one.
    public static func refuses(_ text: String, words: Spoken = .current) -> Bool {
        words.refusals.contains(plain(text)) || words.refusals.contains(Han.bare(plain(text))) || kind(text, words: words) == .stop
    }

    /// A spoken yes to a question, from holding right Option only. The whole answer must be one of Words.approvals.
    public static func approves(_ text: String, words: Spoken = .current) -> Bool { words.approvals.contains(plain(text)) || words.approvals.contains(Han.bare(plain(text))) }
}
