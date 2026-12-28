import Foundation

/// What `--bench-listen` says with the Mac's own voices, and how it counts wrong words. No sound or network here.
public enum EarTest {
    public struct Order: Sendable {
        /// The language of the voice, and what it says.
        public let voice: String, say: String
        /// Another right way to write it down.
        public let or: String
        /// The second language AI listening should expect. Nil: the owner's own setting.
        public let also: String?
        init(_ voice: String, _ say: String, or: String = "", also: String? = nil) { self.voice = voice; self.say = say; self.or = or; self.also = also }
    }

    /// The most telling ones first, as the test stops at the first refusal.
    public static let orders: [Order] = [
        Order("en", "Open Safari and search for flights to Tokyo"),
        Order("en", "Set the volume to thirty percent"),
        Order("zh_HK", "打開計算機"),
        Order("zh_HK", "將音量調到三十"),
        Order("zh_HK", "幫我打開備忘錄，然後新增一個備忘錄"),
        Order("zh_HK", "幫我打開 Safari，然後搜尋香港天氣"),
        Order("en", "Open System Settings and click Bluetooth"),
        Order("en", "Scroll down to the bottom"),
        Order("zh_HK", "搵下聽日香港嘅天氣"),
        Order("zh_HK", "閂咗呢個視窗"),
        Order("zh_CN", "打开计算器"),
        Order("zh_CN", "把声音调小一点"),
        Order("en", "Create a new note called groceries"),
        Order("en", "Stop"),
        Order("zh_CN", "打开计算器", also: "cmn-Hans-CN"),
        Order("zh_CN", "把声音调小一点", also: "cmn-Hans-CN"),
        Order("zh_CN", "打开 Safari 然后搜索北京天气", also: "cmn-Hans-CN"),
    ]

    /// Names every Mac has. The test sends no list of the owner's own apps.
    public static let names = ["OpenGlide", "Safari", "Notes", "Calculator", "System Settings", "Bluetooth", "Finder"]

    private static let numbers = ["thirty": "30", "percent": ""]

    /// The words to compare: no case, signs or old characters, and every Chinese character on its own.
    static func words(_ s: String) -> [String] {
        let digits = s.replacingOccurrences(of: "三十", with: "30").replacingOccurrences(of: "%", with: " ")
        return Han.words(Han.spaced(OpenTalk.plain(Han.simple(digits)))).map { numbers[$0] ?? $0 }.filter { !$0.isEmpty }
    }

    /// How many words differ: put in, left out or changed.
    static func distance(_ a: [String], _ b: [String]) -> Int {
        var row = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var before = row[0]; row[0] = i + 1
            for (j, y) in b.enumerated() {
                let up = row[j + 1]
                row[j + 1] = min(up + 1, row[j] + 1, before + (x == y ? 0 : 1))
                before = up
            }
        }
        return row[b.count]
    }

    public static func wrong(_ o: Order, heard: String) -> (wrong: Int, of: Int) {
        let h = words(heard), all = [o.say, o.or].filter { !$0.isEmpty }.map(words)
        let best = all.min { distance($0, h) < distance($1, h) } ?? []
        return (distance(best, h), best.count)
    }

    /// Where the voice really ends, without the quiet the Mac's voices leave at the end.
    public static func spoken(_ samples: [Float]) -> Int { (samples.lastIndex { abs($0) > 0.01 } ?? -1) + 1 }

    /// The first voice for a language in what `say -v ?` prints: "Sinji               zh_HK    # 你好！我叫善怡。"
    public static func voice(_ language: String, in list: String) -> String? {
        let rows = list.split(separator: "\n").compactMap { line -> (name: String, code: String)? in
            let head = line.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
            let parts = head.split(separator: " ").map(String.init)
            guard parts.count > 1, let code = parts.last else { return nil }
            return (parts.dropLast().joined(separator: " "), code)
        }
        let plain = ["Samantha", "Daniel", "Karen", "Sinji", "Sin-ji", "Tingting", "Ting-Ting"]
        let fits = rows.filter { $0.code.hasPrefix(language) }
        // English has joke voices too, so only a plain one will do there.
        return plain.compactMap { p in fits.first { $0.name.hasPrefix(p) } }.first?.name ?? (language == "en" ? nil : fits.first?.name)
    }
}
