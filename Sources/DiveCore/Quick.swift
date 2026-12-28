import Foundation

/// Orders, or the first parts of them, that need no AI: "open Calculator and press seven", "go to next month".
/// An AI takes one to five seconds for its first step. Finding an app or a button by its exact name takes a few hundredths.
/// Only exact and single matches count. Everything else goes to the AI, which then sees what was done already.
public enum Quick {
    public enum Goal: Equatable, Sendable {
        /// An app, else a control on the screen.
        case app(String)
        /// A control on the screen, else an app: "go to Calendar" inside Teams means the tab.
        case control(String)
        /// Only a control: the owner said to click it, or said nothing but its name.
        case only(String, bare: Bool)
    }

    /// Words that start something the AI has to understand, or that point at something.
    private static let vague: Set<String> = ["it", "this", "that", "these", "those", "here", "there", "them", "one", "first", "second", "third", "last", "other", "same", "all", "everything", "something", "me"]
    /// Said to people as often as to a Mac, so alone they are not an order here.
    private static let chatter: Set<String> = ["done", "close", "ok", "okay", "yes", "no", "back", "cancel", "send", "submit", "more", "next", "go", "home", "search", "help", "play", "pause", "stop", "continue", "share", "like", "save", "delete", "edit", "add", "new"]

    /// The parts of an order, in the order they were said. One part when nothing joins them.
    public static func parts(_ raw: String) -> [String] {
        if Han.has(raw) { return Han.parts(raw) }
        let text = Router.clean(raw)
        // Quoted or dictated words are never cut.
        guard !text.contains("\""), !text.contains("“"), !text.contains(":") else { return [text] }
        let marked = text.replacingOccurrences(of: #"(?i)\s*(?:,|;|\.(?=\s))?\s+(?:and then|and also|then|and)\s+|\s*[,;]\s+|\.\s+"#, with: "\u{1}", options: .regularExpression)
        let parts = marked.split(separator: "\u{1}").map { Router.clean(String($0)) }.filter { !$0.isEmpty }
        return parts.isEmpty ? [text] : parts
    }

    /// What one part asks for, when it is only a verb and a name.
    public static func goal(_ raw: String) -> Goal? {
        let text = Router.clean(raw), low = text.lowercased()
        func rest(_ pattern: String) -> String? {
            guard let r = low.range(of: "^(?:" + pattern + ") +(?=\\S)", options: .regularExpression) else { return nil }
            let name = Router.strip(String(text.dropFirst(low.distance(from: low.startIndex, to: r.upperBound))), #"(?i)^(the|my) "#)
            let words = OpenTalk.plain(name).split(separator: " ").map(String.init)
            guard (1...6).contains(words.count), !words.contains(where: vague.contains) else { return nil }
            return name
        }
        if let n = rest("open up|open|launch|start|switch(?: over| back)? to|bring up") { return .app(Router.strip(n, #"(?i) (app|application)$"#)) }
        if let n = rest("go(?: back| over)? to|show me|show|view|jump to") { return .control(n) }
        if let n = rest("click on|click|tap on|tap|press on|press|hit|choose|select|pick") { return .only(n, bare: false) }
        if Han.has(low), Han.count(low) > 4 || Han.points(low) || OpenTalk.kind(low) != .request { return nil }
        let words = OpenTalk.plain(low).split(separator: " ").map(String.init)
        guard (1...4).contains(words.count), !words.contains(where: vague.contains), !(words.count == 1 && (chatter.contains(words[0]) || words[0].count < 2)) else { return nil }
        return .only(text, bare: true)
    }

    /// The one control with exactly this name that opens or does something at a click. A row may only be selected by one, so it stays with the AI.
    /// `rows`: the owner said "click", so a row that is only selected is what they asked for.
    public static func control(_ name: String, bare: Bool, rows: Bool = false, in targets: [Target]) -> Int? {
        guard let i = Router.find(name, in: targets) else { return nil }
        let t = targets[i], roles: Set<String> = bare ? ["button", "link", "radio"] : ["button", "link", "radio", "menuitem", "popup", "menu", "checkbox"]
        guard roles.contains(t.role) || rows && !bare && t.role == "row" else { return nil }
        // A shorter name can hide a word that matters: "the save button" is fine, half a name is not. `Router.find` compares whole names only.
        return i
    }
}
