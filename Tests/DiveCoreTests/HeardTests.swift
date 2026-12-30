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
@Test func heardReportShowsWhereTheTimeWent() {
    let h = Heard(id: 1, words: "go to youtube", steps: ["opened youtube"], line: "", answered: false, ignored: false, failed: false, stopped: false, cut: "", listening: 3400, thinking: nil, first: 3450, total: 4400, times: [3450])
    #expect(h.pace == "started after 3.5 s, hearing the end 3.4 s, all done after 4.4 s" || h.pace == "started after 3.4 s, hearing the end 3.4 s, all done after 4.4 s")
    let two = Heard.report([h, Heard(id: 0, words: "first", steps: [], line: "", answered: false, ignored: false, failed: false, stopped: false, cut: "")], version: "1")
    #expect(two.hasPrefix("OpenGlide 1, last 2 orders\n\n“first”") && two.contains("“go to youtube”\n  done: opened youtube\n  started") && two.hasSuffix("- opened youtube"))
    #expect(h.row(timing: ["scan_ms": 3], at: 1, version: "1", by: "gemini")["steps"] as? [String] == ["opened youtube"])
}
