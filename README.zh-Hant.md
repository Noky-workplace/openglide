# OpenGlide
**對着 Mac 說話，AI 幫你點擊、打字和捲動。** OpenGlide 是免費、開源的 OpenAI Skydive 替代品，可以配合免費 AI、你現有的 Claude 或 ChatGPT 計劃，或者你自己的 API key 使用。

[English（完整說明）](README.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/home-dark.png">
  <img src="docs/images/home-light.png" width="600" alt="OpenGlide 主視窗">
</picture>

按住**右邊的 Option 鍵**，說出你想做的事，然後放手。

「打開備忘錄」「喺YouTube搵周杰倫」「碌落啲」「幫我open Safari」

## 特點
- **自選 AI：** Claude 或 ChatGPT 計劃、免費的 Google Gemini key、在自己 Mac 上運行的模型、OpenRouter、DeepSeek、通義千問（Qwen）等等。DeepSeek 和 Qwen 暫時未用真正的 key 測試過。
- **廣東話和普通話指令（測試版）：** 簡單指令不需要經過 AI 規劃，中英夾雜也可以。Apple 晶片的 Mac 可以自己聽中文，不用任何 key：在 Listening > Language 選擇廣東話或普通話，再按「Set Up」下載 SenseVoice（約 160 MB，另加所需套件）。暫時只用電腦合成語音測試過，未用真人聲音測試。
- **用手機遙控（測試版）：** 傳訊息給你自己的 Telegram bot，Mac 就會執行。Mac 必須開着並已解鎖。
- **沒有追蹤：** OpenGlide 不收集使用數據，也沒有自己的伺服器。
- **開源：** MIT 授權。

介面暫時只有英文。

## 安裝
需要 macOS 14 或以上，Apple 晶片或 Intel 都可以。Windows 10（2004 或以上）和 Windows 11 有[測試版](windows/README.md)，功能較少，不用 Google 金鑰也可以聽廣東話和普通話。

1. 在 [Releases 頁面](https://github.com/Noky-workplace/openglide/releases) 下載 `OpenGlide.dmg`，打開後把 OpenGlide 拖到「應用程式」。
2. 打開一次。macOS 會說無法檢查這個 App，因為它沒有使用付費的 Apple 開發者憑證簽署。
3. 前往「系統設定」>「私隱與保安」，向下捲動，按「強制打開」。
4. 跟着 OpenGlide 視窗內的「Finish setup」完成設定，並允許「輔助使用」和「麥克風」。

每次更新後，macOS 可能要求你重新開啟「輔助使用」權限。

## 使用前請留意
- 這是早期版本，AI 會出錯。請保持「Ask before risky steps」開啟，傳送、刪除和付款前它會先問你。
- 使用雲端 AI 時，你的指令，以及畫面上按鈕和文字的內容，會傳給你選擇的 AI 公司。使用 Gemini 免費計劃時，Google 可能會用這些內容改善產品，亦可能有人閱讀。詳情見[英文說明](README.md#what-leaves-your-mac)。

## 鳴謝
OpenGlide 建基於 Shrey Vaughn 的 [OsmoDive](https://github.com/shreyvaughn/osmodive)（MIT），大部分程式碼來自該項目。其他來源見 [NOTICES.md](NOTICES.md)。

歡迎用中文[回報問題](https://github.com/Noky-workplace/openglide/issues)，特別是聽錯的廣東話指令。
