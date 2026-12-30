import Foundation
import Testing
@testable import DiveCore

private func answer(_ lines: [String], wait: Double, fails: Bool = false) -> AsyncThrowingStream<String, Error> {
    AsyncThrowingStream { out in Task {
        try? await Task.sleep(nanoseconds: UInt64(wait * 1e9))
        for l in lines { out.yield(l) }
        if fails { out.finish(throwing: BrainError("broke")) } else { out.finish() }
    } }
}
@MainActor private final class Seen { var asked = 0, second: Bool? }
private func all(_ s: AsyncThrowingStream<String, Error>) async throws -> [String] { var o: [String] = []; for try await l in s { o.append(l) }; return o }

@MainActor @Test func hedgeKeepsAQuickAnswer() async throws {
    let seen = Seen()
    let got = try await all(Hedge.race(answer(["a", "b"], wait: 0.02), after: 20, second: { seen.asked += 1; return answer(["x"], wait: 0) }, won: { seen.second = $0 }))
    #expect(got == ["a", "b"] && seen.asked == 0 && seen.second == false)
}
@MainActor @Test func hedgeTakesTheSecondWhenTheFirstHangs() async throws {
    let seen = Seen()
    let got = try await all(Hedge.race(answer(["a", "b"], wait: 60), after: 0.05, second: { seen.asked += 1; return answer(["x", "y"], wait: 0.02) }, won: { seen.second = $0 }))
    #expect(got == ["x", "y"] && seen.asked == 1 && seen.second == true)
}
@MainActor @Test func hedgeSurvivesOneFailure() async throws {
    let one = try await all(Hedge.race(answer([], wait: 1.5, fails: true), after: 0.02, second: { answer(["x"], wait: 3) }, won: { _ in }))
    #expect(one == ["x"])
    let two = try await all(Hedge.race(answer(["a"], wait: 0.2), after: 0.02, second: { answer([], wait: 0.02, fails: true) }, won: { _ in }))
    #expect(two == ["a"])
    let none = try await all(Hedge.race(answer(["a"], wait: 0.1), after: 0.02, second: { nil }, won: { _ in }))
    #expect(none == ["a"])
    await #expect(throws: BrainError.self) { _ = try await all(Hedge.race(answer([], wait: 0.02, fails: true), after: 1, second: { nil }, won: { _ in })) }
}

@MainActor @Test func hedgeAsksAnotherAIWhenAllRefuse() async throws {
    let seen = Seen()
    let one = try await all(Hedge.race(answer([], wait: 0.02, fails: true), after: 20, second: { nil }, refused: { seen.asked += 1; return answer(["b"], wait: 0.02) }, won: { seen.second = $0 }))
    #expect(one == ["b"] && seen.asked == 1 && seen.second == true)
    let two = try await all(Hedge.race(answer([], wait: 0.3, fails: true), after: 0.02, second: { answer([], wait: 0.02, fails: true) }, refused: { answer(["b"], wait: 0.02) }, won: { _ in }))
    #expect(two == ["b"])
    await #expect(throws: BrainError.self) { _ = try await all(Hedge.race(answer([], wait: 0.02, fails: true), after: 20, second: { nil }, refused: { answer([], wait: 0.02, fails: true) }, won: { _ in })) }
    // An answer that broke off after its first line is not asked again: that step may have run.
    let count = Seen()
    await #expect(throws: BrainError.self) { _ = try await all(Hedge.race(answer(["a"], wait: 0.02, fails: true), after: 20, second: { nil }, refused: { count.asked += 1; return nil }, won: { _ in })) }
    #expect(count.asked == 0)
}

@Test func hedgeCountsFromWhenItWasAsked() {
    #expect(Hedge.rest(since: 0) == Hedge.after && abs(Hedge.rest(since: 1) - (Hedge.after - 1)) < 0.001 && Hedge.rest(since: 9) == 0.3)
}
