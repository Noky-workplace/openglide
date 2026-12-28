import Foundation
import Testing
@testable import DiveCore

private func row(_ o: [String: Any]) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: o), as: UTF8.self) }
private func text(_ s: String) -> String { row(["serverContent": ["modelTurn": ["parts": [["text": s]]]]]) }

@Test func liveSightReadsStepsAsTheyCome() {
    var s = LiveSight()
    #expect(s.read(#"{"setupComplete":{}}"#) == [.ready])
    #expect(s.read(text("click 4 \"Li")) == [])
    #expect(s.read(text("ve\"\ndo")) == [.line("click 4 \"Live\"")])
    #expect(s.read(row(["serverContent": ["generationComplete": true]])) == [.line("do"), .ended])
    // A thought is never a step, and a new turn drops half a line.
    #expect(s.read(row(["serverContent": ["modelTurn": ["parts": [["text": "click 1 \"x\"\n", "thought": true]]]]])) == [])
    _ = s.read(text("click 9")); s.fresh()
    #expect(s.read(text("done\n")) == [.line("done")])
    _ = s.read(text("half")); #expect(s.read(row(["serverContent": ["interrupted": true]])) == [.interrupted])
    #expect(s.read(row(["serverContent": ["turnComplete": true]])) == [.ended])
    #expect(s.read(row(["toolCall": ["functionCalls": [["id": "1", "name": "act", "args": ["steps": "point 500 250 \"red circle\"\\ndone"]]]]]))
            == [.line("point 500 250 \"red circle\""), .line("done"), .call(id: "1", name: "act"), .ended])
    #expect(s.read("junk") == [] && s.read(#"{"goAway":{}}"#) == [.leaving])
}

@Test func liveSightSetupFitsTheWay() throws {
    func setup(_ way: LiveSight.Way) throws -> [String: Any] {
        try #require((try JSONSerialization.jsonObject(with: Data(LiveSight.setup(model: "gemini-live-1", way: way, apps: ["Notes"], names: ["Wing"]).utf8)) as? [String: Any])?["setup"] as? [String: Any])
    }
    let t = try setup(.text), f = try setup(.tool)
    #expect((t["generationConfig"] as? [String: [String]])?["responseModalities"] == ["TEXT"] && t["tools"] == nil)
    #expect((f["generationConfig"] as? [String: [String]])?["responseModalities"] == ["AUDIO"] && f["tools"] != nil)
    #expect(t["contextWindowCompression"] != nil)
    #expect(LiveSight.picture(Data([1])).contains("image/jpeg"))
}

@Test func liveSightKnowsRefusalsAndFirstSteps() {
    #expect(LiveSight.refusal("You exceeded your current quota") == .limit && LiveSight.refusal("Request contains an invalid argument.") == .way)
    #expect(LiveSight.refusal("models/x is not found for API version v1beta") == .model && LiveSight.refusal("") == .other)
    for l in ["click 3 \"Live\"", "point 10 20 \"red\"", "open Notes", "web youtube \"lofi\""] { #expect(LiveSight.acts(l), "\(l)") }
    for l in ["look", "done", "hard", "read", "Sure, I will", "say \"hi\""] { #expect(!LiveSight.acts(l), "\(l)") }
}
