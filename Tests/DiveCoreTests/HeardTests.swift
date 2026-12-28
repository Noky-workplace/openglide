import Foundation
import Testing
@testable import DiveCore

@Test func heardListTellsWhatCameOfIt() {
    func make(_ steps: [String] = [], _ line: String = "", answered: Bool = false, ignored: Bool = false, failed: Bool = false, stopped: Bool = false, cut: String = "") -> Heard {
        Heard(id: 1, words: "go to next month", steps: steps, line: line, answered: answered, ignored: ignored, failed: failed, stopped: stopped, cut: cut)
    }
    #expect(make(["clicked “next month”", "note: \"x\""]).line == "clicked “next month”")
    #expect(make(ignored: true).end == .left)
    #expect(make([], "I see no button", failed: true).line == "I see no button")
    #expect(make(["opened Notes"], stopped: true, cut: "touch").line == "Stopped because you used the mouse or keyboard. Before that: opened Notes")
    #expect(make([], "Sunny", answered: true).line == "“Sunny”")
    #expect(make(["a", "b", "c", "d"]).line == "4 steps, last: b, c, d")
}
