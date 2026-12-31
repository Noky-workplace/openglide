import Foundation

/// Orders about more than one thing: "delete them forever", after "Both A and B are on screen. Delete them?". On 2026-12-31 the quick AI did the first one and wrote done.
/// The AI's first done is not believed for these. It gets a fresh look at the screen, and again after every new step, until it has nothing left to do.
public enum Several {
    /// Looks after a done. A long list needs one more each time something was left.
    public static let most = 12
    /// A question is only half of an order when the answer comes soon.
    public static let recent = 180.0

    public static let note = "check: the owner meant more than one thing. Compare the owner's words, your question to them and the steps already done with the screen now. If any of the things is still not done, do it now, the same way as the first. Never repeat or undo one that is done, and add nothing else. Only when each is done, write done. If one cannot be done, say in one short sentence which one is left, then done"

    private static let count = "two|three|four|five|six|seven|eight|nine|ten|[2-9]|[1-9][0-9]"
    private static let words = #"\b(them|those|these|both|everything|each|all|every|"# + "(?:\(count)) (?!times\\b|minutes\\b|seconds\\b|hours\\b|days\\b|weeks\\b|percent\\b|o ?clock\\b|pages\\b)[a-z]+s" + #")\b"#
    /// Not about several things: how often something happens, or a way of speaking.
    private static let ways = #"\b(all (?:the )?(?:way|right|good|day|night|time)|(?:at|after|first of|above|that ?s|that is|thats) all|every (?:single )?(?:time|day|days|week|weeks|month|months|year|years|hour|hours|minute|minutes|morning|night|evening|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|each time|all day)\b"#
    private static let chinese = ["全部", "所有", "佢哋", "他們", "他们", "她們", "她们", "它們", "它们", "呢啲", "嗰啲", "這些", "这些", "那些", "每個", "每个", "兩個", "两个", "三個", "三个", "晒"]

    /// `question`: what OpenGlide asked right before, when these words may be its answer.
    public static func meant(_ request: String, question: String? = nil) -> Bool {
        if says(request) { return true }
        guard let q = question, asks(q), short(request) else { return false }
        return says(q)
    }
    private static func says(_ text: String) -> Bool {
        let plain = Router.key(text).replacingOccurrences(of: ways, with: " ", options: .regularExpression)
        return plain.range(of: words, options: .regularExpression) != nil || chinese.contains(where: text.contains)
    }
    private static func asks(_ q: String) -> Bool { q.contains("?") || q.contains("？") }
    /// "Yes", "yes do it", "delete the whole series forever", but not a new long order.
    private static func short(_ text: String) -> Bool { text.count <= 60 && text.split(separator: " ").count <= 8 }

    private static let remove = #"\b(delete|deletes|deleting|remove|removes|removing|erase|trash|wipe|discard|get rid of|unsubscribe|clear out)\b"#
    private static let removeChinese = ["刪", "删", "移除", "清除", "清空", "抹走", "剷走"]
    /// The order takes something away for good, or may. Then the stronger AI chooses, because a wrong choice cannot be undone.
    public static func removes(_ request: String, question: String? = nil) -> Bool {
        func hit(_ t: String) -> Bool { Router.key(t).range(of: remove, options: .regularExpression) != nil || removeChinese.contains(where: t.contains) }
        if hit(request) { return true }
        guard let q = question, asks(q), short(request) else { return false }
        return hit(q)
    }
}
