import Foundation
import Testing
@testable import DiveCore

@Test func freeRequestsAreOnlyRiskedWhenThereIsRoom() {
    let a = Allowance()
    #expect(a.spare(at: 100))
    for n in 0..<Allowance.perMinute { a.sent(at: 100 + Double(n)) }
    #expect(!a.spare(at: 110)); #expect(a.spare(at: 170))
    a.refused(at: 200)
    #expect(!a.spare(at: 200 + Allowance.pause - 1)); #expect(a.spare(at: 200 + Allowance.pause))
}

@Test func onlyTheSameScreenIsWorthReadingAhead() {
    func turn(_ request: String, _ label: String, mic: Bool = false) -> String { Prompt.turn(app: "Mail", targets: [Target(role: "button", label: label)], request: request, history: [], openMic: mic) }
    #expect(Prompt.sameScreen(turn("", "Send"), turn("press send", "Send", mic: true)))
    #expect(!Prompt.sameScreen(turn("", "Send"), turn("press send", "Reply")))
    // The words come last, so everything before them stays read.
    #expect(turn("press send", "Send").hasPrefix(turn("", "Send").trimmingCharacters(in: .whitespaces)))
}

/// Answers each request with a line of its own.
private final class Canned: Brain {
    var turns: [String] = []
    let answer: (String) -> String
    init(_ answer: @escaping (String) -> String) { self.answer = answer }
    func lines(for turn: String, picture: Glimpse?) -> AsyncThrowingStream<String, Error> {
        turns.append(turn)
        let line = answer(turn)
        return AsyncThrowingStream { $0.yield(line); $0.yield("done"); $0.finish() }
    }
    func warm() {}
    func stop() {}
}

@Test func theSpeedTestCountsRightFirstSteps() async throws {
    let brain = Canned { $0.hasSuffix("open my drafts") ? "click 4 \"Drafts\"" : "click 2 \"Reply\"" }
    let result = try await SpeedTest.run(brain)
    #expect(result.right == 1 && result.asked == 4 && brain.turns.count == 5)
    #expect(SpeedTest(first: 480, whole: 1250, right: 3, asked: 4).line == "First step after 0.5 s, whole plan after 1.2 s, 3 of 4 right")
    await #expect(throws: BrainError.self) { try await SpeedTest.run(Mute()) }
    for c in SpeedTest.cases { for case .click(let n) in c.steps { #expect(SpeedTest.screen.indices.contains(n - 1)) } }
}

private final class Mute: Brain {
    func lines(for turn: String, picture: Glimpse?) -> AsyncThrowingStream<String, Error> { AsyncThrowingStream { $0.yield("hm"); $0.finish() } }
    func warm() {}
    func stop() {}
}
