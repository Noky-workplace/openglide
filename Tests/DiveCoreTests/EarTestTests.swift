@testable import DiveCore
import Testing

@Suite struct EarTestTests {
    @Test func countsWrongWords() {
        func wrong(_ say: String, _ heard: String) -> Int { EarTest.wrong(EarTest.Order("en", say), heard: heard).wrong }
        #expect(wrong("Set the volume to thirty percent", "Set the volume to 30%.") == 0)
        #expect(wrong("Open Safari and search for flights to Tokyo", "open safari, and search for flights to Kyoto") == 1)
        #expect(wrong("將音量調到三十", "將音量調到30。") == 0)
        #expect(wrong("打開計算機", "打開計算") == 1)
        #expect(wrong("幫我打開 Safari，然後搜尋香港天氣", "幫我打開Safari然後搜尋香港天氣") == 0)
        #expect(wrong("Stop", "") == 1)
        #expect(EarTest.wrong(EarTest.orders[0], heard: "").of == 8)
    }
    @Test func picksAVoice() {
        let list = "Albert              en_US    # Hello! My name is Albert.\nSamantha            en_US    # Hello!\nSinji               zh_HK    # 你好！我叫善怡。\nEddy (Chinese (China mainland)) zh_CN    # 你好！\nTingting            zh_CN    # 你好！"
        #expect(EarTest.voice("en", in: list) == "Samantha")
        #expect(EarTest.voice("zh_HK", in: list) == "Sinji")
        #expect(EarTest.voice("zh_CN", in: list) == "Tingting")
        #expect(EarTest.voice("zh_CN", in: "Albert en_US # Hi") == nil)
        #expect(EarTest.voice("en", in: "Albert en_US # Hi") == nil)
    }
    @Test func findsTheEndOfTheVoice() {
        #expect(EarTest.spoken([0, 0.2, -0.3, 0.001, 0]) == 3)
        #expect(EarTest.spoken([0, 0]) == 0)
    }
}
