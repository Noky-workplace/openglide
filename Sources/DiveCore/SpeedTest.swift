import Foundation

/// Times an AI on a made-up screen. Nothing real is read, clicked or sent.
public struct SpeedTest: Codable, Equatable, Sendable {
    /// Middle values in ms: until the first step could run, and until the whole plan was there.
    public let first: Int, whole: Int
    public let right: Int, asked: Int

    public init(first: Int, whole: Int, right: Int, asked: Int) { self.first = first; self.whole = whole; self.right = right; self.asked = asked }

    /// Each request with the first steps that are right.
    static let cases: [(say: String, steps: [Step])] = [
        ("open my drafts", [.click(4)]), ("write a new email", [.click(1), .key(["cmd", "n"])]), ("show the message from the bakery", [.click(12)]), ("go to the archive", [.click(6)]),
    ]
    static let screen: [Target] = [
        ("button", "New Message"), ("button", "Reply"), ("row", "Inbox"), ("row", "Drafts"), ("row", "Sent"), ("row", "Archive"), ("row", "Junk"), ("row", "Trash"),
        ("text field", "Search"), ("row", "Library: your book is due on Friday"), ("row", "Train tickets for Saturday"), ("row", "Corner Bakery: your order is ready"),
        ("row", "Weekly news from the museum"), ("button", "Flag"), ("button", "Move to"),
    ].map { Target(role: $0.0, label: $0.1) }

    static func turn(_ say: String) -> String { Prompt.turn(app: "Mail", targets: screen, request: say, history: []) }

    /// The first request only wakes the AI and is not counted. It runs one at a time, like normal use.
    public static func run(_ brain: Brain) async throws -> SpeedTest {
        for try await _ in brain.lines(for: turn("open the inbox")) {}
        var firsts: [Double] = [], wholes: [Double] = [], right = 0
        for c in cases {
            try Task.checkCancellation()
            let sent = ContinuousClock.now
            var first: (ms: Double, step: Step)?
            for try await line in Step.pieces(brain.lines(for: turn(c.say))) {
                if first == nil, let step = Step.parse(line) { first = (since(sent), step) }
            }
            wholes.append(since(sent))
            if let first { firsts.append(first.ms); if c.steps.contains(first.step) { right += 1 } }
        }
        guard !firsts.isEmpty else { throw BrainError("This AI gave no usable answer.") }
        return SpeedTest(first: middle(firsts), whole: middle(wholes), right: right, asked: cases.count)
    }

    private static func since(_ t: ContinuousClock.Instant) -> Double { t.duration(to: .now) / .milliseconds(1) }

    static func middle(_ all: [Double]) -> Int {
        let s = all.sorted(), n = s.count
        return Int((n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2).rounded())
    }

    public var line: String { String(format: "First step after %.1f s, whole plan after %.1f s, %d of %d right", locale: Locale(identifier: "en_US_POSIX"), Double(first) / 1000, Double(whole) / 1000, right, asked) }
}
