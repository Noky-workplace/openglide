import Foundation

/// The language of OpenGlide's own window, menu and bar. Not the language it listens in.
public enum Interface: String, CaseIterable, Sendable {
    case system = "", english = "en", traditional = "zh-Hant", simplified = "zh-Hans"

    public static let key = "interfaceLanguage"
    /// How the choice is named in the settings. Each language keeps its own name, so it can be found from any other.
    public var name: String { switch self { case .system: "Same as this Mac"; case .english: "English"; case .traditional: "繁體中文"; case .simplified: "简体中文" } }

    private static let mac = Locale.preferredLanguages
    /// Only for pictures and tests: this language, whatever the settings say.
    public static let forced = Forced()
    public final class Forced: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Interface?
        public func set(_ i: Interface?) { lock.withLock { value = i } }
        var now: Interface? { lock.withLock { value } }
    }

    /// The language in use. Never `.system`.
    public static var current: Interface {
        if let f = forced.now { return f }
        return Interface(rawValue: UserDefaults.standard.string(forKey: key) ?? "").flatMap { $0 == .system ? nil : $0 } ?? of(mac)
    }

    /// The one that fits a Mac's languages, going by the first. Hong Kong, Macau and Taiwan write Traditional.
    public static func of(_ languages: [String]) -> Interface {
        let tag = languages.first?.lowercased().replacingOccurrences(of: "_", with: "-") ?? ""
        guard tag.hasPrefix("zh") || tag.hasPrefix("yue") || tag.hasPrefix("cmn") else { return .english }
        if tag.contains("hans") { return .simplified }
        return tag.contains("hant") || tag.hasPrefix("yue") || ["-hk", "-mo", "-tw"].contains(where: tag.hasSuffix) ? .traditional : .simplified
    }

    /// Apple names two settings differently in Hong Kong and Macau.
    static let hongKong = mac.first.map { $0.hasSuffix("HK") || $0.hasSuffix("MO") } ?? false
}

/// OpenGlide's own text in the language of its window. A text it does not know, such as an answer or a name, comes back as it is.
public func tr(_ english: String) -> String { Chinese.shared.text(english, Interface.current, hongKong: Interface.hongKong) }

/// Looks up OpenGlide's own texts. The rest of the app works with the English ones, also in the logs, and only what is shown goes through here.
public final class Chinese: @unchecked Sendable {
    public static let shared = Chinese()
    typealias Pair = (traditional: String, simplified: String)
    struct Pattern { let parts: [String], digits: [Bool], quoted: [Bool], to: Pair, weight: Int }
    let exact: [String: Pair], patterns: [Pattern]
    private let lock = NSLock()
    private var known: [String: String] = [:], kept: [String] = [], gaps: Set<String> = []

    init() {
        var exact: [String: Pair] = [:], patterns: [Pattern] = []
        for block in ChineseTexts.all.components(separatedBy: "\n\n") {
            let l = block.components(separatedBy: "\n")
            guard l.count == 3 else { continue }
            let to = (l[1], l[2])
            guard l[0].contains("{") else { exact[l[0]] = to; continue }
            var parts = [""], digits: [Bool] = [], quoted: [Bool] = [], rest = Substring(l[0])
            while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
                parts[parts.count - 1] += rest[..<open]
                digits.append(rest[open...close] == "{#}")
                quoted.append(parts.last!.hasSuffix("“") || parts.last!.hasSuffix("\""))
                parts.append(""); rest = rest[rest.index(after: close)...]
            }
            parts[parts.count - 1] += rest
            patterns.append(Pattern(parts: parts, digits: digits, quoted: quoted, to: to, weight: parts.reduce(0) { $0 + $1.count } + digits.filter { $0 }.count))
        }
        self.exact = exact
        // The one with the most words of its own fits best.
        self.patterns = patterns.sorted { $0.weight > $1.weight }
    }

    /// Words of the AI or the owner. They are shown as they are, even when they look like one of OpenGlide's own texts.
    public func keep(_ words: String) { lock.withLock { kept.append(words); if kept.count > 40 { kept.removeFirst() } } }

    /// Texts without a translation since the start, for the pictures of the window.
    public var missing: [String] { lock.withLock { gaps.sorted() } }

    public func text(_ english: String, _ to: Interface, hongKong: Bool = false) -> String {
        guard to == .traditional || to == .simplified, english.contains(where: { $0.isASCII && $0.isLetter }) else { return english }
        let key = to.rawValue + english
        if let done = lock.withLock({ kept.contains(english) ? english : known[key] }) { return done }
        var out = find(english, to == .traditional)
        if out == nil { _ = lock.withLock { gaps.insert(english) } }
        if hongKong, to == .traditional { out = out?.replacingOccurrences(of: "隱私權與安全性", with: "私隱與保安").replacingOccurrences(of: "麥克風", with: "咪高風") }
        lock.withLock { if known.count > 600 { known = [:] }; known[key] = out ?? english }
        return out ?? english
    }

    private func find(_ s: String, _ hant: Bool, depth: Int = 0) -> String? {
        if let e = exact[s] { return hant ? e.traditional : e.simplified }
        guard depth < 4, s.count < 1200 else { return nil }
        for p in patterns { if let got = Self.match(s, p) { return fill(p, got, hant, depth) } }
        // Several of its own lines, sentences or steps put together. All of them must be known, else it is somebody's text.
        func all(_ separator: String, _ joint: String, _ each: (String, Bool) -> String?) -> String? {
            let pieces = s.components(separatedBy: separator)
            guard pieces.count > 1 else { return nil }
            var out: [String] = []
            for (n, piece) in pieces.enumerated() {
                if piece.isEmpty { out.append(""); continue }
                guard let t = each(piece, n == pieces.count - 1) else { return nil }
                out.append(t)
            }
            return out.joined(separator: joint)
        }
        if let lines = all("\n", "\n", { piece, _ in self.find(piece, hant, depth: depth + 1) }) { return lines }
        if let sentences = all(". ", "", { piece, last in
            if last { return self.find(piece, hant, depth: depth + 1) }
            return self.find(piece + ".", hant, depth: depth + 1) ?? self.find(piece, hant, depth: depth + 1).map { $0 + "。" }
        }) { return sentences }
        return all(", ", "，") { piece, _ in self.find(piece, hant, depth: depth + 1) }
    }

    /// What stands in the gaps of a pattern, or nil when the text is another one.
    static func match(_ s: String, _ p: Pattern) -> [String]? {
        guard s.hasPrefix(p.parts[0]) else { return nil }
        var at = s.index(s.startIndex, offsetBy: p.parts[0].count), got: [String] = []
        for n in p.digits.indices {
            let next = p.parts[n + 1], last = n == p.digits.count - 1
            var end = s.endIndex
            if last {
                guard next.isEmpty || s[at...].hasSuffix(next) else { return nil }
                end = s.index(s.endIndex, offsetBy: -next.count)
            } else {
                guard let r = s.range(of: next, range: at..<s.endIndex) else { return nil }
                end = r.lowerBound
            }
            guard at < end else { return nil }
            let words = String(s[at..<end])
            if p.digits[n], !words.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) { return nil }
            got.append(words)
            at = last ? end : s.index(end, offsetBy: next.count)
        }
        return got
    }

    private func fill(_ p: Pattern, _ got: [String], _ hant: Bool, _ depth: Int) -> String {
        // A name inside quotes is on the screen or was said, so it stays.
        let words = got.enumerated().map { n, w in p.quoted[n] || p.digits[n] ? w : find(w, hant, depth: depth + 1) ?? w }
        var out = "", rest = Substring(hant ? p.to.traditional : p.to.simplified), next = 0
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            out += rest[..<open]
            let n = Int(rest[rest.index(after: open)..<close]).map { $0 - 1 } ?? next
            if words.indices.contains(n) { out += words[n] }
            next += 1; rest = rest[rest.index(after: close)...]
        }
        return out + rest
    }

    /// The same for the lines a setup script prints in Terminal.
    public static func script(_ script: String) -> String {
        guard Interface.current != .english, let echo = try? NSRegularExpression(pattern: #"echo "([^"]+)""#) else { return script }
        var out = script
        for m in echo.matches(in: script, range: NSRange(script.startIndex..., in: script)).reversed() {
            guard let r = Range(m.range(at: 1), in: script) else { continue }
            out.replaceSubrange(r, with: tr(String(script[r])))
        }
        return out
    }
}
