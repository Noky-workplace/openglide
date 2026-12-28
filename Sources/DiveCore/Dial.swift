import Foundation

/// The parts of the Mac that work the same in front of any app: sound, music and the brightness of the screen.
/// They need no control on the screen, no AI and no question.
public enum Dial: Equatable, Sendable {
    /// Percent.
    case volume(Int)
    /// Percent more, or less below zero.
    case louder(Int)
    case mute(Bool)
    /// The app that plays, whichever is in front.
    case playing(Bool)
    case next, previous
    /// Steps of the brightness keys, below zero for darker.
    case brighter(Int)

    /// What follows "mac" in a step line.
    static func parse(_ raw: String) -> Dial? {
        let bits = raw.lowercased().replacingOccurrences(of: "%", with: "").split(separator: " ").map(String.init)
        switch (bits.first, bits.dropFirst().first, bits.count) {
        case ("volume", "up"?, 2): return .louder(12)
        case ("volume", "down"?, 2): return .louder(-12)
        case ("volume", let n?, 2): return Int(n).map { .volume(max(0, min(100, $0))) }
        case ("brightness", "up"?, 2): return .brighter(3)
        case ("brightness", "down"?, 2): return .brighter(-3)
        case ("mute", nil, 1): return .mute(true)
        case ("unmute", nil, 1): return .mute(false)
        case ("play", nil, 1): return .playing(true)
        case ("pause", nil, 1): return .playing(false)
        case ("next", nil, 1): return .next
        case ("previous", nil, 1): return .previous
        default: return nil
        }
    }

    /// Whole orders that mean one of these. "Mute" alone stays out: in a call it means the microphone.
    public static func said(_ raw: String) -> Dial? {
        let s = Router.clean(raw).lowercased().replacingOccurrences(of: "%", with: " percent").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        func hit(_ p: String) -> Bool { s.range(of: "^(?:" + p + ")$", options: .regularExpression) != nil }
        let the = "(?:the |my |this )?", sound = "(?:volume|sound|audio|music)", some = "(?: (?:a (?:little|bit|little bit)|slightly))?", lots = "(?: a lot| way)"
        if hit("(?:turn )?" + the + "volume up" + some) || hit("turn (?:up )?" + the + sound + "(?: up)?" + some) && s.contains("up") || hit("(?:make it |a bit |a little )?louder(?: please)?") || hit("(?:raise|increase) " + the + "volume" + some) { return .louder(slightly(s) ? 6 : 12) }
        if hit("(?:turn )?" + the + "volume down" + some) || hit("turn (?:down )?" + the + sound + "(?: down)?" + some) && s.contains("down") || hit("(?:make it |a bit |a little )?(?:quieter|softer)(?: please)?") || hit("(?:lower|reduce|decrease) " + the + "volume" + some) { return .louder(slightly(s) ? -6 : -12) }
        if hit("(?:turn )?" + the + "volume up" + lots) || hit("turn up " + the + "volume" + lots) || hit("turn " + the + "volume" + lots + " up") || hit("(?:make it )?(?:much|a lot|way) louder") { return .louder(30) }
        if hit("(?:turn )?" + the + "volume down" + lots) || hit("turn down " + the + "volume" + lots) || hit("turn " + the + "volume" + lots + " down") || hit("(?:make it )?(?:much|a lot|way) (?:quieter|softer)") { return .louder(-30) }
        if hit("(?:turn |put )?" + the + "volume all the way up") || hit("turn up " + the + "volume all the way") { return .volume(100) }
        // Speech writes "fifty" as often as "50".
        let digits = s.contains("volume") ? Clauses.key(s) : s
        if let r = digits.range(of: #"^(?:(?:set|put|turn) )?(?:the |my )?(?:sound )?volume (?:up to |down to |to |at |on )?(\d{1,3}|half|max(?:imum)?|full)(?: percent)?$"#, options: .regularExpression) {
            let last = digits[r].split(separator: " ").last { $0 != "percent" }.map(String.init) ?? ""
            let n = Int(last) ?? (last == "half" ? 50 : 100)
            return n <= 100 ? .volume(n) : nil
        }
        if hit("(?:mute|silence) " + the + "(?:sound|volume|audio|mac|computer|speakers?)") || hit("(?:turn|switch) (?:off " + the + "(?:sound|volume|audio)|" + the + "(?:sound|volume|audio) off)") { return .mute(true) }
        if hit("unmute " + the + "(?:sound|volume|audio|mac|computer|speakers?)") || hit("(?:turn|switch) (?:on " + the + "(?:sound|volume|audio)|" + the + "(?:sound|volume|audio) (?:back )?on)") { return .mute(false) }
        let song = "(?:music|song|track|playback|podcast|video|movie|film)"
        if hit("(?:pause|stop) " + the + song) { return .playing(false) }
        if hit("(?:play|resume|continue|unpause) " + the + "(?:music|playback|podcast|video|movie|film)") || hit("resume " + the + song) { return .playing(true) }
        if hit("(?:go to |play |skip to )?" + the + "next (?:song|track)") || hit("skip " + the + "(?:song|track)") { return .next }
        if hit("(?:go (?:back )?to |play )?" + the + "(?:previous|last) (?:song|track)") { return .previous }
        let screen = "(?:screen|display|brightness)"
        if hit("(?:make |turn )?" + the + "(?:screen|display) brighter") || hit("(?:turn )?" + the + "brightness up") || hit("turn up " + the + "brightness") || hit("(?:increase|raise) " + the + screen + "(?: brightness)?") || s == "brighter" { return .brighter(3) }
        if hit("(?:make |turn )?" + the + "(?:screen|display) (?:darker|dimmer)") || hit("(?:turn )?" + the + "brightness down") || hit("turn down " + the + "brightness") || hit("(?:decrease|lower|reduce|dim) " + the + screen + "(?: brightness)?") || s == "dimmer" { return .brighter(-3) }
        return nil
    }
    private static func slightly(_ s: String) -> Bool { s.range(of: #"\b(?:a (?:little|bit)|slightly)\b"#, options: .regularExpression) != nil }
}
