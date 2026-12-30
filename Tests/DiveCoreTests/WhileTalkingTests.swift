import Foundation
import Testing
@testable import DiveCore

private func say(_ o: [String: Any]) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: ["serverContent": o]), as: UTF8.self) }
private func interim(_ s: String) -> String { say(["interimInputTranscription": ["text": s]]) }

@Test func lastWordsDoNotWaitForAnEndThatNeverComes() {
    // Google sent no end of turn: still words are enough.
    #expect(!LiveWords.settled(sinceEnd: 0.3, still: 5, final: false, words: true))
    #expect(!LiveWords.settled(sinceEnd: 0.5, still: 0.1, final: false, words: true))
    #expect(LiveWords.settled(sinceEnd: 0.4, still: 0.4, final: false, words: true))
    #expect(LiveWords.settled(sinceEnd: 1.2, still: 0, final: false, words: true))
    #expect(LiveWords.settled(sinceEnd: 0.1, still: 0.1, final: true, words: true))
    // No words yet: a slow connection gets longer.
    #expect(!LiveWords.settled(sinceEnd: 1.5, still: 1.5, final: false, words: false) && LiveWords.settled(sinceEnd: 2, still: 2, final: false, words: false))
    // The first read of a hands-free talk gives up sooner, because the next one brings the words. Words that are there wait as before.
    #expect(LiveWords.settled(sinceEnd: 0.8, still: 9, final: false, words: false, patience: LiveWords.nudge) && !LiveWords.settled(sinceEnd: 0.7, still: 9, final: false, words: false, patience: LiveWords.nudge))
    #expect(!LiveWords.settled(sinceEnd: 0.9, still: 0.1, final: false, words: true, patience: LiveWords.nudge))
}

@Test func wordsBeforeAPauseStay() {
    var w = LiveWords()
    _ = w.read(interim("open notes and")); w.more()
    #expect(w.text == "open notes and")
    _ = w.read(interim("write milk")); #expect(w.text == "open notes and write milk")
    // The final words of the first half come late.
    _ = w.read(say(["inputTranscription": ["text": "Open Notes and"]])); #expect(w.text == "Open Notes and write milk")
    // A server that repeats everything does not double it.
    w.fresh(); _ = w.read(interim("open notes")); w.more(); _ = w.read(interim("Open Notes and write")); #expect(w.text == "Open Notes and write")
    // Two pauses, and never any final words.
    w.fresh(); for s in ["one", "two", "three"] { w.more(); _ = w.read(interim(s)) }
    #expect(w.text == "one two three")
    w.fresh(); _ = w.read(interim("open notes")); w.more(); _ = w.read(say(["inputTranscription": ["text": "Open Notes."]])); #expect(w.text == "Open Notes.")
}

@Test func politeWordsOpenEarlyToo() {
    for s in ["can you open Notes and", "um could you please open up Notes and", "I want you to open Notes and", "go to Notes and", "okay so switch to Notes, write"] {
        #expect(Live.opens(s).first == .init("notes", closed: true), "\(s)")
    }
    #expect(Live.opens("I want to say that you should open Notes").isEmpty && Live.opens("you can open Notes later").isEmpty && Live.opens("so what").isEmpty)
}

@Test func scoutOnlyOpens() {
    #expect(Scout.app("open Messages") == "Messages" && Scout.app(" open \"Visual Studio Code\". ") == "Visual Studio Code")
    for s in ["done", "click 3", "open", "open ", "I would open Notes", "web google.com", ""] { #expect(Scout.app(s) == nil, "\(s)") }
    #expect(!Scout.due("send a", last: "", asked: 0, since: 9) && Scout.due("send a message", last: "", asked: 0, since: 0))
    #expect(!Scout.due("send a message to", last: "send a message", asked: 1, since: 2) && !Scout.due("send a message to anna", last: "send a message", asked: 1, since: 0.2))
    #expect(Scout.due("send a message to anna", last: "send a message", asked: 1, since: 0.8) && !Scout.due("a b c d e f g h", last: "a", asked: 3, since: 9))
    #expect(Scout.turn("say \"hi\"\nnow", front: "Safari") == "App in front: Safari\nWords so far: \"say 'hi' now\"")
    #expect(Safety.harmlessOpen(app: "Notes", bundle: "com.apple.Notes"))
    #expect(!Safety.harmlessOpen(app: "Terminal", bundle: "com.apple.Terminal") && !Safety.harmlessOpen(app: "System Settings", bundle: "com.apple.systempreferences") && !Safety.harmlessOpen(app: "Notes", bundle: ""))
}

@Test func aPauseDoesNotSplitASentence() {
    #expect(OpenTalk.joins("send a message to", "anna that I am late") && OpenTalk.joins("open notes", "and write milk"))
    #expect(!OpenTalk.joins("open notes", "open safari") && !OpenTalk.joins("play some jazz", "what is the weather"))
    #expect(OpenTalk.joins("play some music", "by Miles Davis") && OpenTalk.joins("find the file", "budget", gap: 0.5) && !OpenTalk.joins("find the file", "budget", gap: 1.5))
    #expect(!OpenTalk.joins("go to next month", "go to today please", gap: 0.3) && !OpenTalk.joins("go to next month", "yeah I told him", gap: 0.3) && OpenTalk.joins("go to the", "next month", gap: 0.3))
    #expect(!OpenTalk.joins("find the file", "no the other one", gap: 0.2) && !OpenTalk.joins("find the file", "stop", gap: 0.2))
    #expect(!OpenTalk.joins("send a message to", "stop") && !OpenTalk.joins("send a message to", "no open safari") && !OpenTalk.joins("yes", "and write milk"))
}
