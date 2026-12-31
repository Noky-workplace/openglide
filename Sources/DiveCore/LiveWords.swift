import Foundation

/// The messages between OpenGlide and Gemini's live transcription, and the words so far. No sound or network here, so tests can feed it.
/// The microphone sound goes there while the owner talks, so the words are almost ready when they stop.
public struct LiveWords: Sendable {
    public static let model = "gemini-3.5-transcribe-live"
    public static let host = "generativelanguage.googleapis.com"
    /// Google says about 100 names give the best results.
    static let mostNames = 100

    /// Whole parts of this talk, and the words still being heard.
    private var parts: [String] = [], open = ""
    /// Words of a turn that ended without final words, kept while the owner goes on in the next turn.
    private var held = ""
    /// The last turn ended with `generationComplete`. A `turnComplete` right after it belongs to the same turn.
    private var trailing = false

    public init() {}

    public enum Event: Equatable, Sendable {
        /// The server takes sound now.
        case ready
        /// The words changed.
        case words
        /// The final words of a turn. Its end may still follow, or never come.
        case final
        /// A turn is over, with or without words.
        case ended
        /// The server will close the connection soon.
        case leaving
    }

    public static func request(key: String) -> URLRequest {
        var c = URLComponents(string: "wss://\(host)/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent")!
        c.queryItems = [URLQueryItem(name: "key", value: key)]
        return URLRequest(url: c.url!)
    }

    /// `names` are words it should expect, such as the apps on this Mac. OpenGlide says itself when a turn starts and ends.
    /// `also` is a second language the owner mixes in.
    public static func setup(language: String, also: String = "", names: [String]) -> String {
        var hear: [String: Any] = ["languageCodes": also.isEmpty || also == language ? [language] : [language, also], "mode": "VERBATIM"]
        var seen = Set<String>()
        let list = names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && $0.count <= 40 && seen.insert($0.lowercased()).inserted }
        if !list.isEmpty { hear["customVocabulary"] = Array(list.prefix(mostNames)) }
        return json(["setup": ["model": "models/\(model)", "generationConfig": ["responseModalities": ["TEXT"]], "inputAudioTranscription": hear,
                               "realtimeInputConfig": ["automaticActivityDetection": ["disabled": true]]] as [String: Any]])
    }
    public static let start = #"{"realtimeInput":{"activityStart":{}}}"#
    public static let end = #"{"realtimeInput":{"activityEnd":{}}}"#

    /// 16 kHz mono sound as 16-bit numbers.
    public static func sound(_ samples: ArraySlice<Float>) -> String {
        var data = Data(capacity: samples.count * 2)
        for s in samples {
            let v = Int16(max(-1, min(1, s.isFinite ? s : 0)) * 32767).littleEndian
            withUnsafeBytes(of: v) { data.append(contentsOf: $0) }
        }
        return json(["realtimeInput": ["audio": ["data": data.base64EncodedString(), "mimeType": "audio/pcm;rate=16000"]]])
    }

    /// A new talk. What the server says about the last one is over by then.
    public mutating func fresh() { parts = []; open = ""; held = "" }

    /// The owner goes on after a pause, in a new turn. The server may never give final words for the last one, so what it heard stays.
    public mutating func more() {
        if !held.isEmpty, !open.isEmpty { parts.append(held) }
        if !open.isEmpty { held = open; open = "" }
    }

    public var text: String { Self.apart((parts + [held, open]).filter { !$0.isEmpty }.reduce("") { $0.isEmpty ? $1 : Han.join($0, $1) }) }

    /// Gemini sometimes leaves out the space between two sentences: "go to Google Calendar.Then", which would read as one name. "Example.Com" stays.
    static func apart(_ s: String) -> String {
        s.replacingOccurrences(of: #"(?<=[a-z]{2}[.?!])(?=[A-Z][a-zA-Z]*)(?!(?:Com|Org|Net|Io|Ai|App|Co|Hk|Cn|Tv|Dev)\b)"#, with: " ", options: .regularExpression)
    }

    /// The words are good enough to act on. Google does not always say that a turn is over, and waiting for it cost two seconds a request.
    /// `sinceEnd`: seconds since the server was told that the owner is done. `still`: seconds since the words last changed.
    public static func settled(sinceEnd: Double, still: Double, final: Bool, words: Bool, patience: Double = longest) -> Bool {
        guard words else { return sinceEnd >= patience }
        if final { return sinceEnd >= 0.1 && still >= 0.1 }
        return sinceEnd >= 0.4 && still >= 0.4 || sinceEnd >= 1.2
    }
    /// Seconds to wait when no word came at all, such as on a slow connection.
    public static let longest = 2.0
    /// The same for the first read of a hands-free talk. On the owner's Mac (2026-12-30) five short orders got no word in two seconds, and then all came
    /// 0.5 to 0.9 seconds after the next turn began. Words that come at all begin sooner than this after the end of talk, so the next turn starts now.
    public static let nudge = 0.8

    public mutating func read(_ message: String) -> [Event] {
        guard let row = try? JSONSerialization.jsonObject(with: Data(message.utf8)) as? [String: Any] else { return [] }
        var out: [Event] = []
        if row["setupComplete"] != nil { out.append(.ready) }
        if row["goAway"] != nil { out.append(.leaving) }
        guard let content = row["serverContent"] as? [String: Any] else { return out }
        func words(_ name: String) -> String { ((content[name] as? [String: Any])?["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        // Each one replaces the last, since the server changes its mind about earlier words.
        let guess = words("interimInputTranscription"), sure = words("inputTranscription")
        // A server that repeats the last turn in this one must not double it.
        func repeats(_ new: String) -> Bool { !held.isEmpty && Han.words(OpenTalk.plain(new)).starts(with: Han.words(OpenTalk.plain(held))) }
        if !guess.isEmpty { if repeats(guess) { held = "" }; open = guess; trailing = false; out.append(.words) }
        if !sure.isEmpty {
            // Late final words of the turn before this one.
            if !held.isEmpty, open.isEmpty || Self.alike(sure, held) > Self.alike(sure, open) { parts.append(sure); held = "" }
            else { if repeats(sure) { held = "" }; if !held.isEmpty { parts.append(held); held = "" }; parts.append(sure); open = "" }
            trailing = false; out.append(.final)
        }
        let made = content["generationComplete"] as? Bool == true, over = content["turnComplete"] as? Bool == true
        if made { trailing = !over; out.append(.ended) } else if over { if trailing { trailing = false } else { out.append(.ended) } }
        return out
    }

    /// How many different words two texts share.
    private static func alike(_ a: String, _ b: String) -> Int { Set(Han.words(OpenTalk.plain(a))).intersection(Han.words(OpenTalk.plain(b))).count }

    private static func json(_ o: [String: Any]) -> String { (try? JSONSerialization.data(withJSONObject: o)).map { String(decoding: $0, as: UTF8.self) } ?? "{}" }
}
