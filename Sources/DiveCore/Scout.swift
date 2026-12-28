import Foundation

/// A small, quick question to the AI while the owner is still talking: which app is this certainly about?
/// OpenGlide opens that app at once, so it is ready when the last word is said. It sees only the owner's words and the name of the app in front,
/// never the screen, so no text on a page can choose the app. Everything else, such as typing, clicking and sending, waits for the end.
public enum Scout {
    /// The answer is one short line, so the quickest model does it.
    public static let model = "claude-haiku-5-5"
    /// Questions for one request at most, since each uses a little of the owner's plan.
    public static let most = 3

    public static func rules(apps: [String]) -> String {
        """
        You help a Mac assistant that hears its owner through a microphone. You get the words so far, while the owner is still talking. The end is missing.
        Answer with exactly one line and nothing else:
        open NAME
        when the words already make it certain which one app the request needs first. NAME is copied exactly from the list of apps.
        done
        in every other case.

        Write done when:
        - the words could be talk with another person, a video, thinking aloud, or a question that needs no app
        - more than one app could be meant, or the next words could change which one it is
        - the owner says not to open or use it, or talks about the past or later
        - the request is about the app in front, or the thing on screen now
        - the app is not in the list
        A website needs the browser only when the owner names the browser. "Search for", "google" and "look up" are done.

        Examples:
        "can you send a message to anna that" with Messages in the list: open Messages
        "i want to write down my shopping" with Notes in the list: open Notes
        "what is on my schedule for" with Calendar in the list: open Calendar
        "yeah so i told him the notes were": done
        "can you find the": done

        Apps: \(apps.prefix(300).map { $0.replacingOccurrences(of: "\n", with: " ") }.joined(separator: ", "))
        """
    }

    public static func turn(_ words: String, front: String) -> String {
        func line(_ s: String) -> String { s.components(separatedBy: .newlines).joined(separator: " ") }
        return "App in front: \(line(front).prefix(60))\nWords so far: \"\(line(words).replacingOccurrences(of: "\"", with: "'").suffix(400))\""
    }

    /// The app to open, or nil. Anything but one plain "open NAME" counts as nothing.
    public static func app(_ line: String) -> String? {
        let s = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.lowercased().hasPrefix("open "), !s.contains("\n") else { return nil }
        let name = s.dropFirst(5).trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"“”.")))
        return name.isEmpty || name.count > 60 ? nil : name
    }

    /// Enough new words to ask. `last` is what was asked about before.
    public static func due(_ words: String, last: String, asked: Int, since: Double) -> Bool {
        let n = OpenTalk.plain(words).split(separator: " ").count, before = OpenTalk.plain(last).split(separator: " ").count
        return asked < most && n >= 3 && (asked == 0 || since >= 0.7 && n >= before + 2)
    }
}
