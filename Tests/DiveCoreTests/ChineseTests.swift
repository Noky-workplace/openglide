import Foundation
import Testing
@testable import DiveCore

private func hant(_ s: String) -> String { Chinese.shared.text(s, .traditional) }
private func hans(_ s: String) -> String { Chinese.shared.text(s, .simplified) }

@Test func everyTextHasBothScripts() {
    let blocks = ChineseTexts.all.components(separatedBy: "\n\n")
    #expect(blocks.count > 800)
    var seen = Set<String>()
    func gaps(_ s: String) -> Int { s.components(separatedBy: "{").count - 1 }
    for b in blocks {
        let l = b.components(separatedBy: "\n")
        #expect(l.count == 3 && l.allSatisfy { !$0.isEmpty }, "\(b)")
        #expect(seen.insert(l[0]).inserted, "twice: \(l[0])")
        guard l.count == 3 else { continue }
        for t in l[1...] where !t.contains("{1}") && !t.contains("{2}") { #expect(gaps(t) == gaps(l[0]), "\(t)") }
        // A Traditional text with a character that only Simplified has, or the other way round.
        #expect(!l[1].contains { "们这个说时为发录实动过关开连设认识听语话".contains($0) }, "\(l[1])")
        if l[0] != "繁體中文" { #expect(!l[2].contains { "們這個說時為發錄實動過關開連設認識聽語話".contains($0) }, "\(l[2])") }
    }
}

@Test func textsWithNamesAndNumbersAreTranslated() {
    #expect(hant("Hold right Option and speak") == "按住 右 Option 說話" && hans("Hold right Option and speak") == "按住 右 Option 说话")
    #expect(hant("2 setup steps left") == "還有 2 個設定步驟" && hant("1 setup step left") == "還有 1 個設定步驟")
    #expect(hans("The AI server does not have the model glm-9.") == "AI 服务器没有模型 glm-9。")
    #expect(hant("Claude plan: 91% of its 5-hour limit is used. It resets at 01:40.") == "Claude 方案：5 小時用量已用 91%。01:40 重新計算。")
    #expect(hant("First step after 0.6 s, whole plan after 0.8 s, 3 of 4 right") == "0.6 秒後開始第一步，0.8 秒後完成整個計劃，4 個中有 3 個正確")
    #expect(hans("started after 1.2 s, hearing the end 0.4 s, AI 0.8 s") == "1.2 秒后开始，听完最后的话 0.4 秒，AI 0.8 秒")
    // A name in quotes stays as it is on the screen.
    #expect(hant("Click “Search”?") == "要按「Search」嗎？" && hant("clicked button \"Save\"") == "按了「Save」")
    #expect(Chinese.shared.text("Allow Speech Recognition in Privacy & Security to use voice.", .traditional, hongKong: true).contains("私隱與保安"))
    #expect(hant("Search") == "搜尋" && Chinese.shared.text("Search", .english) == "Search")
}

@Test func wordsOfTheAIAndTheOwnerStay() {
    for s in ["Your next meeting is at 3 PM. It runs for one hour.", "打開備忘錄", "Opened Notes and wrote the list, then sent it.", ""] { #expect(hant(s) == s) }
    Chinese.shared.keep("The shop is closed.")
    #expect(hant("The shop is closed.") == "The shop is closed." && hant("Safari is closed.") == "Safari 已關閉。")
}

@Test func theWindowFollowsTheLanguageOfTheMac() {
    #expect(Interface.of(["zh-Hant-HK", "en"]) == .traditional && Interface.of(["zh-HK"]) == .traditional && Interface.of(["yue-Hant-HK"]) == .traditional && Interface.of(["zh-TW"]) == .traditional)
    #expect(Interface.of(["zh-Hans-CN"]) == .simplified && Interface.of(["zh-Hans-HK"]) == .simplified && Interface.of(["zh_CN"]) == .simplified)
    #expect(Interface.of(["en-HK", "zh-Hant-HK"]) == .english && Interface.of([]) == .english && Interface.of(["cs-CZ"]) == .english)
    #expect(SetupPrompt.text(in: .english) == SetupPrompt.text && SetupPrompt.text(in: .simplified).contains("\"AI Model\" is \"AI 模型\""))
}
