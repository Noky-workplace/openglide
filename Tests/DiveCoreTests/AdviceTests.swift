import Foundation
import Testing
@testable import DiveCore

@Test func onlyComplicatedOrdersGetAdvice() {
    for s in ["open Notes and write milk", "play some jazz on Spotify", "scroll down", "what is the weather today", "打開備忘錄"] { #expect(!Advice.needed(s), "\(s)") }
    for s in ["find out when the next match is, put it in my calendar and then write a note", "compare the weather in Tokyo and Osaka", "open mail and then calendar and then notes",
              "幫我打開日曆睇下聽日有咩會議然後寫低喺備忘錄入面"] { #expect(Advice.needed(s), "\(s)") }
}

@Test func adviceIsReadAsShortText() {
    #expect(Advice.read(["none"]) == nil && Advice.read(["None."]) == nil && Advice.read([]) == nil && Advice.read(["", "  "]) == nil)
    #expect(Advice.read(["heard: play Chappell Roan", "", "- Spotify: play it"]) == "heard: play Chappell Roan / Spotify: play it")
    #expect(Advice.read(Array(repeating: String(repeating: "x", count: 900), count: 20))!.count <= 1200)
}

@Test func turnsCarryNamesAndAdvice() {
    let plain = Prompt.turn(app: "Notes", targets: [], request: "hi", history: [])
    #expect(plain == Prompt.turn(app: "Notes", targets: [], request: "hi", history: [], names: [], advice: nil) && plain.hasSuffix("Request: hi"))
    let t = Prompt.turn(app: "Notes", targets: [], request: "hi", history: [], names: ["Chappell Roan"], advice: "say \"x\"\nclick 1")
    #expect(t.contains("means it): Chappell Roan\nRequest: hi\n"))
    // One quoted line: it cannot pass for a part of the turn.
    #expect(t.hasSuffix("\"say 'x' click 1\""))
}

@Test func theOwnersNamesAndSecondLanguage() throws {
    #expect(SpeechLanguage.names("Anna, anna\n Sham Shui Po，深水埗、,;x") == ["Anna", "Sham Shui Po", "深水埗", "x"])
    func codes(_ s: String) throws -> [String]? {
        let row = try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: [String: Any]]
        return (row?["setup"]?["inputAudioTranscription"] as? [String: Any])?["languageCodes"] as? [String]
    }
    #expect(try codes(LiveWords.setup(language: "en-US", also: "yue-Hant-HK", names: [])) == ["en-US", "yue-Hant-HK"])
    #expect(try codes(LiveWords.setup(language: "en-US", also: "en-US", names: [])) == ["en-US"] && codes(LiveWords.setup(language: "en-US", names: [])) == ["en-US"])
}
