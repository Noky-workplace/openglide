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
    /// The last turn ended with `generationComplete`. A `turnComplete` right after it belongs to the same turn.
    private var trailing = false

    public init() {}

    public enum Event: Equatable, Sendable {
        /// The server takes sound now.
        case ready
        /// The words changed.
        case words
        /// The final words of a turn. Its end may still follow.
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
    public static func setup(language: String, names: [String]) -> String {
        var hear: [String: Any] = ["languageCodes": [language], "mode": "VERBATIM"]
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
    public mutating func fresh() { parts = []; open = "" }

    public var text: String { (parts + [open]).filter { !$0.isEmpty }.joined(separator: " ") }

    public mutating func read(_ message: String) -> [Event] {
        guard let row = try? JSONSerialization.jsonObject(with: Data(message.utf8)) as? [String: Any] else { return [] }
        var out: [Event] = []
        if row["setupComplete"] != nil { out.append(.ready) }
        if row["goAway"] != nil { out.append(.leaving) }
        guard let content = row["serverContent"] as? [String: Any] else { return out }
        func words(_ name: String) -> String { ((content[name] as? [String: Any])?["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        // Each one replaces the last, since the server changes its mind about earlier words.
        let guess = words("interimInputTranscription"), sure = words("inputTranscription")
        if !guess.isEmpty { open = guess; trailing = false; out.append(.words) }
        if !sure.isEmpty { parts.append(sure); open = ""; trailing = false; out.append(.final) }
        let made = content["generationComplete"] as? Bool == true, over = content["turnComplete"] as? Bool == true
        if made { trailing = !over; out.append(.ended) } else if over { if trailing { trailing = false } else { out.append(.ended) } }
        return out
    }

    private static func json(_ o: [String: Any]) -> String { (try? JSONSerialization.data(withJSONObject: o)).map { String(decoding: $0, as: UTF8.self) } ?? "{}" }
}
