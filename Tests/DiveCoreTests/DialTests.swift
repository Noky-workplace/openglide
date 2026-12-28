import Foundation
import Testing
@testable import DiveCore

@Test func soundAndMusicNeedNoAI() {
    let said: [String: Dial] = [
        "volume up": .louder(12), "turn the volume up": .louder(12), "turn up the volume": .louder(12), "turn the volume up a bit": .louder(6), "louder": .louder(12), "Turn it down": .louder(0),
        "turn down the music": .louder(-12), "make it quieter": .louder(-12), "turn the volume down a lot": .louder(-30),
        "set the volume to 40": .volume(40), "volume 40 percent": .volume(40), "Volume to 40%": .volume(40), "set volume to max": .volume(100), "put the volume at half": .volume(50),
        "mute the sound": .mute(true), "turn off the sound": .mute(true), "unmute the mac": .mute(false), "turn the sound back on": .mute(false),
        "pause the music": .playing(false), "stop the music": .playing(false), "resume the music": .playing(true), "next song": .next, "skip this song": .next, "play the previous song": .previous,
        "make the screen brighter": .brighter(3), "turn down the brightness": .brighter(-3), "dim the screen": .brighter(-3),
    ]
    for (s, d) in said where s != "Turn it down" { #expect(Dial.said(s) == d, "\(s) gave \(String(describing: Dial.said(s)))") }
    for s in ["mute", "mute me", "turn it down", "play music by Coldplay", "play the next video", "stop", "pause", "turn up", "turn the page", "volume 300", "turn the music app on", "what song is this", "play the song Yellow", "set the volume to 40 and open Notes"] {
        #expect(Dial.said(s) == nil, "\(s) gave \(String(describing: Dial.said(s)))")
    }
    var r = Router()
    for (s, d) in ["大聲啲": Dial.louder(12), "較細聲啲": .louder(-12), "调大音量": .louder(12), "音量調到50": .volume(50), "暫停音樂": .playing(false), "下一首": .next, "播下一首歌": .next, "個芒光啲": .brighter(3), "屏幕暗一点": .brighter(-3)] {
        #expect(r.match(s, now: 0) == .steps([.mac(d)]), "\(s) gave \(String(describing: r.match(s, now: 0)))")
    }
    #expect(r.match("take a screenshot", now: 0) == .steps([.key(["cmd", "shift", "3"])]) && r.match("截圖", now: 0) == .steps([.key(["cmd", "shift", "3"])]))
}

@Test func macStepsOfTheAI() {
    #expect(Step.parse("mac volume 40") == .mac(.volume(40)) && Step.parse("mac volume up") == .mac(.louder(12)) && Step.parse("mac pause") == .mac(.playing(false)))
    #expect(Step.parse("mac explode") == nil && Step.parse("mac") == nil && Step.parse("mac mute now") == nil)
    #expect(Safety.check(.mac(.mute(true)), target: nil, focus: nil, bundle: "com.apple.Terminal") == .allow)
}

@Test func laterPartsWithoutAI() {
    #expect(Router.plain("open a new tab", bundle: "com.apple.Safari") == [.key(["cmd", "t"])])
    #expect(Router.plain("search YouTube for jazz", bundle: "com.apple.Safari") == [.web("youtube", "jazz")])
    #expect(Router.plain("search for Coldplay", bundle: "com.spotify.client") == [.web("spotify", "Coldplay")])
    #expect(Router.plain("turn the volume up", bundle: "com.spotify.client") == [.mac(.louder(12))])
    for s in ["close the tab", "press return", "type hello", "open Notes", "click Save", "stop", "write milk", "open YouTube"] { #expect(Router.plain(s, bundle: "com.apple.Safari") == nil, "\(s)") }
}

@Test func everydayPageAndWindowOrders() {
    var r = Router()
    let safari = "com.apple.Safari"
    for s in ["go back", "Go back to the last page.", "previous page", "返上一頁", "上一页"] { #expect(Sites.inApp(s, bundle: safari) == .key(["cmd", "["]), "\(s)") }
    for s in ["refresh the page", "reload", "重新整理", "刷新一下"] { #expect(Sites.inApp(s, bundle: safari) == .key(["cmd", "r"]), "\(s)"); #expect(Sites.inApp(s, bundle: "com.apple.mail") == nil, "\(s)") }
    for s in ["go back to the restaurant", "go back to Notes", "refresh my memory", "the last page was good"] { #expect(Sites.inApp(s, bundle: safari) == nil, "\(s)") }
    #expect(r.match("minimize this window", now: 0) == .steps([.key(["cmd", "m"])]) && r.match("將視窗縮到最細", now: 0) == .steps([.key(["cmd", "m"])]))
    #expect(r.match("reopen the tab I closed", now: 0) == .steps([.key(["cmd", "shift", "t"])]))
    #expect(r.match("select all and copy", now: 0) == .steps([.key(["cmd", "a"]), .key(["cmd", "c"])]) && r.match("全選然後複製", now: 0) == r.match("copy all", now: 0))
    for (s, d) in ["set volume to fifty percent": Dial.volume(50), "turn the volume all the way up": .volume(100), "音量較到五十": .volume(50), "音量調到二十五": .volume(25), "聲音較到最大聲": .volume(100),
                   "pause the video": .playing(false), "play the video": .playing(true), "暫停條片": .playing(false), "取消靜音": .mute(false), "將部機靜音": .mute(true)] {
        #expect(r.match(s, now: 0) == .steps([.mac(d)]), "\(s) gave \(String(describing: r.match(s, now: 0)))")
    }
    for s in ["唔好靜音", "make this full screen", "the video was long", "I paused the video", "上一頁係咩"] { #expect(r.match(s, now: 0) == nil, "\(s)") }
}

@Test func aSearchRightAfterOpeningTheBrowser() {
    #expect(Router.plain("search for flights to Tokyo", bundle: "com.google.Chrome", opened: true) == [.web("google", "flights to Tokyo")])
    #expect(Router.plain("搵東京機票", bundle: "com.apple.Safari", opened: true) == [.web("google", "東京機票")])
    // Without that, the page in front may have its own search.
    #expect(Router.plain("search for flights to Tokyo", bundle: "com.google.Chrome") == nil && Router.plain("search for flights", bundle: "com.apple.Notes", opened: true) == nil)
    for s in ["search for my order in this list", "search it", "look up that word"] { #expect(Router.plain(s, bundle: "com.apple.Safari", opened: true) == nil, "\(s)") }
    #expect(Safety.checkWeb("google", "東京機票", request: "打開Safari搵東京機票") == .allow && Safety.checkWeb("google", "flights to Tokyo", request: "open Chrome and search for flights to Tokyo") == .allow)
}
