import Foundation

/// Chinese orders, Cantonese and Mandarin, in Traditional and Simplified characters, alone or mixed with English: "幫我open Safari，然後搵周杰倫".
/// Chinese has no spaces, so whole-word rules do not work on it. This file finds words in it and turns the plain orders
/// into their English twins, so they start as fast as English ones. Everything else goes to the AI as it was said.
public enum Han {
    static func isHan(_ c: Unicode.Scalar) -> Bool { (0x3400...0x9FFF).contains(c.value) || (0xF900...0xFAFF).contains(c.value) || (0x20000...0x323AF).contains(c.value) }
    public static func has(_ s: String) -> Bool { s.unicodeScalars.contains(where: isHan) }

    /// No spaces between two Chinese characters, one space between Chinese and anything else: "打 開Safari啦" is "打開 Safari 啦".
    public static func spaced(_ s: String) -> String {
        guard has(s) else { return s }
        var out = String.UnicodeScalarView(), last: Bool?, gap = false
        for c in s.unicodeScalars {
            if c == " " { gap = true; continue }
            let han = isHan(c), word = CharacterSet.alphanumerics.contains(c)
            if let last, last != han, word || gap, out.last.map({ CharacterSet.alphanumerics.contains($0) }) == true { out.append(" ") }
            else if gap, last != nil, !(han && last == true) { out.append(" ") }
            out.append(c); gap = false; last = han
        }
        return String(out)
    }

    /// Two characters are about one word.
    public static func count(_ s: String) -> Int {
        let han = s.unicodeScalars.filter(isHan).count
        return (han + 1) / 2 + s.split(whereSeparator: { $0 == " " || $0.unicodeScalars.contains(where: isHan) }).count
    }

    /// The words of folded text, with every Chinese character on its own, to compare two readings.
    static func words(_ s: String) -> [String] {
        s.split(separator: " ").flatMap { w in has(String(w)) ? w.map(String.init) : [String(w)] }
    }

    /// Joins two halves of a sentence as they are written.
    public static func join(_ a: String, _ b: String) -> String {
        guard let x = a.unicodeScalars.last, let y = b.unicodeScalars.first else { return a + b }
        return a + (isHan(x) && isHan(y) || "，。！？、；：".unicodeScalars.contains(x) ? "" : " ") + b
    }

    /// Simplified characters, so that 備忘錄 and 备忘录 compare the same. As it is where the system cannot do it.
    static func simple(_ s: String) -> String {
        has(s) ? s.applyingTransform(StringTransform("Hant-Hans"), reverse: false) ?? s : s
    }

    // MARK: what is said around an order

    private static let polite = #"^(?:唔該晒?|麻煩你?|麻烦你?|請你?|请你?|可唔可以|可不可以|能不能|可以|幫我手?|幫手|帮我|同我|替我|為我|为我|你|而家|依家|現在|现在|即刻|馬上|马上|快啲|快点|喂|嗱|咁|OK|please|can you|[，、,\s])+"#
    private static let tail = #"(?:一下|唔該晒?|謝謝你?|谢谢你?|多謝|please|[啦喇呀啊吧嘞咯嘛呢下，。！？、,.!?\s])+$"#
    /// The endings that only colour a sentence: "停啦" is "停".
    static func bare(_ k: String) -> String {
        guard has(k) else { return k }
        var s = Router.strip(k, #"^(?:唔該晒?|麻煩你?|请你?|請你?)(?=.)"#)
        while s.count > 1, let c = s.last, "啦喇呀啊吧嘞咯嘛呢嘅啫添先了 ".contains(c) { s.removeLast() }
        // "停停停" is "停".
        for n in 1...3 where s.count > n && s.count % n == 0 {
            let unit = String(s.prefix(n))
            if String(repeating: unit, count: s.count / n) == s { return unit }
        }
        return s
    }

    private static func groups(_ pattern: String, _ s: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: "(?i)^(?:" + pattern + ")$"), let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (1..<max(1, m.numberOfRanges)).map { Range(m.range(at: $0), in: s).map { s[$0].trimmingCharacters(in: .whitespaces) } ?? "" }
    }

    // MARK: names

    /// Chinese names of apps and home folders, and what the Mac calls them inside.
    private static let apps: [String: String] = {
        var out: [String: String] = [:]
        for (names, app) in [
            ("備忘錄 备忘录", "Notes"), ("訊息 短訊 信息 短信 訊息app", "Messages"), ("郵件 邮件 電郵 电邮", "Mail"), ("日曆 日历 行事曆", "Calendar"),
            ("提醒事項 提醒事项", "Reminders"), ("地圖 地图", "Maps"), ("相片 照片 相簿 相册", "Photos"), ("音樂 音乐", "Music"),
            ("計算機 计算机 計數機 計算器 计算器", "Calculator"), ("系統設定 系统设定 系統設置 系统设置 設定 设置 設置", "System Settings"), ("終端機 终端机 終端 终端", "Terminal"),
            ("訪達 访达", "Finder"), ("瀏覽器 浏览器", "browser"), ("谷歌瀏覽器 谷歌浏览器", "Google Chrome"), ("時鐘 时钟 鬧鐘 闹钟", "Clock"), ("天氣 天气", "Weather"),
            ("預覽程式 預覽 预览", "Preview"), ("通訊錄 通讯录 聯絡人 联系人", "Contacts"), ("微信", "WeChat"), ("播客", "Podcasts"), ("股市 股票", "Stocks"),
            ("語音備忘錄 语音备忘录", "Voice Memos"), ("捷徑 快捷指令", "Shortcuts"), ("活動監視器 活动监视器", "Activity Monitor"), ("無邊記 无边记", "Freeform"),
            ("字典 词典 辭典", "Dictionary"), ("書籍 图书", "Books"), ("下載項目 下载项 下載 下载", "Downloads"), ("桌面", "Desktop"), ("文件檔案 文稿", "Documents"),
        ] { for n in names.split(separator: " ") { out[String(n)] = app } }
        return out
    }()
    private static let byLength = apps.keys.sorted { $0.count > $1.count }

    /// The inside names of the apps this text names in Chinese, so that "打開備忘錄" counts as naming Notes.
    static func named(_ text: String) -> [String] { has(text) ? byLength.filter(text.contains).compactMap { apps[$0] } : [] }

    private static let sites = ["B站": "bilibili", "B 站": "bilibili", "b 站": "bilibili", "b站": "bilibili", "嗶哩嗶哩": "bilibili", "哔哩哔哩": "bilibili", "谷歌": "google", "油管": "youtube", "維基百科": "wikipedia", "维基百科": "wikipedia", "維基": "wikipedia", "亞馬遜": "amazon", "亚马逊": "amazon",
                                "地圖": "maps", "地图": "maps", "網上": "google", "上網": "google", "网上": "google", "上网": "google", "網絡": "google", "网络": "google"]
    /// Simplified characters in Traditional.
    public static func traditional(_ s: String) -> String { has(s) ? s.applyingTransform(StringTransform("Hans-Hant"), reverse: false) ?? s : s }
    /// Slips of SenseVoice in short orders: 搵 (find) written as 穩, a comma after 咗, and Safari between Chinese words.
    public static func mend(_ s: String) -> String {
        guard has(s) else { return s }
        var out = s
        for (slip, right) in [("(^|[，。,]|幫我|帮我|然後|然后)(?:穩|稳|揾)(?=下)", "$1搵"), ("咗，(?=呢|這|这|個|个|佢)", "咗"), ("(?i)\\bsa ?(?:three|free|fari|far)\\b", "Safari")] {
            out = out.replacingOccurrences(of: slip, with: right, options: .regularExpression)
        }
        return out
    }
    /// Sites the text names in Chinese.
    static func sites(in text: String) -> [String] { has(text) ? sites.filter { text.contains($0.key) }.map(\.value) : [] }
    private static func site(_ s: String) -> String? { sites[s] ?? (has(s) ? nil : Sites.name(s)) }

    // MARK: orders

    private static let open = "打開|打开|開啟|开启|啟動|启动|切換到|切换到|轉去|转到|返去|去到|開返|開個|開|开|去|open|launch"
    private static let press = #"撳一下|按一下|點一下|点一下|撳下|㩒|撳|按|點擊|点击|點選|点选|click|press"#
    private static let look = "搵下|搵|搜尋|搜索|搜寻|搜一下|搜|查一下|查下|查|找一下|找|search(?: for)?"
    private static let write = "輸入|输入|打字|鍵入|键入|type"
    /// A new order starts with one of these, so the words before it are whole.
    private static let verbs = "(?:" + polite.dropFirst().dropLast() + ")?(?:" + [open, press, look, write, "寫|写|新增|加|整|開新|播|send|發|发|傳|传|寄|回覆|回复|刪|删|閂|關|关|碌|捲|滾|滚|讀|读|睇|複製|复制|貼|粘贴|儲存|保存|set|play|copy|paste|scroll|close"].joined(separator: "|") + ")"
    private static let fixed: [(String, String)] = [
        ("複製|复制|copy", "copy"), ("貼上|粘貼|粘贴|paste", "paste"), ("全選|全选|選取全部|全部揀晒", "select all"), ("復原|还原|撤銷|撤销|undo", "undo"), ("重做|redo", "redo"),
        ("(?:開|开|打開|打开|新增|開個|新建)?(?:個|个|一個|一个)?新(?:分頁|標籤頁|标签页|標籤|tab)", "new tab"),
        ("(?:開|开|打開|打开|開個)?(?:個|个|一個|一个)?新(?:視窗|窗口|window)", "new window"),
        ("(?:去)?下一?(?:個|个)(?:分頁|標籤頁|标签页|標籤|tab)", "next tab"), ("(?:去)?上一?(?:個|个)(?:分頁|標籤頁|标签页|標籤|tab)", "previous tab"),
        ("(?:閂咗|閂|熄咗|關閉|关闭|關|关|關掉|关掉|close)(?:呢個|這個|这个)?(?:分頁|標籤頁|标签页|標籤|tab)", "close this tab"),
        ("(?:將|把)?(?:個|啲)?(?:音量|聲音|声音|聲|声)?(?:較|調|调|校|開|开)?(?:大聲|大声|大|高)(?:啲|一點|一点|些|點)", "volume up"), ("(?:音量|聲音|声音)(?:加大|調高|调高|提高|大啲)|(?:調高|调高|加大|提高|調大|调大)(?:音量|聲音|声音)", "volume up"),
        ("(?:將|把)?(?:個|啲)?(?:音量|聲音|声音|聲|声)(?:較|調|调|校)?(?:小|細|细|低)(?:啲|一點|一点|些|點)", "volume down"),
        ("(?:將|把)?(?:個|啲)?(?:音量|聲音|声音|聲|声)?(?:較|調|调|校)?(?:細聲|小聲|小声|細|低聲)(?:啲|一點|一点|些|點)", "volume down"), ("(?:音量|聲音|声音)(?:減細|調低|调低|降低|細啲)|(?:調低|调低|減低|降低|調小|调小)(?:音量|聲音|声音)", "volume down"),
        ("(?:暫停|暂停|停咗|停)(?:啲|個|个)?(?:音樂|音乐|歌)", "pause the music"), ("(?:播放|繼續播|继续播放|播返|繼續播放)(?:啲|個|个)?(?:音樂|音乐|歌)", "play the music"),
        ("(?:播|聽|听|轉|去)?下一?(?:首|隻)(?:歌|曲)?|(?:跳過|跳过)(?:呢|這|这)(?:首|隻)(?:歌)?", "next song"), ("(?:播|聽|听|轉|去)?上一?(?:首|隻)(?:歌|曲)?", "previous song"),
        ("(?:將|把)?(?:個|啲)?(?:螢幕|屏幕|畫面|mon|芒)(?:較|調|调|校)?(?:光|亮)(?:啲|一點|一点|些|點)", "make the screen brighter"), ("(?:將|把)?(?:個|啲)?(?:螢幕|屏幕|畫面|mon|芒)(?:較|調|调|校)?(?:暗)(?:啲|一點|一点|些|點)", "make the screen darker"),
        ("(?:影低|截圖|截图|截屏|截個圖|cap圖|cap低)(?:個|个)?(?:畫面|屏幕|螢幕|芒|mon)?", "take a screenshot"),
        ("(?:暫停|暂停|停咗|停)(?:呢|這|这)?(?:段|條|条|套|個|个)?(?:片|影片|視頻|视频|戲|电影|電影)", "pause the video"), ("(?:繼續播|继续播放|播返|繼續播放|播放)(?:呢|這|这)?(?:段|條|条|套|個|个)?(?:片|影片|視頻|视频|戲|电影|電影)", "play the video"),
        ("(?:重新整理|重新載入|重新载入|重新加載|重新加载|刷新|refresh|reload)(?:一下)?(?:呢|這|这)?(?:個|个)?(?:頁|页|版|網頁|网页|頁面|页面|網站|网站)?", "refresh the page"),
        ("(?:返|返回|回到|去)?上一?(?:頁|页|版)|返(?:去)?(?:上|前)一?(?:頁|页|版)", "go back"),
        ("(?:將|把)?(?:呢個|這個|这个|個)?(?:視窗|窗口)(?:縮到|缩到)?(?:最細|最小|最小化)|最小化(?:呢個|這個|这个)?(?:視窗|窗口)", "minimize the window"),
        ("(?:將|把)?(?:部機|部電腦|電腦|电脑|聲音|声音|音量)(?:較到|調到|设为|設為)?靜音", "mute the sound"), ("取消靜音|取消静音|開返聲|开声音|開返聲音", "unmute the sound"),
        ("(?:音量|聲音|声音)(?:較到|調到|调到|开到|開到)?(?:最大聲?|盡)|(?:較|開|調|调|开)到最大聲", "set the volume to max"),
        ("(?:全選|全选)(?:然後|然后|再|同埋|並|并)?(?:複製|复制)", "copy everything"),
        ("放大", "zoom in"), ("縮小|缩小", "zoom out"),
        ("(?:顯示|显示|睇下?|打開|打开|開|看)(?:我嘅|我的)?(?:通知中心|通知)", "show my notifications"),
        ("(?:碌|捲|滾|滚|滑|拉|去|轉|scroll)(?:動|动)?(?:返|到|落|下)*(?:去)?(?:最)?(?:底|底部|尾|最尾|最下面|最底)", "scroll to the bottom"),
        ("(?:碌|捲|滾|滚|滑|拉|去|轉|scroll)(?:動|动)?(?:返|到|回|上)*(?:去)?(?:最)?(?:頂|顶|頂部|顶部|最上面)", "scroll to the top"),
    ]
    private static let down = "落|下|落去|下去|向下|往下|落啲|落少少", up = "上|上去|向上|往上|返上去|上啲|上少少"
    private static func scroll(_ s: String) -> String? {
        let roll = "(?:碌|捲動|卷动|捲|滾動|滚动|滾|滚|滑動|滑动|滑|拉|scroll)", some = "((?:少少|啲|一點|一点|一啲|多啲|多點|多点|好多)?)"
        func order(_ way: String, _ much: String) -> String {
            "scroll " + way + (["好多", "多啲", "多點", "多点"].contains(much) ? " a lot" : much.isEmpty ? "" : " a little")
        }
        if let g = groups(roll + " ?(?:" + down + ")" + some, s) ?? groups("(?:向下|往下) ?" + roll + some, s) { return order("down", g[0]) }
        if let g = groups(roll + " ?(?:" + up + ")" + some, s) ?? groups("(?:向上|往上) ?" + roll + some, s) { return order("up", g[0]) }
        return nil
    }

    private static func trim(_ s: String) -> String {
        let core = Router.strip(Router.strip(spaced(s).trimmingCharacters(in: .whitespaces), "(?i)" + polite), "(?i)" + tail)
        return core.isEmpty ? s : core
    }

    /// The app at the start of `s`, its English name and what follows.
    private static func app(_ s: String) -> (name: String, rest: String)? {
        guard let n = byLength.first(where: s.hasPrefix) else { return nil }
        return (apps[n]!, Router.strip(String(s.dropFirst(n.count)), #"^(?: ?(?:app|程式|應用程式|应用|資料夾|文件夹)(?!\w))"#).trimmingCharacters(in: .whitespaces))
    }

    /// The English twin of one plain order, or nil when the AI has to read it.
    public static func order(_ raw: String) -> String? {
        guard has(raw) else { return nil }
        let s = trim(raw)
        for (say, english) in fixed where groups(say, s) != nil { return english }
        if let roll = scroll(s) { return roll }
        if let g = groups("(?:將|把)?(?:個)?(?:音量|聲音|声音)(?:較|調|调|校|設|设)?(?:到|去|成|做|為|为)? ?([0-9]{1,3}|[一二三四五六七八九十]{1,3}|一百) ?(?:%|percent|巴仙)?", s), let n = number(g[0]), n <= 100 { return "set volume to \(n)" }
        // "喺YouTube搵周杰倫" and "YouTube搜尋周杰倫".
        for front in ["", "(?:喺|在|去|上|用|打開|打开|open) ?"] {
            if let g = groups(front + "(.{1,12}?) ?(?:度|上面|上|入面|裡面|里面|裡|里)? ?(?:" + look + ") ?(.+)", s), let place = site(g[0]), whole(g[1]) { return "search \(place) for \(g[1])" }
        }
        if let g = groups("(?:" + look + ") ?(.+)", s), let g2 = groups("(.+?) ?(?:喺|在) ?(.{1,12}?)(?:度|上面|上)?", g[0]), let place = site(g2[1]), whole(g2[0]) { return "search \(place) for \(g2[0])" }
        if let g = groups("(?:google|谷歌) ?(?:一下|下)? ?(.+)", s), whole(g[0]) { return "google \(g[0])" }
        if let g = groups("(?:" + open + ") ?(.+)", s) {
            if let (name, rest) = app(g[0]) { return rest.isEmpty ? "open \(name)" : nil }
            let name = Router.strip(g[0], #" ?(?:app|程式|應用程式|应用)$"#)
            if let known = sites[name] { return "open \(known)" }
            return has(name) ? nil : "open \(name)"
        }
        if let g = groups("(?:" + press + ") ?(.+)", s) {
            let name = Router.strip(g[0], #" ?(?:個掣|掣|按鈕|按钮|鍵|键|button)$"#)
            guard whole(name), !points(name), count(name) <= 6 else { return nil }
            return "click \(name)"
        }
        if let g = groups("(?:" + write + ") ?(.+)", s), whole(g[0]) { return "type \(g[0])" }
        return nil
    }

    /// "五十", "二十五", "一百" or digits.
    private static func number(_ s: String) -> Int? {
        if let n = Int(s) { return n }
        if s == "一百" { return 100 }
        let ones = Array("零一二三四五六七八九"), bits = s.split(separator: "十", omittingEmptySubsequences: false).map(String.init)
        func one(_ t: String) -> Int? { t.count == 1 ? ones.firstIndex(of: Character(t)) : nil }
        switch bits.count {
        case 1: return one(s)
        case 2:
            guard let tens = bits[0].isEmpty ? 1 : one(bits[0]), let rest = bits[1].isEmpty ? 0 : one(bits[1]) else { return nil }
            return tens * 10 + rest
        default: return nil
        }
    }

    /// Search words, a label or text that is not about the screen and holds no second order.
    private static func whole(_ s: String) -> Bool {
        !s.isEmpty && s.count <= 40 && s.range(of: "然後|然后|跟住|跟着|之後|之后|接著|接着|同埋|順便|顺便|[，。；、：！？,;:!?]", options: .regularExpression) == nil
            && s.range(of: "^(?:呢|嗰|這|这|那|佢|我|第|最|樣|样|解|樣|算|過|过)", options: .regularExpression) == nil
    }

    /// The owner means the thing under the pointer or on the screen.
    static func points(_ s: String) -> Bool { s.range(of: "呢個|呢度|呢啲|呢頁|呢條|嗰個|嗰度|嗰啲|呢邊|這個|这个|這裡|这里|這裏|這邊|这边|這些|这些|那個|那个|那裡|那里|那邊|那边|那些", options: .regularExpression) != nil }

    /// What stands between two orders in one sentence.
    private static let joins = "(?i)" + "(?:[，、；。！？,;!?]|\\.(?=\\s))? *(?:然後再?|然后再?|跟住再?|跟着|之後再?|之后再?|接著|接着|同埋|順便|顺便|(?i:and then|then|and)(?!\\w))[，,]? *|[，；。！？,;!?] *(?:再)?|再(?=" + verbs + ")"

    /// The orders in one sentence, each in English when it is a plain one: "打開備忘錄然後撳新增" is "open Notes", "click 新增".
    public static func parts(_ raw: String) -> [String] {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard has(text) else { return [text] }
        // Quoted or dictated words are never cut.
        guard text.rangeOfCharacter(from: CharacterSet(charactersIn: "\"“”「」『』：:")) == nil else { return [text] }
        var out: [String] = []
        for piece in text.replacingOccurrences(of: joins, with: "\u{1}", options: .regularExpression).split(separator: "\u{1}") {
            let s = trim(String(piece))
            if s.isEmpty { continue }
            // "打開備忘錄寫低牛奶" has no joining word. The app opens first, whatever follows, unless the rest is about something in it.
            if let g = groups("(?:" + open + ") ?(.+)", s), let (name, rest) = app(g[0]), !rest.isEmpty, rest.range(of: "(?i)^" + verbs, options: .regularExpression) != nil {
                out.append("open \(name)"); out.append(order(rest) ?? rest)
            } else { out.append(order(s) ?? s) }
        }
        return out.isEmpty ? [text] : out
    }

    /// After one of these come words for a message or a field, and they can be anything.
    private static let dictated = "寫|写|輸入|输入|打字|鍵入|键入|記低|记下|記下|話俾|話畀|話比|話佢|講|讲|說|说|告訴|告诉|提醒|發|发|傳|传|寄|覆|回复|叫做|嗌做|(?<![a-z])(?:type|write|say|send|reply|tell|text|message|email|remind|ask|note|called|named)(?![a-z])"

    /// The orders in what was said so far, for instant mode, which starts the first while the owner says the next.
    /// A new one starts only at a command word, so "買牛奶同埋雞蛋" stays whole, and nothing is cut after dictated words.
    static func clauses(_ text: String, paused: Bool, ends: Set<String>) -> [Clauses.Clause] {
        var cuts: [(end: String.Index, next: String.Index, join: String)] = []
        let quoted = text.rangeOfCharacter(from: CharacterSet(charactersIn: "\"“”「」『』：:")) != nil
        func dictates(_ s: Substring) -> Bool { quoted || s.range(of: "(?i)" + dictated, options: .regularExpression) != nil }
        var from = text.startIndex, at = text.startIndex
        while !quoted, let r = text.range(of: joins, options: .regularExpression, range: at..<text.endIndex) {
            at = r.upperBound > r.lowerBound ? r.upperBound : text.index(after: r.lowerBound)
            guard r.lowerBound > from, !dictates(text[from..<r.lowerBound]) else { if dictates(text[from..<r.lowerBound]) { break }; continue }
            let rest = trim(String(text[r.upperBound...]))
            guard !rest.isEmpty, begins(rest) || rest.range(of: "(?i)^" + verbs, options: .regularExpression) != nil || OpenTalk.corrects(rest) else { continue }
            cuts.append((r.lowerBound, r.upperBound, String(text[r]))); from = r.upperBound
        }
        let starts = [text.startIndex] + cuts.map(\.next), stops = cuts.map(\.end) + [text.endIndex]
        return starts.indices.compactMap { i in
            var a = starts[i], b = stops[i]
            while a < b, text[a].isWhitespace || text[a].isPunctuation { a = text.index(after: a) }
            while b > a, text[text.index(before: b)].isWhitespace || text[text.index(before: b)].isPunctuation { b = text.index(before: b) }
            guard a < b else { return nil }
            let s = String(text[a..<b]), last = i == starts.count - 1, corrects = i > 0 && OpenTalk.corrects(s)
            let core = trim(Router.strip(s, "^(?:我想要?你?|我要你?|想)"))
            let verb = order(core)?.split(separator: " ").first.map(String.init) ?? (core.range(of: "(?i)^" + verbs, options: .regularExpression) != nil ? "do" : nil)
            let ended = paused && !dictates(text[a..<b]) && verb.map(ends.contains) == true && OpenTalk.pause(after: s) < 1
            return Clauses.Clause(text: s, key: Clauses.key(s), joiner: i == 0 ? .start : corrects ? .correction : .then, closer: !last ? .words : ended ? .pause : nil, verb: corrects ? nil : verb,
                                  dictates: dictates(text[a..<b]), at: text.distance(from: text.startIndex, to: a))
        }
    }

    /// The apps to open at the start, for Live. The last one is closed only when more words follow it.
    static func opens(_ text: String) -> [Live.Lead] {
        var out: [Live.Lead] = []
        let all = parts(text)
        for (i, p) in all.enumerated() {
            guard p.hasPrefix("open ") else { break }
            out.append(Live.Lead(OpenTalk.key(String(p.dropFirst(5))), closed: i < all.count - 1))
        }
        return out
    }

    /// The words begin an order of their own.
    static func begins(_ s: String) -> Bool { has(s) && s.range(of: "(?i)^" + verbs, options: .regularExpression) != nil }

    // MARK: what the end of a sentence says

    /// Ending on one of these, the owner is only drawing breath.
    private static let breath = "(?:然後|然后|跟住|之後|同埋|同|和|跟|喺|在|因為|因为|但係|但是|不過|不过|或者|將|把|俾|給|给|幫我|帮我|仲有|還有|还有|即係|就係|如果|關於|关于)$"
    private static let object = "(?:打開|打开|開啟|搵|搜尋|搜索|撳|點擊|点击|寫|写|輸入|输入|send|開|播|去)$"
    static func pause(_ k: String) -> Double? {
        guard has(k) else { return nil }
        if k.range(of: breath, options: .regularExpression) != nil { return 1.8 }
        if k.range(of: object, options: .regularExpression) != nil, k.range(of: "(?:返去|出去|落去|上去|入去|過去|过去)$", options: .regularExpression) == nil { return 1.3 }
        if let o = order(k), o.hasPrefix("open "), !named(k).isEmpty { return 0.5 }
        return nil
    }

    // MARK: sending

    private static let sendNo = "唔好|唔使|唔要|唔准|唔想|唔需要|咪|不要|不用|不准|不必|不想|不需要|別|别|未|勿|莫|(?i:\\b(?:don.?t|not|never|no|can.?t)\\b)", sendLater = "(?i:\\b(?:later|tomorrow|tonight|when|after|yet)\\b)|聽日|明天|明日|遲啲|遲下|晚點|晚点|稍後|稍后|等陣|等一陣|今晚|下次|第日|等到"
    /// The owner asks to send something to someone else. The same rules as in English: not with a no before it, not for later, not "send me".
    static func asksToSend(_ raw: String) -> Bool {
        for part in spaced(raw).components(separatedBy: CharacterSet(charactersIn: "，。！？；,.!?;")) where has(part) {
            let s = Router.strip(part, "唔該晒?")
            guard let r = s.range(of: "(?i)發送|发送|傳送|传送|送出|寄出|發出|发出|寄俾|寄給|寄给|寄去|發俾|發給|发给|傳俾|傳給|传给|轉發|转发|回覆|回复|覆返|(?<!\\w)(?:send|reply|forward)(?!\\w)", options: .regularExpression) else { continue }
            let before = String(s[..<r.lowerBound]), after = String(s[r.upperBound...])
            if before.range(of: sendNo, options: .regularExpression) != nil || s.range(of: sendLater, options: .regularExpression) != nil { continue }
            // "寫個回覆" names a thing.
            if before.range(of: "(?:個|个|封|嘅|的|寫|写|已|\\b(?i:a|an|the|my|your|this|that))\\s*$", options: .regularExpression) != nil { continue }
            if (s[r].hasSuffix("俾") || s[r].hasSuffix("給") || s[r].hasSuffix("给")) && after.hasPrefix("我") || after.range(of: "(?:俾|給|给)\\s*我|^\\s*(?i:me|us)\\b", options: .regularExpression) != nil { continue }
            return true
        }
        return false
    }
}
