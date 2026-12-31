import Foundation
import Testing
@testable import DiveCore

@Test func chineseOrdersHaveEnglishTwins() {
    let twins = [
        "打開備忘錄": "open Notes", "打开备忘录": "open Notes", "開備忘錄啦": "open Notes", "幫我開Safari": "open Safari", "唔該幫我open Safari。": "open Safari", "麻煩你打開計數機": "open Calculator",
        "去日曆": "open Calendar", "打 開 日 曆": "open Calendar", "帮我打开系统设置": "open System Settings", "打開YouTube": "open YouTube", "開谷歌": "open google",
        "喺YouTube搵周杰倫": "search youtube for 周杰倫", "在 YouTube 搜索周杰伦的歌": "search youtube for 周杰伦的歌", "YouTube搵陳奕迅": "search youtube for 陳奕迅", "上網搵香港天氣": "search google for 香港天氣",
        "搵周杰倫喺Spotify": "search spotify for 周杰倫", "google一下香港天文台": "google 香港天文台",
        "撳儲存": "click 儲存", "点击保存按钮": "click 保存", "撳一下「儲存」": "click 「儲存」", "撳Save掣": "click Save", "撳七": "click 七",
        "碌落啲": "scroll down a little", "碌落去": "scroll down", "向下滾動": "scroll down", "往上滑": "scroll up", "碌到底": "scroll to the bottom", "碌返上最頂": "scroll to the top", "碌返上頂": "scroll to the top", "碌落底": "scroll to the bottom", "碌返上去": "scroll up", "滚动到顶部": "scroll to the top",
        "複製": "copy", "貼上": "paste", "全选": "select all", "開新分頁": "new tab", "打开新标签页": "new tab", "閂咗呢個分頁": "close this tab", "放大": "zoom in", "睇下通知": "show my notifications",
        "輸入你好世界": "type 你好世界",
    ] as [String: String?]
    for (say, twin) in twins { #expect(Han.order(say) == twin, "\(say) gave \(Han.order(say) ?? "nil")") }
}

@Test func chineseWithMeaningGoesToTheAI() {
    // Talk, questions and orders about something on the screen are never turned into a click or an open.
    for say in ["點解會咁", "點樣開燈", "点样做", "打開備忘錄嘅設定", "開心", "撳呢個", "撳第一個", "点那个", "搵周杰倫", "去邊度食飯", "開門", "上星期買咗啲嘢", "寫封信俾阿媽", "open Safari"] {
        #expect(Han.order(say) == nil, "\(say) gave \(Han.order(say) ?? "nil")")
    }
}

@Test func chineseOrdersFallIntoParts() {
    #expect(Han.parts("打開備忘錄然後撳新增") == ["open Notes", "click 新增"])
    #expect(Han.parts("打開計數機，撳七，再撳八") == ["open Calculator", "click 七", "click 八"])
    #expect(Han.parts("打開備忘錄寫低買牛奶") == ["open Notes", "寫低買牛奶"])
    #expect(Han.parts("open Safari 跟住喺YouTube搵周杰倫") == ["open Safari", "search youtube for 周杰倫"])
    #expect(Han.parts("open Notes and 寫低牛奶") == ["open Notes", "寫低牛奶"])
    #expect(Han.parts("寫：買牛奶，然後返屋企") == ["寫：買牛奶，然後返屋企"])
    #expect(Han.parts("再見") == ["再見"])
    #expect(Quick.goal("open Notes") == .app("Notes"))
    #expect(Quick.goal("寫低買牛奶同埋雞蛋") == nil)
}

@Test func chineseRunsWithNoAI() {
    var r = Router()
    #expect(r.match("打開Safari啦。", now: 0) == .steps([.open("Safari")]))
    #expect(r.match("喺YouTube搵周杰倫", now: 0) == .steps([.web("youtube", "周杰倫")]))
    #expect(r.match("碌落去", now: 0) == .steps([.scroll(12)]))
    #expect(r.match("撳儲存", now: 0) == .clickLabel("儲存"))
    #expect(r.match("幫我寫封email俾阿明", now: 0) == nil)
    #expect(Live.opens("打開備忘錄然後寫") == [Live.Lead("notes", closed: true)])
    #expect(Live.opens("打開備忘錄") == [Live.Lead("notes", closed: false)])
    #expect(Live.opens("我想打開個心") == [])
    let seven = [Target(role: "button", label: "7"), Target(role: "button", label: "8")]
    #expect(Router.find("七", in: seven) == 0)
}

@Test func chineseStopsAndTalk() {
    for w in ["停", "停！", "停停停", "停啦", "停低", "等陣", "等一下", "取消", "算啦", "停止"] { #expect(OpenTalk.kind(w) == .stop, "\(w)") }
    for w in ["嗯", "係呀", "好呀", "多謝", "哈哈哈", "哦", "唔該晒", "好的"] { #expect(OpenTalk.kind(w) == .ignore, "\(w)") }
    for w in ["唔好聽啦", "停止聆聽"] { #expect(OpenTalk.kind(w) == .off, "\(w)") }
    for w in ["停車場喺邊", "打開備忘錄", "取消聽日個會議", "等一下幫我開燈"] { #expect(OpenTalk.kind(w) == .request, "\(w)") }
    #expect(OpenTalk.corrects("唔係，開Safari"))
    #expect(OpenTalk.corrects("不对，是第二个"))
    #expect(!OpenTalk.corrects("唔好意思，開Safari"))
    #expect(OpenTalk.follows("然後send俾佢"))
    #expect(OpenTalk.approves("好呀") && OpenTalk.approves("确认") && !OpenTalk.approves("唔好"))
    #expect(OpenTalk.refuses("唔好呀") && OpenTalk.refuses("停") && !OpenTalk.refuses("好"))
    #expect(OpenTalk.direct("OpenGlide，打開備忘錄") == "打開備忘錄")
    #expect(OpenTalk.direct("open glide打開備忘錄") == "打開備忘錄")
    #expect(OpenTalk.points("撳呢個") && !OpenTalk.points("撳儲存"))
}

@Test func chinesePauses() {
    for w in ["打開備忘錄然後", "幫我", "send俾", "打開Safari同埋"] { #expect(OpenTalk.pause(after: w) >= 1.6, "\(w)") }
    for w in ["打開", "幫我搵"] { #expect(OpenTalk.pause(after: w) >= 1 && OpenTalk.pause(after: w) < 1.6, "\(w)") }
    #expect(OpenTalk.pause(after: "打開備忘錄") == 0.5)
    #expect(OpenTalk.pause(after: "寫低買牛奶") == 0.65)
    #expect(OpenTalk.joins("打開備忘錄然後", "寫低買牛奶"))
    #expect(OpenTalk.joins("幫我搵一啲", "平嘅機票", gap: 0.5))
    #expect(!OpenTalk.joins("碌落去", "打開備忘錄", gap: 0.5))
}

@Test func chineseButtonsAsk() {
    func click(_ label: String, bundle: String = "com.apple.mail") -> Verdict { Safety.check(.click(0), target: Target(role: "button", label: label), focus: nil, bundle: bundle) }
    for label in ["刪除", "删除邮件", "傳送", "发送", "立即購買", "確認付款", "移到垃圾桶", "發佈", "分享", "登出", "允許", "全部回覆", "清空廢紙簍"] {
        guard case .confirm = click(label) else { Issue.record("\(label) should ask"); continue }
    }
    for label in ["儲存", "保存", "返回", "搜尋", "新增備忘錄", "已傳送", "已发送邮件", "設定", "下一頁", "開啟"] { #expect(click(label) == .allow, "\(label)") }
    guard case .confirm = click("執行", bundle: "com.apple.Terminal") else { Issue.record("執行 should ask in Terminal"); return }
    #expect(Safety.sends(Target(role: "button", label: "傳送")) && Safety.sends(Target(role: "button", label: "发送")) && !Safety.sends(Target(role: "button", label: "已傳送")))
}

@Test func chineseSendOnlyWhenAsked() {
    for yes in ["傳送俾阿明", "幫我send俾阿明", "把这封邮件发送给小王", "回覆佢話我遲到", "唔該發送", "寫封email俾阿明，然後send出去", "send it to 陳大文"] { #expect(Safety.askedToSend(yes), "\(yes)") }
    for no in ["唔好send住", "寫封email俾阿明", "聽日先send", "send俾我", "發給我", "不要发送", "寫個回覆", "don't send it to 陳大文", "send me 陳大文 的電話", "發現咗咩"] { #expect(!Safety.askedToSend(no), "\(no)") }
}

@Test func chineseNamesCountAsSaid() {
    #expect(Safety.checkOpen(app: "Notes", bundle: "com.apple.Notes", alias: "Notes", request: "打開備忘錄") == .allow)
    #expect(Safety.checkOpen(app: "Safari", bundle: "com.apple.Safari", alias: nil, request: "幫我開Safari啦") == .allow)
    #expect(Safety.checkOpen(app: "Mail", bundle: "com.apple.mail", alias: nil, request: "打開備忘錄") != .allow)
    #expect(Safety.checkWeb("youtube", "周杰倫", request: "喺YouTube搵周杰倫") == .allow)
    #expect(Safety.checkWeb("youtube", "密碼", request: "喺YouTube搵周杰倫") != .allow)
    #expect(Safety.checkWeb("google", "香港天氣", request: "上網搵香港天氣") == .allow)
}

@Test func chineseIsWrittenWithoutSpaces() {
    #expect(Han.spaced("打 開Safari啦") == "打開 Safari 啦")
    #expect(Han.spaced("open the Notes") == "open the Notes")
    #expect(Han.spaced(" a  b") == " a  b")
    #expect(Han.join("打開", "備忘錄") == "打開備忘錄" && Han.join("open", "備忘錄") == "open 備忘錄" && Han.join("open", "Notes") == "open Notes")
    #expect(Han.count("打開備忘錄") == 3 && Han.count("open Notes now") == 3 && Han.count("幫我open Safari") == 3)
    #expect(Step.fits("新增", Target(role: "button", label: "新增備忘錄")))
}

@Test func macLanguagesSuggestChinese() {
    #expect(SpeechLanguage.likely(["en-GB", "yue-Hant-HK", "zh-Hant-HK"]) == "yue-Hant-HK")
    #expect(SpeechLanguage.likely(["en-US", "zh-Hans-CN"]) == "cmn-Hans-CN")
    #expect(SpeechLanguage.likely(["en-US", "cs-CZ"]) == "")
}

@Test func chineseOrdersStartWhileTheOwnerGoesOn() {
    func texts(_ s: String, paused: Bool = false) -> [String] { Clauses.split(s, paused: paused).filter(\.closed).map(\.text) }
    #expect(texts("打開計數機，撳七，再撳八") == ["打開計數機", "撳七"])
    #expect(Clauses.split("我想睇下個月然後打開第一個").map(\.text) == ["我想睇下個月", "打開第一個"])
    let wish = Clauses.split("我想睇下個月，然後撳今日")
    #expect(wish.count == 2 && Clauses.early(wish[0]))
    #expect(texts("撳新增跟住撳儲存") == ["撳新增"])
    #expect(texts("碌落去", paused: true) == ["碌落去"] && texts("碌落去") == [])
    // Dictated words can hold anything, and a list is one thing.
    #expect(texts("寫低買牛奶，然後打開燈") == [] && texts("send俾陳大文話我遲到，然後打開燈") == [])
    #expect(texts("搵牛奶同埋雞蛋") == [] && texts("寫：買牛奶，然後返屋企") == [])
    // The words after a correction change what came before.
    let fixed = Clauses.split("打開備忘錄，唔係，打開日曆").contains { $0.corrects }
    #expect(fixed)
    var t = Clauses.Tracker()
    let one = t.feed("打開計數機", paused: false), two = t.feed("打開計數機，撳", paused: false)
    #expect(one.isEmpty && two.count <= 1)
    let ready = t.feed("打開計數機，撳七", paused: false)
    #expect(ready.map(\.text) == ["打開計數機"] || ready.isEmpty)
    let end = Clauses.ending(started: [(Clauses.key("打開計數機"), true)], said: "打開計數機，撳七。")
    #expect(end.rest == "撳七。" && end.drop.isEmpty && end.mismatch.isEmpty && !end.halt)
}

@Test func bilibiliNeedsNoAI() {
    #expect(Sites.url("bilibili", "周杰伦")?.absoluteString == "https://search.bilibili.com/all?keyword=%E5%91%A8%E6%9D%B0%E4%BC%A6")
    func plan(_ s: String) -> [Step]? { Router.plain(s, bundle: "com.apple.finder") }
    #expect(plan("search Bilibili for black holes") == [.web("bilibili", "black holes")])
    #expect(plan("search for jazz on billy billy") == [.web("bilibili", "jazz")])
    #expect(plan("go to Bilibili") == [.web("bilibili", "")])
    for s in ["喺B站搵周杰倫", "在哔哩哔哩搜索周杰伦", "上B站搜周杰伦"] { #expect(Han.order(s)?.hasPrefix("search bilibili for 周杰") == true, "\(s): \(Han.order(s) ?? "nil")") }
    #expect(Safety.checkWeb("bilibili", "周杰倫", request: "喺B站搵周杰倫") == .allow)
    #expect(Safety.checkWeb("bilibili", "jazz", request: "search for jazz on billy billy") == .allow)
    #expect(Safety.checkWeb("bilibili", "jazz", request: "play jazz") != .allow)
}

/// SenseVoice writes Cantonese with Simplified characters and a full stop.
@Test func simplifiedCantoneseIsUnderstood() {
    #expect(Han.traditional("打开备忘录") == "打開備忘錄" && Han.traditional("open Notes") == "open Notes")
    for (s, order) in [("打开备忘录。", "open Notes"), ("帮我开Safari。", "open Safari"), ("碌落去。", "scroll down"), ("上YouTube揾周杰伦。", "search youtube for 周傑倫"), ("将音量调到三十。", "set volume to 30")] {
        #expect(Han.order(Han.traditional(s)) == order, "\(Han.traditional(s)): \(Han.order(Han.traditional(s)) ?? "nil")")
    }
}

@Test func smallSlipsOfTheChineseModelAreMended() {
    #expect(Han.mend("穩下聽日香港嘅天氣。") == "搵下聽日香港嘅天氣。" && Han.mend("幫我穩下機票") == "幫我搵下機票" && Han.mend("企穩下先") == "企穩下先")
    #expect(Han.order(Han.mend("閂咗，呢個視窗。")) == Han.order("閂咗呢個視窗"))
    #expect(Han.mend("幫我打開 sa three ，然後搜尋香港天氣。").contains("打開 Safari") && Han.mend("sa three") == "sa three")
    #expect(Han.order("把聲音調小一點。") == "volume down" && Han.order("小一點") == nil)
}
