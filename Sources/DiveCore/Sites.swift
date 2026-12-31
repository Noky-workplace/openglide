import Foundation

/// Sites Dive can open or search directly, so it never has to find the address bar.
public enum Sites {
    private static let table: [String: (home: String, search: String)] = [
        "google": ("https://www.google.com/", "https://www.google.com/search?q="),
        "youtube": ("https://www.youtube.com/", "https://www.youtube.com/results?search_query="),
        "instagram": ("https://www.instagram.com/", "https://www.instagram.com/explore/search/keyword/?q="),
        "wikipedia": ("https://en.wikipedia.org/", "https://en.wikipedia.org/w/index.php?search="),
        "reddit": ("https://www.reddit.com/", "https://www.reddit.com/search/?q="),
        "github": ("https://github.com/", "https://github.com/search?q="),
        "amazon": ("https://www.amazon.com/", "https://www.amazon.com/s?k="),
        "linkedin": ("https://www.linkedin.com/", "https://www.linkedin.com/search/results/all/?keywords="),
        "x": ("https://x.com/", "https://x.com/search?q="),
        "bilibili": ("https://www.bilibili.com/", "https://search.bilibili.com/all?keyword="),
        "tiktok": ("https://www.tiktok.com/", "https://www.tiktok.com/search?q="),
        "facebook": ("https://www.facebook.com/", "https://www.facebook.com/search/top?q="),
        "gmail": ("https://mail.google.com/", "https://mail.google.com/mail/u/0/#search/"),
        // Opens inside the Spotify app.
        "spotify": ("spotify:home", "spotify:search:"),
        "maps": ("https://www.google.com/maps", "https://www.google.com/maps/search/"),
        // Two words, so "open calendar" stays the Calendar app. An empty search address: only its first page.
        "google calendar": ("https://calendar.google.com/calendar/", "https://calendar.google.com/calendar/r/search?q="),
        "google drive": ("https://drive.google.com/", "https://drive.google.com/drive/search?q="),
        "google docs": ("https://docs.google.com/document/", ""),
        "google sheets": ("https://docs.google.com/spreadsheets/", ""),
        "google slides": ("https://docs.google.com/presentation/", ""),
    ]
    private static let alias = ["twitter": "x", "bili bili": "bilibili", "billy billy": "bilibili", "bilibili.com": "bilibili", "calendar.google.com": "google calendar", "drive.google.com": "google drive", "docs.google.com": "google docs", "sheets.google.com": "google sheets", "slides.google.com": "google slides", "mail.google.com": "gmail", "google maps": "maps", "you tube": "youtube", "insta": "instagram", "git hub": "github",
                                "linked in": "linkedin", "web": "google", "the web": "google", "internet": "google", "the internet": "google", "online": "google"]

    /// A known site name, or a plain domain such as example.com. Never a path or a full link.
    public static func name(_ raw: String) -> String? {
        let s = raw.lowercased().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " dot ", with: ".")
        let known = alias[s] ?? s
        if table[known] != nil { return known }
        let bare = known.hasPrefix("www.") ? String(known.dropFirst(4)) : known
        if bare.hasSuffix(".com"), table[String(bare.dropLast(4))] != nil { return String(bare.dropLast(4)) }
        return known.range(of: #"^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$"#, options: .regularExpression) != nil ? known : nil
    }

    public static func url(_ site: String, _ query: String) -> URL? {
        guard let site = name(site) else { return nil }
        guard let entry = table[site] else { return query.isEmpty ? URL(string: "https://\(site)/") : nil }
        if query.isEmpty { return URL(string: entry.home) }
        if entry.search.isEmpty { return nil }
        let plain = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        return query.addingPercentEncoding(withAllowedCharacters: plain).flatMap { URL(string: entry.search + $0) }
    }

    /// Apps with a search address of their own, so a search in them needs no AI and no Return key.
    private static let own = ["com.spotify.client": "spotify"]
    /// The site name of the app in front, when its address opens inside that same app.
    public static func own(_ bundle: String) -> String? { own[bundle] }

    private static let browsers: Set<String> = ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "com.brave.Browser", "com.microsoft.edgemac", "company.thebrowser.Browser", "company.thebrowser.dia",
                                                "com.operasoftware.Opera", "com.vivaldi.Vivaldi", "com.openai.atlas", "org.chromium.Chromium"]
    public static func browser(_ bundle: String) -> Bool { browsers.contains(bundle) }

    /// Page keys that mean something else in other apps: Command-R answers a mail in Mail.
    private static func page(_ raw: String, bundle: String) -> Step? {
        let said = Router.clean(raw), low = (Han.order(said) ?? said).lowercased()
        func hit(_ p: String) -> Bool { low.range(of: "^(?:" + p + ")$", options: .regularExpression) != nil }
        let web = browsers.contains(bundle)
        if web || bundle == "com.apple.finder" || bundle == "com.apple.systempreferences" {
            if hit("go back|go back (?:one|a) page|(?:go (?:back )?to |back to )?(?:the )?(?:previous|last) page") { return .key(["cmd", "["]) }
            if hit("go forward|(?:go )?forward (?:one|a) page") { return .key(["cmd", "]"]) }
        }
        if web, hit("(?:refresh|reload)(?: (?:the |this )?(?:page|site|website|tab))?") { return .key(["cmd", "r"]) }
        return nil
    }

    /// "Open Safari and search for flights": with a browser just opened, the words are for a web search.
    static func afterOpening(_ raw: String, bundle: String) -> Step? {
        guard browsers.contains(bundle) else { return nil }
        let said = Router.clean(raw), text = Han.has(said) ? said.replacingOccurrences(of: "^(?:搵下|搵|搜尋|搜索|搜寻|搜一下|搜|查一下|查下|查)(?=.)", with: "search for ", options: .regularExpression) : said
        let query = text.replacingOccurrences(of: #"(?i)^(search|look up)( for)? "#, with: "", options: .regularExpression)
        guard query != text, !query.isEmpty, query.count <= 80, url("google", query) != nil,
              query.range(of: #"(?i)^(for|my|this|that|it|the same|something|another|the page|呢|這|这|嗰|那|我)\b|\b(in|on|from) (my|this|that|the|here|it)\b|\b(then|and (click|open|play|send|type|scroll|go|find|select|press|show|tell|read|like|follow|message))\b"#,
                          options: .regularExpression) == nil else { return nil }
        return .web("google", query)
    }

    /// What to search for, when the order is only a search and names no place: "search for any GTA 6 video about chapter two".
    public static func query(_ raw: String) -> String? {
        let said = Router.clean(raw)
        let q = said.replacingOccurrences(of: #"(?i)^(?:search|look up|look|find)(?: me)?(?: for)? (?:(?:any|some) (?=\S))?"#, with: "", options: .regularExpression)
        // "Find" alone also means a button or a file, so it needs a video.
        guard q != said, !q.isEmpty, q.count <= 80, said.range(of: #"(?i)^(?:search|look up)\b|\b(?:videos?|clips?)\b"#, options: .regularExpression) != nil,
              q.range(of: #"(?i)^(for|on|in|my|this|that|these|those|it|here|the same|something|another|the page|the web|the internet)\b|\b(in|on|from) (my|this|that|the|here|it)\b|\b(then|and (click|open|play|send|type|scroll|go|find|select|press|show|tell|read|like|follow|message|add|save))\b|[;:!?]"#,
                      options: .regularExpression) == nil else { return nil }
        return q
    }
    /// The site a browser shows, from the title of its window: "(3) jazz - YouTube".
    public static func shown(_ title: String) -> String? {
        let known = ["youtube": "youtube", "google search": "google", "google": "google", "wikipedia": "wikipedia", "github": "github"]
        for p in title.replacingOccurrences(of: #"^\(\d+\) "#, with: "", options: .regularExpression).components(separatedBy: " - ").reversed().prefix(4) {
            let part = p.trimmingCharacters(in: .whitespaces).lowercased()
            if let s = known[part] { return s }
            // "周杰伦-哔哩哔哩_bilibili", with no spaces around the line.
            if part.hasSuffix("-bilibili") || part.hasSuffix("_bilibili") || part.hasSuffix("-哔哩哔哩") { return "bilibili" }
        }
        return nil
    }

    /// "Search for Coldplay" with Spotify in front, as in "open Spotify, and search for Coldplay".
    public static func inApp(_ raw: String, bundle: String) -> Step? {
        if let key = page(raw, bundle: bundle) { return key }
        guard let site = own[bundle] else { return nil }
        let query = Router.clean(raw).replacingOccurrences(of: #"(?i)^(search|look up)( for)? "#, with: "", options: .regularExpression)
        // "In my playlist", "that song" and longer tasks need the screen.
        guard query != Router.clean(raw), !query.isEmpty, query.count <= 80, url(site, query) != nil,
              query.range(of: #"(?i)^(for|my|this|that|it|the same|something|another)\b|\b(in|on|from|by) (my|this|that|the|here)\b|\b(then|and (click|open|play|send|type|scroll|go|find|select|press|show|tell|read|like|follow|message|add|save))\b|[;:!?]"#,
                          options: .regularExpression) == nil else { return nil }
        return .web(site, query)
    }

    /// Direct requests, with no model call. Longer tasks return nil.
    static func match(_ text: String) -> Step? {
        func groups(_ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: "(?i)^" + pattern + "$"),
                  let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
            return (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
        func step(_ site: String, _ query: String) -> Step? {
            guard let site = name(site) else { return nil }
            let long = query.range(of: #"(?i)\b(then|and (click|open|play|send|type|scroll|go|find|select|press|show|tell|read|like|follow|message))\b"#, options: .regularExpression) != nil
            return long || url(site, query) == nil ? nil : .web(site, query)
        }
        if let g = groups(#"(?:search|find|look up) (?:on |in )?(.+?) for (.+)"#), let s = step(g[0], g[1]) { return s }
        if let g = groups(#"(?:search|find|look up) (?:for )?(.+) (?:on|in) (.+?)"#), let s = step(g[1], g[0]) { return s }
        if let g = groups(#"(?:open|open up|launch|go to) (.+?)(?:,? and|,? then|, and then| and then|,) (?:search|look up|find)(?: for)? (.+)"#), let s = step(g[0], g[1]) { return s }
        if let g = groups(#"(?:search|go to|visit|open|open up|launch) (?:on |in )?(.+)"#), let s = step(g[0], "") { return s }
        if let g = groups(#"google (.+)"#), name(text) == nil, let s = step("google", g[0]) { return s }
        return nil
    }
}
