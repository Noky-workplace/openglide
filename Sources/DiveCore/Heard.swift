import Foundation

/// One order as OpenGlide heard it and what came of it, for the list on Home. Without it nobody can tell a word heard wrong from an order done wrong.
public struct Heard: Identifiable, Equatable, Sendable {
    public enum End: String, Sendable { case done, answered, left, stopped, failed }
    public let id: Int, words, line: String, end: End
    /// Everything that was done, one line for each step, and how long each part took.
    public let steps: [String], pace: String
    /// How many orders it remembers, and how many the list on Home shows.
    public static let most = 30, shown = 8

    /// `steps`: what was done, in the words the AI gets. `line`: what the bar said last. `cut`: why it ended early, from the timing log.
    public init(id: Int, words: String, steps: [String], line: String, answered: Bool, ignored: Bool, failed: Bool, stopped: Bool, cut: String,
                listening: Double = 0, thinking: Double? = nil, first: Double? = nil, total: Double = 0, times: [Int] = []) {
        func short(_ s: String, _ n: Int) -> String { let one = s.components(separatedBy: .newlines).joined(separator: " "); return one.count > n ? String(one.prefix(n)) + "…" : one }
        self.steps = steps.suffix(40).map { short($0, 160) }
        func s(_ ms: Double) -> String { String(format: "%.1f s", max(0, ms) / 1000) }
        var parts: [String] = []
        if let first { parts.append("started after \(s(first))") }
        if listening >= 100 { parts.append("hearing the end \(s(listening))") }
        if let thinking { parts.append("AI \(s(thinking))") }
        if times.count > 1 { parts.append("steps at " + times.prefix(12).map { s(Double($0)) }.joined(separator: ", ")) }
        if total > 0 { parts.append("all done after \(s(total))") }
        pace = parts.joined(separator: ", ")
        let real = steps.filter { !$0.hasPrefix("note:") && !$0.hasPrefix("failed:") }
        let did = real.isEmpty ? "" : real.suffix(3).map { short($0, 60) }.joined(separator: ", ")
        let more = real.count > 3 ? "\(real.count) steps, last: " : ""
        self.id = id; self.words = short(words, 200)
        if ignored { end = .left; self.line = "Left alone. It sounded like talk, not an order." }
        else if failed { end = .failed; self.line = short(line, 160) }
        else if stopped || !cut.isEmpty {
            end = .stopped
            let why = switch cut { case "more words": "You went on talking, so it became part of the next order."; case "new words": "Stopped for your next order."; case "touch": "Stopped because you used the mouse or keyboard."; default: "Stopped by you." }
            self.line = did.isEmpty ? why : why + " Before that: " + did
        }
        else if answered { end = .answered; self.line = (did.isEmpty ? "" : more + did + ". ") + "“\(short(line, 160))”" }
        else { end = .done; self.line = did.isEmpty ? "Done" : more + did }
    }

    /// A line for the file the owner can switch on, to find out why orders go wrong.
    public func row(timing: [String: Any] = [:], at: Int, version: String, by ear: String) -> [String: Any] { ["at": at, "version": version, "heard_by": ear, "words": words, "end": end.rawValue, "line": line, "steps": steps, "pace": pace, "timing": timing] }

    /// The last orders as plain text, the oldest first, to paste somewhere when something is slow or goes wrong.
    public static func report(_ list: [Heard], version: String) -> String {
        (["OpenGlide \(version), last \(list.count) orders"] + list.reversed().map { h in
            (["“\(h.words)”", "  \(h.end.rawValue): \(h.line)"] + (h.pace.isEmpty ? [] : ["  \(h.pace)"]) + h.steps.map { "  - \($0)" }).joined(separator: "\n")
        }).joined(separator: "\n\n")
    }
}
