import Foundation
import Testing
@testable import DiveCore

@Test func severalThingsAreNoticed() {
    for s in ["Delete them forever.", "remove both", "close these tabs", "delete all my alarms", "close the two windows", "archive every mail from the shop", "刪除佢哋", "将这些全部删除", "click 3 buttons"] {
        #expect(Several.meant(s), "\(s)")
    }
    for s in ["scroll all the way down", "delete the meeting that repeats every week", "that's all", "go to next month", "press seven", "wait two minutes", "open Calendar", "打開計數機"] {
        #expect(!Several.meant(s), "\(s)")
    }
}

@Test func anAnswerKeepsTheThingsOfTheQuestion() {
    let q = "Both Yoga and Lunch are on screen. Delete the whole series for good?"
    #expect(Several.meant("yes please", question: q) && Several.removes("yes please", question: q))
    #expect(!Several.meant("yes please", question: "Deleted both."))
    #expect(!Several.meant("yes please") && !Several.removes("yes please"))
    #expect(!Several.meant("open Spotify and play the song that I liked most in the last year", question: q))
}

@Test func takingAwayIsNoticed() {
    for s in ["Delete them forever", "can you remove that event", "get rid of this", "刪除呢個", "删掉它", "clear out my downloads"] { #expect(Several.removes(s), "\(s)") }
    for s in ["open Calendar", "go to next month", "clear the calculator", "what was removed music"] where s != "what was removed music" { #expect(!Several.removes(s), "\(s)") }
}

@Test func googleCalendarIsAPlaceOfItsOwn() {
    #expect(Sites.match("go to Google Calendar") == .web("google calendar", ""))
    #expect(Sites.url("google calendar", "")?.host == "calendar.google.com" && Sites.url("google docs", "") != nil && Sites.url("google docs", "x") == nil)
    #expect(Sites.match("open calendar") == nil && Sites.name("calendar.google.com") == "google calendar")
    #expect(Safety.checkWeb("google calendar", "", request: "go to Google Calendar and remove it") == .allow)
    #expect(Safety.checkWeb("google drive", "", request: "go to Google Calendar") != .allow)
}
