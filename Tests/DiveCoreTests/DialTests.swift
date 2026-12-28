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
