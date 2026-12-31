import Foundation
import Testing
@testable import DiveCore

private func say(_ content: [String: Any]) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: ["serverContent": content]), as: UTF8.self) }

@Test func liveWordsGrowAndSettle() {
    var w = LiveWords()
    #expect(w.read(#"{"setupComplete":{}}"#) == [.ready]); #expect(w.text == "")
    #expect(w.read(say(["interimInputTranscription": ["text": "open nose"]])) == [.words])
    #expect(w.read(say(["interimInputTranscription": ["text": "open Notes and"]])) == [.words]); #expect(w.text == "open Notes and")
    #expect(w.read(say(["inputTranscription": ["text": " Open Notes "]])) == [.final]); #expect(w.text == "Open Notes")
    #expect(w.read(say(["generationComplete": true])) == [.ended])
    // The same turn, told twice.
    #expect(w.read(say(["turnComplete": true])) == [])
    // The owner went on after a pause.
    _ = w.read(say(["interimInputTranscription": ["text": "and write milk"]])); #expect(w.text == "Open Notes and write milk")
    #expect(w.read(say(["inputTranscription": ["text": "and write milk"], "turnComplete": true])) == [.final, .ended]); #expect(w.text == "Open Notes and write milk")
    w.fresh(); #expect(w.text == "")
    // Silence has an end and no words.
    #expect(w.read(say(["turnComplete": true])) == [.ended]); #expect(w.text == "")
    #expect(w.read("not json") == [] && w.read(#"{"goAway":{"timeLeft":"10s"}}"#) == [.leaving])
}

@Test func liveWordsAskForTheRightThing() throws {
    let names = ["Notes", "notes", " ", String(repeating: "x", count: 60)] + (0..<200).map { "App \($0)" }
    let row = try #require(try JSONSerialization.jsonObject(with: Data(LiveWords.setup(language: "en-US", names: names).utf8)) as? [String: Any])
    let setup = try #require(row["setup"] as? [String: Any]), hear = try #require(setup["inputAudioTranscription"] as? [String: Any])
    #expect(setup["model"] as? String == "models/gemini-3.5-transcribe-live"); #expect(hear["languageCodes"] as? [String] == ["en-US"])
    let words = try #require(hear["customVocabulary"] as? [String])
    #expect(words.count == 100 && words.prefix(2) == ["Notes", "App 0"])
    let sound = try #require(try JSONSerialization.jsonObject(with: Data(LiveWords.sound([0, 1, -1, 2, .nan]).utf8)) as? [String: [String: [String: String]]])
    #expect(sound["realtimeInput"]?["audio"]?["mimeType"] == "audio/pcm;rate=16000")
    #expect(sound["realtimeInput"]?["audio"]?["data"].flatMap { Data(base64Encoded: $0) } == Data([0, 0, 0xFF, 0x7F, 0x01, 0x80, 0xFF, 0x7F, 0, 0]))
    #expect(LiveWords.request(key: "a b").url?.scheme == "wss")
}

@Test func sentencesWithoutASpaceAreTakenApart() {
    #expect(LiveWords.apart("Go to Google Calendar.Then make a new event.") == "Go to Google Calendar. Then make a new event.")
    #expect(LiveWords.apart("Open Example.Com and GitHub.com, version 2.5") == "Open Example.Com and GitHub.com, version 2.5" && LiveWords.apart("the U.S.A. map") == "the U.S.A. map")
    let first = Clauses.split("Go to Google Calendar. Then, um, some new events and").first
    #expect(first?.closed == true && Router.plain(first?.text ?? "", bundle: "com.apple.Safari") == [.web("google calendar", "")])
}
