import Foundation
import Testing
@testable import DiveCore

@Test func seekKnowsWhatIsLookedFor() {
    func what(_ s: String) -> String? { Seek.goal(s)?.what }
    #expect(what("scroll till u find a math video.") == "a math video" && what("Scroll down until you see the comments") == "the comments" && what("keep scrolling until you find a cat video please") == "a cat video")
    #expect(what("scroll until I see my order from May") == "my order from May" && what("Scroll to find the price") == "the price")
    #expect(what("一直碌到搵到數學片為止") == "數學片" && what("往下滑直到看到評論") == "評論")
    #expect(Seek.goal("scroll up until you find the title")?.down == false && Seek.goal("scroll till you find a math video")?.down == true)
    for s in ["scroll down", "scroll down until you reach the end", "scroll until you find it", "scroll to the bottom", "find a math video", "I scrolled until I found a math video", "碌落去"] { #expect(Seek.goal(s) == nil, "\(s)") }
    #expect(Quick.parts("go to google, go to youtube, scroll till u find a math video and play it") == ["go to google", "go to youtube", "scroll till u find a math video", "play it"])
}
@Test func seekStopsAtTheThingItself() {
    let page = [Target(role: "button", label: "Math"), Target(role: "search", label: "Search"), Target(role: "link", label: "Cooking with fire"), Target(role: "link", label: "Calculus in 10 minutes")]
    var seen = Set<String>()
    let items = Seek.items(page, new: &seen)
    #expect(items.count == 3 && Seek.items(page, new: &seen).isEmpty)
    #expect(Seek.hit("click 3 \"Calculus in 10 minutes\"", in: items) == 2 && Seek.hit("wait", in: items) == nil && Seek.hit("click 9 \"x\"", in: items) == nil && Seek.hit("click 2 \"Calculus\"", in: items) == nil)
    let math = Seek.Goal(what: "a math video", down: true)
    #expect(Seek.literal(math, in: items) == nil && Seek.literal(Seek.Goal(what: "the video cooking with fire", down: true), in: items) == 1)
    #expect(Seek.turn(math, app: "Safari", items: items).contains("Looks for: \"a math video\"\nOn screen now:\n1 button \"Math\""))
}
