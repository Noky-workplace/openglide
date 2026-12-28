import Testing
@testable import DiveCore

@Test func quickSplitsOrders() {
    #expect(Quick.parts("Open Calculator and press seven.") == ["Open Calculator", "press seven"])
    #expect(Quick.parts("Open Calendar, then go to next month and click Today") == ["Open Calendar", "go to next month", "click Today"])
    #expect(Quick.parts("Open Notes. Go to Work") == ["Open Notes", "Go to Work"])
    #expect(Quick.parts("open drag and drop") == ["open drag", "drop"])
    #expect(Quick.parts("write \"a and b\"") == ["write \"a and b\""])
    #expect(Quick.parts("open version 5.6") == ["open version 5.6"])
}

@Test func quickFindsTheGoal() {
    #expect(Quick.goal("switch to Safari") == .app("Safari"))
    #expect(Quick.goal("open the Calendar app") == .app("Calendar"))
    #expect(Quick.goal("go to next month please") == .control("next month"))
    #expect(Quick.goal("press seven") == .only("seven", bare: false))
    #expect(Quick.goal("Next month") == .only("Next month", bare: true))
    for t in ["open this", "go to the second one", "click it", "done", "yes", "send", "I told him about it yesterday evening", "show me that"] { #expect(Quick.goal(t) == nil, "\(t)") }
}

@Test func quickClicksOnlyOneExactName() {
    let t = [Target(role: "button", label: "Today"), Target(role: "button", label: "next month"), Target(role: "row", label: "Inbox"), Target(role: "button", label: "Edit"), Target(role: "menu", label: "Edit"), Target(role: "menu", label: "File")]
    #expect(Quick.control("Next Month", bare: false, in: t) == 1)
    #expect(Quick.control("month", bare: false, in: t) == nil)
    #expect(Quick.control("Inbox", bare: false, in: t) == nil)
    #expect(Quick.control("Edit", bare: false, in: t) == nil)
    #expect(Quick.control("File", bare: true, in: t) == nil && Quick.control("File", bare: false, in: t) == 5)
}

@Test func aRowIsClickedOnlyWhenTheOwnerSaysClick() {
    let list = [Target(role: "row", label: "Wallpaper"), Target(role: "button", label: "Add")]
    #expect(Quick.control("Wallpaper", bare: false, rows: true, in: list) == 0)
    #expect(Quick.control("Wallpaper", bare: false, in: list) == nil && Quick.control("Wallpaper", bare: true, rows: true, in: list) == nil)
}
