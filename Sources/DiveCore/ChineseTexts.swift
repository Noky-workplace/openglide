/// OpenGlide's own texts: English, then Traditional and Simplified Chinese, with an empty line between them.
/// `{}` holds any words and `{#}` only a number. `{1}` and `{2}` in a translation put them in another order.
/// Settings of macOS have Apple's own Chinese names. The tests check that no line is missing.
enum ChineseTexts {
    static let all = #"""
    Home
    主頁
    主页

    Listening
    聆聽
    聆听

    Phone
    手機
    手机

    AI Model
    AI 模型
    AI 模型

    Actions & Safety
    操作與安全
    操作与安全

    General
    一般
    通用

    Voice control for your Mac
    用聲音控制你的 Mac
    用声音控制你的 Mac

    {#} setup {} left
    還有 {1} 個設定步驟
    还有 {1} 个设置步骤

    Ready
    就緒
    就绪

    Setup needed
    需要設定
    需要设置

    Open
    打開
    打开

    “open Notes”
    「打開備忘錄」
    “打开备忘录”

    Search
    搜尋
    搜索

    “search Wikipedia for Saturn”
    「在維基百科搜尋土星」
    “在维基百科搜索土星”

    Click
    按一下
    点击

    “click Save”
    「按一下儲存」
    “点击保存”

    Move
    移動
    移动

    “scroll down”, “next tab”
    「向下捲動」、「下一個分頁」
    “向下滚动”、“下一个标签页”

    Claude plan
    Claude 方案
    Claude 订阅

    ChatGPT plan
    ChatGPT 方案
    ChatGPT 订阅

    Local model
    本機模型
    本地模型

    API key
    API 金鑰
    API 密钥

    Claude plan, {}
    Claude 方案，{}
    Claude 订阅，{}

    ChatGPT plan, {}
    ChatGPT 方案，{}
    ChatGPT 订阅，{}

    Local model, {}
    本機模型，{}
    本地模型，{}

    API key, {}
    API 金鑰，{}
    API 密钥，{}

    AI listening, by Google Gemini
    AI 聆聽，由 Google Gemini 提供
    AI 聆听，由 Google Gemini 提供

    {}, on this Mac
    {}，在這部 Mac 上運作
    {}，在这台 Mac 上运行

    Apple speech, the weakest one
    Apple 語音辨識，準確度最低
    Apple 语音识别，准确度最低

    AI listening is off.
    AI 聆聽已關閉。
    AI 聆听已关闭。

    Hold
    按住
    按住

    and speak
    說話
    说话

    Hold {} and speak
    按住 {} 說話
    按住 {} 说话

    Let go to send. Click anything or press a key to stop.
    放開即送出。點一下任何地方或按任何鍵便會停止。
    松开即发送。点击任意位置或按任意键即可停止。

    Stop Listening
    停止聆聽
    停止聆听

    Start Listening
    開始聆聽
    开始聆听

    Click once and just talk. It keeps listening until you stop it. The menu bar icon does the same.
    按一次便可以直接說話，它會一直聆聽，直到你停止。選單列圖像也有同樣作用。
    点一次就可以直接说话，它会一直聆听，直到你停止。菜单栏图标也有同样作用。

    Set up AI listening or speech on this Mac below to use this.
    請先在下方設定 AI 聆聽或這部 Mac 的語音模型。
    请先在下方设置 AI 聆听或这台 Mac 上的语音模型。

    OpenGlide is running from the disk image. Quit it, drag it into Applications, and open it from there. Then switch on its permissions.
    OpenGlide 正從磁碟映像檔執行。請結束它，把它拖到「應用程式」，再從那裡打開，然後開啟它的權限。
    OpenGlide 正在从磁盘映像运行。请退出它，把它拖到“应用程序”，再从那里打开，然后开启它的权限。

    Open Applications
    打開「應用程式」
    打开“应用程序”

    Finish setup
    完成設定
    完成设置

    OpenGlide can't see your screen
    OpenGlide 看不到你的螢幕
    OpenGlide 看不到你的屏幕

    Screen Recording is off, so your AI works without pictures and makes more mistakes. Press Turn On, switch on OpenGlide in the list, then press Reopen.
    螢幕錄製已關閉，所以 AI 沒有畫面可看，較容易出錯。請按「開啟」，在列表中開啟 OpenGlide，然後按「重新打開」。
    屏幕录制已关闭，所以 AI 没有画面可看，更容易出错。请点“开启”，在列表中打开 OpenGlide 的开关，然后点“重新打开”。

    Turn On
    開啟
    开启

    Reopen
    重新打開
    重新打开

    Pick an AI
    選擇 AI
    选择 AI

    Google Gemini and local models are free. Claude and ChatGPT plans work too.
    Google Gemini 和本機模型免費。也可以使用 Claude 和 ChatGPT 方案。
    Google Gemini 和本地模型免费。也可以使用 Claude 和 ChatGPT 订阅。

    Set Up Free AI
    設定免費 AI
    设置免费 AI

    Accessibility
    輔助使用
    辅助功能

    On
    已開啟
    已开启

    Lets OpenGlide click, type and scroll for you. Press Turn On, then switch on OpenGlide in the list.
    讓 OpenGlide 替你點按、輸入和捲動。請按「開啟」，然後在列表中開啟 OpenGlide。
    让 OpenGlide 替你点击、输入和滚动。请点“开启”，然后在列表中打开 OpenGlide 的开关。

    Microphone
    麥克風
    麦克风

    Open Settings
    打開設定
    打开设置

    Your plan is nearly used up
    你的方案用量快用完
    你的订阅用量快用完了

    What it heard
    它聽到的內容
    它听到的内容

    Wrong words here mean that it misheard you: add the difficult ones under Listening. This list is gone when you quit OpenGlide, unless you record it.
    如果這裡的字詞有錯，代表它聽錯了：請在「聆聽」加入難認的字詞。結束 OpenGlide 後，這個列表會消失，除非你開啟記錄。
    如果这里的字词有错，说明它听错了：请在“聆听”中添加难认的字词。退出 OpenGlide 后，这个列表会消失，除非你开启记录。

    Report
    報告
    报告

    Your last {#} orders: your words, each step and how long it took. Names from your screen can be in it, so read it before you share it.
    你最近的 {} 個指令：你說的話、每個步驟和所需時間。內容可能包含螢幕上的名稱，分享前請先看一遍。
    你最近的 {} 个指令：你说的话、每个步骤和所用时间。内容可能包含屏幕上的名称，分享前请先看一遍。

    Copied
    已拷貝
    已拷贝

    Copy
    拷貝
    拷贝

    Record my orders
    記錄我的指令
    记录我的指令

    Writes the same to a file on this Mac, also after you quit. No sound is kept. Switching it off deletes the file.
    把同樣的內容寫進這部 Mac 上的檔案，結束後仍會保留。不會保存聲音。關閉後會刪除檔案。
    把同样的内容写入这台 Mac 上的文件，退出后仍会保留。不会保存声音。关闭后会删除文件。

    Try saying
    試試說
    试着说

    Talk at any time: it stops what it is doing and follows you.
    隨時都可以說話：它會停下手上的工作，照你的話做。
    随时都可以说话：它会停下手头的工作，照你的话做。

    Keep talking: up to three requests run at once.
    可以繼續說：最多三個指令同時進行。
    可以继续说：最多三个指令同时进行。

    Status
    狀態
    状态

    AI model
    AI 模型
    AI 模型

    Not set up yet
    尚未設定
    尚未设置

    Change
    更改
    更改

    Voice recognition
    語音辨識
    语音识别

    Turn On AI
    開啟 AI
    开启 AI

    Keep listening
    持續聆聽
    持续聆听

    Needs AI listening or speech on this Mac first.
    需要先設定 AI 聆聽或這部 Mac 的語音模型。
    需要先设置 AI 聆听或这台 Mac 上的语音模型。

    Risky steps
    有風險的步驟
    有风险的步骤

    Asks you first
    先問你
    先问你

    Never asks
    從不詢問
    从不询问

    Do It
    執行
    执行

    Try Again
    再試一次
    再试一次

    Type an order
    輸入指令
    输入指令

    Or type an order, such as: open Calendar and go to next month
    也可以輸入指令，例如：打開日曆，跳到下個月
    也可以输入指令，例如：打开日历，跳到下个月

    Done
    完成
    完成

    Understands Cantonese, Mandarin and English, also mixed, and runs on this Mac.
    聽得懂廣東話、普通話和英文，夾雜著說也可以，在這部 Mac 上運作。
    听得懂粤语、普通话和英语，混着说也可以，在这台 Mac 上运行。

    Understands Cantonese, Mandarin and English, also mixed, and stays on this Mac.
    聽得懂廣東話、普通話和英文，夾雜著說也可以，聲音只留在這部 Mac。
    听得懂粤语、普通话和英语，混着说也可以，声音只留在这台 Mac 上。

    Understands you far better than Apple speech, and runs on this Mac.
    比 Apple 語音辨識準確得多，在這部 Mac 上運作。
    比 Apple 语音识别准确得多，在这台 Mac 上运行。

    Understands you far better than Apple speech, and stays on this Mac.
    比 Apple 語音辨識準確得多，聲音只留在這部 Mac。
    比 Apple 语音识别准确得多，声音只留在这台 Mac 上。

    About {} GB
    約 {} GB
    约 {} GB

    Apple speech
    Apple 語音辨識
    Apple 语音识别

    Installing {} speech
    正在安裝 {} 語音模型
    正在安装 {} 语音模型

    Keep OpenGlide open; holding {} still works meanwhile.
    請保持 OpenGlide 開啟；期間仍可按住 {} 說話。
    请保持 OpenGlide 打开；期间仍可按住 {} 说话。

    Speech setup failed
    語音模型設定失敗
    语音模型设置失败

    {} speech
    {} 語音模型
    {} 语音模型

    Set Up
    設定
    设置

    Installed. If it does not start, reopen OpenGlide.
    已安裝。如果沒有啟動，請重新打開 OpenGlide。
    已安装。如果没有启动，请重新打开 OpenGlide。

    Names to know
    要認得的名稱
    要认识的名称

    With commas between them.
    用逗號分隔。
    用逗号分隔。

    Chappell Roan, Sham Shui Po
    陳奕迅、深水埗
    周杰伦、三里屯

    How OpenGlide hears you.
    OpenGlide 如何聽你說話。
    OpenGlide 如何听你说话。

    Language
    語言
    语言

    Speech
    語音
    语音

    With AI listening, the sound goes to Google while you talk. On Google's free plan, Google may use it to improve its products, and people may hear it. {} keeps the sound on this Mac.
    使用 AI 聆聽時，你說話的聲音會傳送給 Google。使用 Google 免費方案時，Google 可能會用來改進產品，也可能有人聽到。{} 則會把聲音留在這部 Mac。
    使用 AI 聆听时，你说话的声音会发送给 Google。使用 Google 免费方案时，Google 可能会用来改进产品，也可能有人听到。{} 则会把声音留在这台 Mac 上。

    Difficult words
    難認的字詞
    难认的字词

    Add names it gets wrong: people, chats, songs, places. With AI listening they go to Google, and the AI you chose gets them with each request.
    加入它常聽錯的名稱：人名、對話、歌曲、地方。使用 AI 聆聽時會傳送給 Google，而你選擇的 AI 每次收到指令時也會收到。
    添加它常听错的名称：人名、聊天、歌曲、地点。使用 AI 聆听时会发送给 Google，你选择的 AI 每次收到指令时也会收到。

    I also speak
    我也會說
    我也会说

    For words of a second language in between.
    用於夾雜第二種語言的情況。
    用于夹杂第二种语言的情况。

    Needs AI listening.
    需要 AI 聆聽。
    需要 AI 聆听。

    Nothing else
    沒有其他
    没有其他

    Just talk, no key to hold. Say “stop listening” to end.
    直接說話，不用按鍵。說「停止聆聽」便會結束。
    直接说话，不用按键。说“停止聆听”就会结束。

    Only listen after “OpenGlide”
    說「OpenGlide」後才聆聽
    说“OpenGlide”后才聆听

    Ignores talk that does not start with its name. “Stop” always works.
    不理會沒有先叫它名字的話。「停」則永遠有效。
    忽略没有先叫它名字的话。“停”始终有效。

    Ignore music and videos
    忽略音樂和影片
    忽略音乐和视频

    Filters out what this Mac plays. It can make your voice less clear, so turn it on only when you need it.
    過濾這部 Mac 播放的聲音。你的聲音可能會變得沒那麼清楚，有需要時才開啟。
    过滤这台 Mac 播放的声音。你的声音可能会变得不太清楚，需要时再开启。

    While you talk
    你說話時
    你说话时

    Works when you hold right ⌥ and in hands-free.
    按住右 ⌥ 說話和持續聆聽時都有效。
    按住右 ⌥ 说话和持续聆听时都有效。

    Talking takes over
    說話優先
    说话优先

    It stops what it is doing as soon as you talk. Off: up to three requests run at once.
    你一開口，它便會停下手上的工作。關閉後：最多三個指令同時進行。
    你一开口，它就会停下手头的工作。关闭后：最多三个指令同时进行。

    Instant mode
    即時模式
    即时模式

    It acts while you still talk. Sending, deleting and paying wait until you finish.
    你還在說話時它已開始行動。傳送、刪除和付款會等你說完。
    你还在说话时它就开始行动。发送、删除和付款会等你说完。

    Beta
    測試版
    测试版

    Quick first step
    快速第一步
    快速第一步

    While the main AI thinks, a small and quick one makes the first click: Haiku with a Claude plan, GPT-6 Luna with a ChatGPT plan. The main AI checks it.
    主要 AI 思考時，由較小、較快的 AI 先做第一步：Claude 方案用 Haiku，ChatGPT 方案用 GPT-6 Luna。主要 AI 會再檢查。
    主要 AI 思考时，由更小、更快的 AI 先做第一步：Claude 订阅用 Haiku，ChatGPT 订阅用 GPT-6 Luna。主要 AI 会再检查。

    Live screen
    即時畫面
    实时画面

    While you talk, your voice and pictures of your whole screen go to Google. On Google's free plan, Google may use them to improve its products, and people may see them. Turn it off for private work. Password apps are left out, and nothing is saved on this Mac.
    你說話時，你的聲音和整個螢幕的畫面會傳送給 Google。使用 Google 免費方案時，Google 可能會用來改進產品，也可能有人看到。處理私人事務時請關閉。密碼 App 不會包括在內，這部 Mac 也不會儲存任何內容。
    你说话时，你的声音和整个屏幕的画面会发送给 Google。使用 Google 免费方案时，Google 可能会用来改进产品，也可能有人看到。处理私人事务时请关闭。密码 App 不会包括在内，这台 Mac 上也不会保存任何内容。

    Gemini hears you and watches the screen, about one picture a second, and starts the first step. Your AI does the rest.
    Gemini 會聽你說話並看著螢幕（約每秒一張圖片），然後開始第一步。其餘由你的 AI 完成。
    Gemini 会听你说话并看着屏幕（约每秒一张图片），然后开始第一步。其余由你的 AI 完成。

    Needs AI listening, with your Gemini key.
    需要使用你的 Gemini 金鑰開啟 AI 聆聽。
    需要使用你的 Gemini 密钥开启 AI 聆听。

    Test
    測試
    测试

    Three spoken test orders on a drawn picture. Nothing of yours is in it.
    在一張繪製的圖片上測試三個語音指令，不包含你的任何內容。
    在一张绘制的图片上测试三个语音指令，不包含你的任何内容。

    Test Again
    再次測試
    再次测试

    Allow OpenGlide under Screen & System Audio Recording, then reopen it.
    請在「螢幕與系統錄音」允許 OpenGlide，然後重新打開它。
    请在“录屏与系统录音”中允许 OpenGlide，然后重新打开它。

    Bar on screen
    螢幕提示條
    屏幕提示条

    Only when I need it
    有需要時才顯示
    需要时才显示

    Shows answers, problems and questions, then goes away. Off: it also shows every step.
    顯示回答、問題和需要你決定的事，然後消失。關閉後：也會顯示每個步驟。
    显示回答、问题和需要你决定的事，然后消失。关闭后：也会显示每个步骤。

    Eye tracking
    眼球追蹤
    眼动追踪

    Say “open this” and look at it. Uses the camera while OpenGlide listens. Camera pictures stay on this Mac.
    看著目標說「打開這個」。OpenGlide 聆聽時會使用相機，相機畫面只留在這部 Mac。
    看着目标说“打开这个”。OpenGlide 聆听时会使用摄像头，画面只留在这台 Mac 上。

    Experimental
    實驗性
    实验性

    Show where I look
    顯示我的視線位置
    显示我的视线位置

    A soft ring follows your eyes.
    柔和的圓環會跟著你的視線。
    柔和的圆环会跟随你的视线。

    Calibration
    校準
    校准

    About 40 seconds of dots. Escape ends it.
    看著圓點約 40 秒。按 Esc 可結束。
    看着圆点约 40 秒。按 Esc 可结束。

    Set Up Again
    重新設定
    重新设置

    The AI that plans what to click and type. Names and text on screen go to it.
    負責決定點按和輸入什麼的 AI。螢幕上的名稱和文字會傳送給它。
    负责决定点击和输入什么的 AI。屏幕上的名称和文字会发送给它。

    When Claude is used up
    Claude 用量用完時
    Claude 用量用完时

    Let GPT take over
    由 GPT 接手
    由 GPT 接手

    When your Claude plan has reached its limit, GPT-6 Luna plans the order with your ChatGPT plan, through the Codex app signed in on this Mac. OpenAI then gets the names and pictures of the window in front.
    Claude 方案達到上限時，由 GPT-6 Luna 使用你的 ChatGPT 方案處理指令，透過這部 Mac 上已登入的 Codex。OpenAI 會收到最前方視窗的名稱和圖片。
    Claude 订阅达到上限时，由 GPT-6 Luna 使用你的 ChatGPT 订阅处理指令，通过这台 Mac 上已登录的 Codex。OpenAI 会收到最前面窗口的名称和图片。

    Let Gemini take over
    由 Gemini 接手
    由 Gemini 接手

    When your Claude plan has reached its limit, Google Gemini plans the order with the key you saved for listening. It then gets the names and pictures of the window in front, and Google may use what free keys send.
    Claude 方案達到上限時，由 Google Gemini 使用你為聆聽儲存的金鑰處理指令。它會收到最前方視窗的名稱和圖片，而 Google 可能會使用免費金鑰傳送的內容。
    Claude 订阅达到上限时，由 Google Gemini 使用你为聆听保存的密钥处理指令。它会收到最前面窗口的名称和图片，Google 可能会使用免费密钥发送的内容。

    Save a free Gemini key under Listening first.
    請先在「聆聽」儲存免費的 Gemini 金鑰。
    请先在“聆听”中保存免费的 Gemini 密钥。

    What OpenGlide may do on its own.
    OpenGlide 可以自行做什麼。
    OpenGlide 可以自行做什么。

    Password fields and dangerous commands are refused either way.
    無論如何，它都會拒絕密碼欄位和危險指令。
    无论如何，它都会拒绝密码栏和危险命令。

    Before risky steps
    有風險的步驟之前
    有风险的步骤之前

    Asks before sending, deleting, paying and similar steps.
    傳送、刪除、付款等步驟之前先問你。
    发送、删除、付款等步骤之前先问你。

    Runs them without asking.
    直接執行，不會詢問。
    直接执行，不会询问。

    Ask first
    先問我
    先问我

    Never ask
    從不詢問
    从不询问

    Screen
    螢幕
    屏幕

    Look at pictures
    查看畫面
    查看画面

    With every request, your AI gets a picture of the window in front, with everything it shows. It is sent to the AI you chose, never saved, and not taken of password apps. A local AI gets none by itself.
    每次收到指令，AI 都會收到最前方視窗的圖片，包括當中顯示的一切。圖片只會傳送給你選擇的 AI，不會儲存，也不會拍攝密碼 App。本機 AI 不會自動收到圖片。
    每次收到指令，AI 都会收到最前面窗口的图片，包括其中显示的一切。图片只会发送给你选择的 AI，不会保存，也不会拍摄密码 App。本地 AI 不会自动收到图片。

    Needs macOS 14 or later.
    需要 macOS 14 或以上版本。
    需要 macOS 14 或更高版本。

    Requests
    指令
    指令

    Stop any time
    隨時停止
    随时停止

    Click anything or press any key. Escape also answers No.
    點一下任何地方或按任何鍵。Esc 也代表回答「不要」。
    点击任意位置或按任意键。Esc 也代表回答“不要”。

    Simultaneous tasks
    同時進行多項工作
    同时进行多项任务

    Tasks joined by “also”, “at the same time” or “meanwhile” run at once, up to three.
    用「also」、「at the same time」或「meanwhile」連接的工作會同時進行，最多三項。
    用“also”、“at the same time”或“meanwhile”连接的任务会同时进行，最多三项。

    Menu bar, updates, privacy and permissions.
    選單列、更新、私隱和權限。
    菜单栏、更新、隐私和权限。

    Menu bar
    選單列
    菜单栏

    Updates
    更新
    更新

    Privacy
    私隱
    隐私

    Permissions
    權限
    权限

    On. OpenGlide can click and type.
    已開啟。OpenGlide 可以點按和輸入。
    已开启。OpenGlide 可以点击和输入。

    Off. OpenGlide cannot click or type yet.
    已關閉。OpenGlide 還不能點按或輸入。
    已关闭。OpenGlide 还不能点击或输入。

    OpenGlide version {}
    OpenGlide {} 版
    OpenGlide {} 版

    OpenGlide development build
    OpenGlide 開發版本
    OpenGlide 开发版本

    Quit OpenGlide
    結束 OpenGlide
    退出 OpenGlide

    Interface language
    介面語言
    界面语言

    Same as this Mac
    與這部 Mac 相同
    与这台 Mac 相同

    The language of OpenGlide's own texts. The language you speak is under Listening.
    OpenGlide 介面文字的語言。你說話的語言在「聆聽」中設定。
    OpenGlide 界面文字的语言。你说话的语言在“聆听”中设置。

    Double-tap {} to start or stop listening from anywhere.
    在任何地方連按兩下 {}，便可開始或停止聆聽。
    在任何地方连按两下 {}，即可开始或停止聆听。

    Double-tap right ⌥, or click the menu bar icon, to start or stop listening from anywhere.
    在任何地方連按兩下右 ⌥，或按一下選單列圖像，便可開始或停止聆聽。
    在任何地方连按两下右 ⌥，或点击菜单栏图标，即可开始或停止聆听。

    Double-tap right ⌥ to start or end a conversation with {}. Hands-free here stays OpenGlide's own speech.
    連按兩下右 ⌥ 可開始或結束與 {} 的對話。這裡的持續聆聽仍使用 OpenGlide 自己的語音辨識。
    连按两下右 ⌥ 可开始或结束与 {} 的对话。这里的持续聆听仍使用 OpenGlide 自己的语音识别。

    The microphone is off for OpenGlide.
    OpenGlide 的麥克風權限已關閉。
    OpenGlide 的麦克风权限已关闭。

    Speech Recognition is off for OpenGlide.
    OpenGlide 的語音辨識權限已關閉。
    OpenGlide 的语音识别权限已关闭。

    No
    不要
    不要

    Escape also says no
    按 Esc 也代表不要
    按 Esc 也代表不要

    Yes
    好
    好

    Stop
    停止
    停止

    Press Escape, any key or click to stop
    按 Esc、任何鍵或點一下便會停止
    按 Esc、任意键或点击即可停止

    Talk shortcut
    說話鍵
    说话键

    If nothing happens when you press them, macOS or another app already uses those keys.
    如果按下後沒有反應，代表 macOS 或其他 App 已使用這些按鍵。
    如果按下后没有反应，说明 macOS 或其他 App 已使用这些按键。

    Press the keys you want
    按下你想用的按鍵
    按下你想用的按键

    A key with modifiers, such as Control+Space, an F-key, or one right modifier alone. Escape cancels.
    可用組合鍵（例如 Control+Space）、F 功能鍵，或單獨一個右側的輔助按鍵。按 Esc 取消。
    可用组合键（例如 Control+Space）、F 功能键，或单独一个右侧的修饰键。按 Esc 取消。

    Cancel
    取消
    取消

    Hold it and speak, let go to send. Tap it twice for hands-free.
    按住說話，放開即送出。連按兩下便會持續聆聽。
    按住说话，松开即发送。连按两下就会持续聆听。

    Record
    錄製
    录制

    Then press the keys you want
    然後按下你想用的按鍵
    然后按下你想用的按键

    Ready-made shortcuts
    現成的快速鍵
    现成的快捷键

    Reset
    重設
    重置

    Goes back to right Option
    改回右 Option
    改回右 Option

    Choose
    選擇
    选择

    Function keys
    功能鍵
    功能键

    {} OpenGlide uses {} for now.
    {} OpenGlide 暫時使用 {}。
    {} OpenGlide 暂时使用 {}。

    {} Your shortcut is still {}.
    {} 你的說話鍵仍是 {}。
    {} 你的说话键仍是 {}。

    Another app already uses {}.
    另一個 App 已使用 {}。
    另一个 App 已使用 {}。

    macOS did not accept {} (error {}).
    macOS 不接受 {}（錯誤 {}）。
    macOS 不接受 {}（错误 {}）。

    macOS uses {}. Turn that off in System Settings, Keyboard, Keyboard Shortcuts, or pick another.
    macOS 正在使用 {}。請在「系統設定」>「鍵盤」>「鍵盤快速鍵」關閉，或選擇其他按鍵。
    macOS 正在使用 {}。请在“系统设置”>“键盘”>“键盘快捷键”中关闭，或选择其他按键。

    right Option
    右 Option
    右 Option

    right Command
    右 Command
    右 Command

    right Control
    右 Control
    右 Control

    the Globe key
    地球鍵
    地球键

    right ⌥
    右 ⌥
    右 ⌥

    right ⌘
    右 ⌘
    右 ⌘

    right ⌃
    右 ⌃
    右 ⌃

    macOS may also open emoji or change the keyboard language for this key. To stop that, set “Press 🌐 key to” to “Do Nothing” in Keyboard settings.
    按這個鍵時，macOS 也可能會打開表情符號或切換鍵盤語言。如要避免，請在「鍵盤」設定中把按下 🌐 鍵的動作設為不執行任何動作。
    按这个键时，macOS 也可能会打开表情符号或切换键盘语言。如要避免，请在“键盘”设置中把按下 🌐 键的动作设为不执行任何操作。

    On a Mac laptop, hold fn with it, unless the F-keys are set to work as standard function keys.
    在 MacBook 上，請同時按住 fn，除非已把 F 鍵設為標準功能鍵。
    在 MacBook 上，请同时按住 fn，除非已把 F 键设为标准功能键。

    Escape stops OpenGlide and answers No, so it cannot be the talk shortcut.
    Esc 用來停止 OpenGlide 和回答「不要」，所以不能用作說話鍵。
    Esc 用来停止 OpenGlide 和回答“不要”，所以不能用作说话键。

    {} alone is for typing and moving around. Add Control, Option or Command.
    單獨的 {} 用於輸入和移動。請加上 Control、Option 或 Command。
    单独的 {} 用于输入和移动。请加上 Control、Option 或 Command。

    Shift+{} is for typing. Add Control or Option.
    Shift+{} 用於輸入。請加上 Control 或 Option。
    Shift+{} 用于输入。请加上 Control 或 Option。

    Shift+Tab moves to the field before. Add Control or Option.
    Shift+Tab 用於回到上一個欄位。請加上 Control 或 Option。
    Shift+Tab 用于回到上一个输入栏。请加上 Control 或 Option。

    Shift+Return starts a new line. Add Control or Option.
    Shift+Return 用於換行。請加上 Control 或 Option。
    Shift+Return 用于换行。请加上 Control 或 Option。

    {} {}. Add Control or Option.
    {1} 已有其他用途。請加上 Control 或 Option。
    {1} 已有其他用途。请加上 Control 或 Option。

    {} {}. Pick another one.
    {1} 已有其他用途。請選擇其他組合。
    {1} 已有其他用途。请选择其他组合。

    {} switches between spaces. Add Option.
    {} 用於切換桌面空間。請加上 Option。
    {} 用于切换桌面空间。请加上 Option。

    {} works in terminals and text fields. Add Option.
    {} 在終端機和文字欄位中有用途。請加上 Option。
    {} 在终端和文本栏中有用途。请加上 Option。

    {} moves the cursor or selects text. Add Control.
    {} 用於移動游標或選取文字。請加上 Control。
    {} 用于移动光标或选择文本。请加上 Control。

    {} deletes. Pick another key.
    {} 用於刪除。請選擇其他按鍵。
    {} 用于删除。请选择其他按键。

    Caps Lock does not tell apps when you let go. Pick another key.
    放開 Caps Lock 時，App 不會收到通知。請選擇其他按鍵。
    松开 Caps Lock 时，App 收不到通知。请选择其他按键。

    Hold the modifiers and press one more key, such as Control+Option+Space.
    按住輔助按鍵，再按一個鍵，例如 Control+Option+Space。
    按住修饰键，再按一个键，例如 Control+Option+Space。

    Shift alone is for capital letters. Add another key.
    單獨的 Shift 用於大寫字母。請加上其他按鍵。
    单独的 Shift 用于大写字母。请加上其他按键。

    The left modifiers are part of too many shortcuts. Use the one on the right, or add a key.
    左側的輔助按鍵用於太多快速鍵。請用右側的，或加上其他按鍵。
    左侧的修饰键用于太多快捷键。请用右侧的，或加上其他按键。

    The key could not be saved in the keychain.
    金鑰無法儲存到鑰匙圈。
    密钥无法保存到钥匙串。

    Free key from Google, no card needed. Daily limits.
    Google 提供的免費金鑰，不需要信用卡。每日有用量上限。
    Google 提供的免费密钥，不需要信用卡。每日有用量上限。

    Free
    免費
    免费

    Uses your Claude Code login
    使用你的 Claude Code 登入
    使用你的 Claude Code 登录

    Claude API key (fast)
    Claude API 金鑰（快速）
    Claude API 密钥（快速）

    Anthropic directly, billed per token
    直接使用 Anthropic，按 token 收費
    直接使用 Anthropic，按 token 收费

    Uses your Codex login
    使用你的 Codex 登入
    使用你的 Codex 登录

    Private: Ollama or LM Studio on this Mac. Less exact.
    私密：使用這部 Mac 上的 Ollama 或 LM Studio。準確度較低。
    私密：使用这台 Mac 上的 Ollama 或 LM Studio。准确度较低。

    DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax, OpenAI, OpenRouter or another server
    DeepSeek、通義千問、Kimi、智譜 GLM、豆包、MiniMax、OpenAI、OpenRouter 或其他伺服器
    DeepSeek、通义千问、Kimi、智谱 GLM、豆包、MiniMax、OpenAI、OpenRouter 或其他服务器

    Provider
    AI 來源
    AI 来源

    Set up another AI
    設定其他 AI
    设置其他 AI

    Copy a prompt for Claude Code, Codex or any AI. It walks you through.
    拷貝一段提示給 Claude Code、Codex 或任何 AI，它會一步步教你。
    拷贝一段提示给 Claude Code、Codex 或任何 AI，它会一步步教你。

    Copy Setup Prompt
    拷貝設定提示
    拷贝设置提示

    Copies a setup prompt to paste into your own AI
    拷貝設定提示，貼到你自己的 AI
    拷贝设置提示，粘贴到你自己的 AI

    Model
    模型
    模型

    Codex default
    Codex 預設
    Codex 默认

    Recommended
    推薦
    推荐

    Other models
    其他模型
    其他模型

    They work, but may be slower.
    可以使用，但可能較慢。
    可以使用，但可能较慢。

    Hard requests
    困難指令
    困难指令

    Stronger model
    較強的模型
    更强的模型

    Optional stronger model
    可選，較強的模型
    可选，更强的模型

    Sonnet starts at once. For complicated orders Opus thinks about the whole order at the same time and guides the rest. Opus for every step understands the most. It thinks shortly before each step and uses your plan faster.
    Sonnet 會立即開始。遇到複雜指令時，Opus 會同時思考整個指令，並指引餘下步驟。每一步都用 Opus 理解力最強，但每步之前會稍作思考，方案用量也消耗得較快。
    Sonnet 会立即开始。遇到复杂指令时，Opus 会同时思考整个指令，并指引剩余步骤。每一步都用 Opus 理解力最强，但每步之前会稍作思考，订阅用量也消耗得更快。

    Sonnet acts, Opus plans (quickest)
    Sonnet 執行，Opus 規劃（最快）
    Sonnet 执行，Opus 规划（最快）

    Opus 5.6 for every step (smartest)
    每一步都用 Opus 5.6（最聰明）
    每一步都用 Opus 5.6（最聪明）

    Opus 5.5 for every step (slower)
    每一步都用 Opus 5.5（較慢）
    每一步都用 Opus 5.5（较慢）

    Haiku 5.5 (less exact)
    Haiku 5.5（準確度較低）
    Haiku 5.5（准确度较低）

    Talks to Anthropic directly and is billed per token to your Anthropic account, not your Claude plan. Keeps a cache warm: one small cache write when OpenGlide starts or you switch to it. After that only your requests cost. The key is kept in your login keychain.
    直接連接 Anthropic，按 token 向你的 Anthropic 帳戶收費，不計入 Claude 方案。OpenGlide 啟動或切換到它時會寫入一次小型快取，之後只有你的指令才收費。金鑰保存在你的登入鑰匙圈。
    直接连接 Anthropic，按 token 向你的 Anthropic 账户收费，不计入 Claude 订阅。OpenGlide 启动或切换到它时会写入一次小型缓存，之后只有你的指令才收费。密钥保存在你的登录钥匙串中。

    Opus 5.5 (smartest, slower)
    Opus 5.5（最聰明，較慢）
    Opus 5.5（最聪明，较慢）

    Anthropic API key
    Anthropic API 金鑰
    Anthropic API 密钥

    Empty keeps the saved key
    留空即沿用已儲存的金鑰
    留空即沿用已保存的密钥

    Paste
    貼上
    粘贴

    Fills the key from the clipboard
    從剪貼簿填入金鑰
    从剪贴板填入密钥

    Checks the key with a free call
    以免費請求檢查金鑰
    用免费请求检查密钥

    Free key
    免費金鑰
    免费密钥

    The key is kept in your login keychain. On Google's free plan, Google may use what OpenGlide sends to improve its products, and people may read it. That includes your voice, your request, and the names and text it reads on screen. You can turn off AI listening under Listening. For private work, pick a local model.
    金鑰保存在你的登入鑰匙圈。使用 Google 免費方案時，Google 可能會用 OpenGlide 傳送的內容改進產品，也可能有人閱讀，包括你的聲音、指令，以及螢幕上的名稱和文字。你可以在「聆聽」關閉 AI 聆聽。處理私人事務時，請選擇本機模型。
    密钥保存在你的登录钥匙串中。使用 Google 免费方案时，Google 可能会用 OpenGlide 发送的内容改进产品，也可能有人阅读，包括你的声音、指令，以及屏幕上的名称和文字。你可以在“聆听”中关闭 AI 聆听。处理私人事务时，请选择本地模型。

    Gemini API key
    Gemini API 金鑰
    Gemini API 密钥

    Server
    伺服器
    服务器

    The key is kept in your login keychain, saved for this server only.
    金鑰保存在你的登入鑰匙圈，只用於這個伺服器。
    密钥保存在你的登录钥匙串中，只用于这个服务器。

    Address
    位址
    地址

    Server address
    伺服器位址
    服务器地址

    Presets
    預設選項
    预设

    Server presets
    伺服器預設選項
    服务器预设

    OpenRouter, free models
    OpenRouter，免費模型
    OpenRouter，免费模型

    Qwen, Singapore
    通義千問 Qwen，新加坡
    通义千问 Qwen，新加坡

    Qwen, Hong Kong
    通義千問 Qwen，香港
    通义千问 Qwen，香港

    Qwen, mainland China
    通義千問 Qwen，中國內地
    通义千问 Qwen，中国内地

    GLM
    智譜 GLM
    智谱 GLM

    Doubao
    豆包（火山方舟）
    豆包（火山方舟）

    Kimi
    Kimi（月之暗面）
    Kimi（月之暗面）

    Model name
    模型名稱
    模型名称

    Use This AI
    使用這個 AI
    使用这个 AI

    In use
    使用中
    使用中

    Speed
    速度
    速度

    Sends 5 short requests about a made-up screen. They count toward your plan or daily limit.
    傳送 5 個關於虛構畫面的簡短請求，會計入你的方案或每日用量。
    发送 5 个关于虚构画面的简短请求，会计入你的订阅或每日用量。

    Speed test
    速度測試
    速度测试

    How fast and how right the AI in use is, from this Mac.
    從這部 Mac 測試目前 AI 的速度和準確度。
    从这台 Mac 测试当前 AI 的速度和准确度。

    Testing
    測試中
    测试中

    Test Speed
    測試速度
    测试速度

    Claude API key
    Claude API 金鑰
    Claude API 密钥

    Claude API key, {}
    Claude API 金鑰，{}
    Claude API 密钥，{}

    Local
    本機
    本地

    Local, {}
    本機，{}
    本地，{}

    Not signed in
    未登入
    未登录

    None running
    沒有在執行
    没有在运行

    Not set up
    未設定
    未设置

    Claude Code is not on this Mac. Set up installs it and signs you in.
    這部 Mac 沒有 Claude Code。按「設定」會安裝並讓你登入。
    这台 Mac 上没有 Claude Code。点“设置”会安装并让你登录。

    Claude Code is not signed in. Set up signs you in.
    Claude Code 尚未登入。按「設定」即可登入。
    Claude Code 尚未登录。点“设置”即可登录。

    Codex is not on this Mac. Set up installs it and signs you in with ChatGPT.
    這部 Mac 沒有 Codex。按「設定」會安裝並讓你以 ChatGPT 登入。
    这台 Mac 上没有 Codex。点“设置”会安装并让你用 ChatGPT 登录。

    Codex is not signed in with ChatGPT. Set up signs you in.
    Codex 尚未以 ChatGPT 登入。按「設定」即可登入。
    Codex 尚未用 ChatGPT 登录。点“设置”即可登录。

    No local AI is running on this Mac. Set up installs Ollama and downloads {}, several GB. If you already have Ollama or LM Studio, just start it.
    這部 Mac 沒有正在執行的本機 AI。按「設定」會安裝 Ollama 並下載 {}，大小為數 GB。如果已有 Ollama 或 LM Studio，直接啟動即可。
    这台 Mac 上没有正在运行的本地 AI。点“设置”会安装 Ollama 并下载 {}，大小为数 GB。如果已有 Ollama 或 LM Studio，直接启动即可。

    Finish the steps in Terminal. OpenGlide switches over when it is ready.
    請在「終端機」完成步驟。準備好後，OpenGlide 會自動切換。
    请在“终端”中完成步骤。准备好后，OpenGlide 会自动切换。

    Setup could not start: {}
    無法開始設定：{}
    无法开始设置：{}

    Connected. OpenGlide now uses this AI.
    已連接。OpenGlide 現在使用這個 AI。
    已连接。OpenGlide 现在使用这个 AI。

    Load list
    載入列表
    载入列表

    Other models, may be slower
    其他模型，可能較慢
    其他模型，可能较慢

    Models
    模型列表
    模型列表

    Load or pick a model
    載入或選擇模型
    载入或选择模型

    Use for requests
    用於一般指令
    用于一般指令

    Use for hard requests
    用於困難指令
    用于困难指令

    Testing the key
    正在測試金鑰
    正在测试密钥

    Copy your key, then press Paste and Test.
    拷貝你的金鑰，然後按「貼上」和「測試」。
    拷贝你的密钥，然后点“粘贴”和“测试”。

    Get a Key
    取得金鑰
    获取密钥

    Opens the {} page where you make a key
    打開 {} 建立金鑰的網頁
    打开 {} 创建密钥的网页

    Key pasted. Press Test to check it.
    已貼上金鑰。按「測試」檢查。
    已粘贴密钥。点“测试”检查。

    The clipboard has no {} key. Copy it, then press Paste.
    剪貼簿沒有 {} 金鑰。請先拷貝，再按「貼上」。
    剪贴板中没有 {} 密钥。请先拷贝，再点“粘贴”。

    Fix the address first.
    請先修正位址。
    请先修正地址。

    Loading models
    正在載入模型
    正在载入模型

    No models found.
    找不到模型。
    未找到模型。

    {#} models on your ChatGPT plan.
    你的 ChatGPT 方案有 {} 個模型。
    你的 ChatGPT 订阅有 {} 个模型。

    {#} models. Open the menu again.
    共 {} 個模型。請再次打開選單。
    共 {} 个模型。请再次打开菜单。

    {} is not a recommended model. Requests may be slower.
    {} 不是推薦的模型，處理指令可能較慢。
    {} 不是推荐的模型，处理指令可能较慢。

    That server address is not valid.
    伺服器位址無效。
    服务器地址无效。

    A local model must run on this Mac, at localhost.
    本機模型必須在這部 Mac 的 localhost 上執行。
    本地模型必须在这台 Mac 的 localhost 上运行。

    The server address must start with https.
    伺服器位址必須以 https 開頭。
    服务器地址必须以 https 开头。

    Paste your Anthropic API key first.
    請先貼上 Anthropic API 金鑰。
    请先粘贴 Anthropic API 密钥。

    Paste your free Gemini key first.
    請先貼上免費的 Gemini 金鑰。
    请先粘贴免费的 Gemini 密钥。

    Choose a model first.
    請先選擇模型。
    请先选择模型。

    Type or paste a key first.
    請先輸入或貼上金鑰。
    请先输入或粘贴密钥。

    The key works.
    金鑰有效。
    密钥有效。

    The key works and the model is there.
    金鑰有效，模型可以使用。
    密钥有效，模型可以使用。

    The key works, but the model list did not load.
    金鑰有效，但無法載入模型列表。
    密钥有效，但无法载入模型列表。

    The key works, but this server has no model {}.
    金鑰有效，但這個伺服器沒有模型 {}。
    密钥有效，但这个服务器没有模型 {}。

    The key works, but Gemini has no model {}.
    金鑰有效，但 Gemini 沒有模型 {}。
    密钥有效，但 Gemini 没有模型 {}。

    The key works, but the account has no credit left.
    金鑰有效，但帳戶已沒有餘額。
    密钥有效，但账户已没有余额。

    The server did not accept this key.
    伺服器不接受這個金鑰。
    服务器不接受这个密钥。

    The account reached its limit. Wait a little and test again.
    帳戶已達用量上限。請稍後再測試。
    账户已达用量上限。请稍后再测试。

    The address is wrong. Check it ends in /v1 or the provider's path.
    位址不正確。請確認結尾是 /v1 或供應商指定的路徑。
    地址不正确。请确认结尾是 /v1 或服务商指定的路径。

    The server answered with error {#}.
    伺服器回應錯誤 {}。
    服务器返回错误 {}。

    The local model could not take this request. It may be too long for the model, or the model cannot chat.
    本機模型無法處理這個指令。可能內容太長，或這個模型不能對話。
    本地模型无法处理这个指令。可能内容太长，或这个模型不能对话。

    The AI server did not accept the key.
    AI 伺服器不接受這個金鑰。
    AI 服务器不接受这个密钥。

    The AI account has no credit left.
    AI 帳戶已沒有餘額。
    AI 账户已没有余额。

    The AI server does not have the model {}.
    AI 伺服器沒有模型 {}。
    AI 服务器没有模型 {}。

    The AI account reached its limit. Wait a little.
    AI 帳戶已達用量上限，請稍等。
    AI 账户已达用量上限，请稍等。

    The AI server answered with error {#}.
    AI 伺服器回應錯誤 {}。
    AI 服务器返回错误 {}。

    The AI model spent its whole answer thinking. Pick a model that can skip thinking.
    AI 模型把整個回答都用在思考上。請選擇可以關閉思考的模型。
    AI 模型把整个回答都用在了思考上。请选择可以关闭思考的模型。

    The AI server stopped with an error.
    AI 伺服器因錯誤而停止。
    AI 服务器因错误而停止。

    The AI model took too long, so I stopped. Try again.
    AI 模型太久沒有回應，所以我停止了。請再試一次。
    AI 模型太久没有响应，所以我停止了。请再试一次。

    The AI server is not running or cannot be reached.
    AI 伺服器沒有執行或無法連接。
    AI 服务器没有运行或无法连接。

    The connection to the AI server failed.
    與 AI 伺服器的連線失敗。
    与 AI 服务器的连接失败。

    The server did not list its models.
    伺服器沒有提供模型列表。
    服务器没有提供模型列表。

    The AI model's answer broke off.
    AI 模型的回答中斷了。
    AI 模型的回答中断了。

    The AI model's answer was cut off.
    AI 模型的回答被截斷了。
    AI 模型的回答被截断了。

    Anthropic did not take the request. Check the model name and the credit on your Anthropic account.
    Anthropic 沒有接受請求。請檢查模型名稱和 Anthropic 帳戶餘額。
    Anthropic 没有接受请求。请检查模型名称和 Anthropic 账户余额。

    Anthropic did not accept the API key.
    Anthropic 不接受這個 API 金鑰。
    Anthropic 不接受这个 API 密钥。

    Anthropic does not have the model {}.
    Anthropic 沒有模型 {}。
    Anthropic 没有模型 {}。

    Your Anthropic account reached its limit. Wait a little.
    你的 Anthropic 帳戶已達用量上限，請稍等。
    你的 Anthropic 账户已达用量上限，请稍等。

    Anthropic answered with error {#}.
    Anthropic 回應錯誤 {}。
    Anthropic 返回错误 {}。

    Anthropic is busy right now. Try again.
    Anthropic 目前繁忙，請再試一次。
    Anthropic 目前繁忙，请再试一次。

    Claude took too long, so I stopped. Try again.
    Claude 太久沒有回應，所以我停止了。請再試一次。
    Claude 太久没有响应，所以我停止了。请再试一次。

    Anthropic cannot be reached. Check the internet connection.
    無法連接 Anthropic。請檢查網絡連線。
    无法连接 Anthropic。请检查网络连接。

    The connection to Anthropic failed.
    與 Anthropic 的連線失敗。
    与 Anthropic 的连接失败。

    Claude declined this request.
    Claude 拒絕了這個指令。
    Claude 拒绝了这个指令。

    Anthropic stopped with an error. Try again.
    Anthropic 因錯誤而停止。請再試一次。
    Anthropic 因错误而停止。请再试一次。

    Your ChatGPT plan does not offer {}. Pick another one in AI Model.
    你的 ChatGPT 方案不提供 {}。請在「AI 模型」選擇其他模型。
    你的 ChatGPT 订阅不提供 {}。请在“AI 模型”中选择其他模型。

    Claude stopped. Try again.
    Claude 停止了。請再試一次。
    Claude 停止了。请再试一次。

    Claude Code is not installed. Install it and sign in, or choose another AI model in the OpenGlide window.
    尚未安裝 Claude Code。請安裝並登入，或在 OpenGlide 視窗選擇其他 AI 模型。
    尚未安装 Claude Code。请安装并登录，或在 OpenGlide 窗口中选择其他 AI 模型。

    Claude stopped. Open Claude Code and check you are signed in.
    Claude 停止了。請打開 Claude Code，確認你已登入。
    Claude 停止了。请打开 Claude Code，确认你已登录。

    Claude's reply broke off, so I stopped. Try again.
    Claude 的回答中斷了，所以我停止了。請再試一次。
    Claude 的回答中断了，所以我停止了。请再试一次。

    ChatGPT did not start.
    ChatGPT 沒有啟動。
    ChatGPT 没有启动。

    Codex did not accept the safe settings, so I stopped.
    Codex 不接受安全設定，所以我停止了。
    Codex 不接受安全设置，所以我停止了。

    ChatGPT took too long, so I stopped. Try again.
    ChatGPT 太久沒有回應，所以我停止了。請再試一次。
    ChatGPT 太久没有响应，所以我停止了。请再试一次。

    Codex is not installed. Install it and sign in with ChatGPT, or choose another AI model.
    尚未安裝 Codex。請安裝並以 ChatGPT 登入，或選擇其他 AI 模型。
    尚未安装 Codex。请安装并用 ChatGPT 登录，或选择其他 AI 模型。

    Codex is not installed. Install it and sign in with ChatGPT.
    尚未安裝 Codex。請安裝並以 ChatGPT 登入。
    尚未安装 Codex。请安装并用 ChatGPT 登录。

    This version of Codex is not supported. Update Codex and try again.
    不支援這個版本的 Codex。請更新 Codex 後再試。
    不支持这个版本的 Codex。请更新 Codex 后再试。

    I could not switch off the tools in {} ({}), so I did not start it. OpenGlide is checked with Codex 0.172, 0.179 and 0.180.
    我無法關閉 {}（{}）的工具，所以沒有啟動它。OpenGlide 已用 Codex 0.172、0.179 和 0.180 測試。
    我无法关闭 {}（{}）的工具，所以没有启动它。OpenGlide 已用 Codex 0.172、0.179 和 0.180 测试。

    I could not read the models in Codex, so I did not start it. Update Codex and try again.
    我無法讀取 Codex 的模型，所以沒有啟動它。請更新 Codex 後再試。
    我无法读取 Codex 的模型，所以没有启动它。请更新 Codex 后再试。

    I could not read the MCP servers in Codex, so I did not start it.
    我無法讀取 Codex 的 MCP 伺服器，所以沒有啟動它。
    我无法读取 Codex 的 MCP 服务器，所以没有启动它。

    I could not switch off an MCP server in Codex, so I did not start it.
    我無法關閉 Codex 的 MCP 伺服器，所以沒有啟動它。
    我无法关闭 Codex 的 MCP 服务器，所以没有启动它。

    Codex stopped. Update Codex and try again.
    Codex 停止了。請更新 Codex 後再試。
    Codex 停止了。请更新 Codex 后再试。

    Codex did not start.
    Codex 沒有啟動。
    Codex 没有启动。

    Codex could not check your ChatGPT sign-in: {}
    Codex 無法檢查你的 ChatGPT 登入狀態：{}
    Codex 无法检查你的 ChatGPT 登录状态：{}

    Codex is not signed in with ChatGPT. Run codex login in Terminal.
    Codex 尚未以 ChatGPT 登入。請在「終端機」執行 codex login。
    Codex 尚未用 ChatGPT 登录。请在“终端”中运行 codex login。

    ChatGPT tried to use a tool, so I stopped.
    ChatGPT 嘗試使用工具，所以我停止了。
    ChatGPT 尝试使用工具，所以我停止了。

    Codex stopped before it listed the models. Update Codex and try again.
    Codex 在列出模型之前停止了。請更新 Codex 後再試。
    Codex 在列出模型之前停止了。请更新 Codex 后再试。

    Gemini's free limit is used up. Wait a minute and try again. If it still fails, the daily limit is reached and starts again at midnight Pacific time.
    Gemini 的免費用量已用完。請等一分鐘再試。如果仍然失敗，即已達每日上限，會在太平洋時間午夜重新計算。
    Gemini 的免费用量已用完。请等一分钟再试。如果仍然失败，说明已达每日上限，会在太平洋时间午夜重新计算。

    Gemini did not take the request. Check the key and the model name.
    Gemini 沒有接受請求。請檢查金鑰和模型名稱。
    Gemini 没有接受请求。请检查密钥和模型名称。

    Gemini did not accept the key.
    Gemini 不接受這個金鑰。
    Gemini 不接受这个密钥。

    Gemini does not have the model {}.
    Gemini 沒有模型 {}。
    Gemini 没有模型 {}。

    Gemini is busy. Try again in a moment.
    Gemini 目前繁忙，請稍後再試。
    Gemini 目前繁忙，请稍后再试。

    Gemini answered with error {#}.
    Gemini 回應錯誤 {}。
    Gemini 返回错误 {}。

    Gemini stopped with an error.
    Gemini 因錯誤而停止。
    Gemini 因错误而停止。

    Gemini refused this request.
    Gemini 拒絕了這個指令。
    Gemini 拒绝了这个指令。

    Gemini did not list its models. Check the key.
    Gemini 沒有提供模型列表。請檢查金鑰。
    Gemini 没有提供模型列表。请检查密钥。

    This AI gave no usable answer.
    這個 AI 沒有給出可用的回答。
    这个 AI 没有给出可用的回答。

    First step after {#} s, whole plan after {#} s, {#} of {#} right
    {1} 秒後開始第一步，{2} 秒後完成整個計劃，{4} 個中有 {3} 個正確
    {1} 秒后开始第一步，{2} 秒后完成整个计划，{4} 个中有 {3} 个正确

    Claude plan: {#}% of its weekly limit is used.
    Claude 方案：每週用量已用 {}%。
    Claude 订阅：每周用量已用 {}%。

    Claude plan: {#}% of its 5-hour limit is used.
    Claude 方案：5 小時用量已用 {}%。
    Claude 订阅：5 小时用量已用 {}%。

    It resets at Mon {}.
    星期一 {} 重新計算。
    星期一 {} 重新计算。

    It resets at Tue {}.
    星期二 {} 重新計算。
    星期二 {} 重新计算。

    It resets at Wed {}.
    星期三 {} 重新計算。
    星期三 {} 重新计算。

    It resets at Thu {}.
    星期四 {} 重新計算。
    星期四 {} 重新计算。

    It resets at Fri {}.
    星期五 {} 重新計算。
    星期五 {} 重新计算。

    It resets at Sat {}.
    星期六 {} 重新計算。
    星期六 {} 重新计算。

    It resets at Sun {}.
    星期日 {} 重新計算。
    星期日 {} 重新计算。

    It resets at {}.
    {} 重新計算。
    {} 重新计算。

    The bot's token is not in the keychain. Paste it again.
    鑰匙圈中沒有機械人的權杖。請重新貼上。
    钥匙串中没有机器人的 token。请重新粘贴。

    That is not a bot token. BotFather's message has it: numbers, a colon, then a long mix of letters.
    這不是機械人的權杖。它在 BotFather 的訊息中：數字、冒號，然後是一長串字母。
    这不是机器人的 token。它在 BotFather 的消息中：数字、冒号，然后是一长串字母。

    Telegram did not accept this token. Copy it again from BotFather.
    Telegram 不接受這個權杖。請從 BotFather 重新拷貝。
    Telegram 不接受这个 token。请从 BotFather 重新拷贝。

    Another program is using this bot. Make a new bot only for OpenGlide.
    另一個程式正在使用這個機械人。請為 OpenGlide 建立專用的新機械人。
    另一个程序正在使用这个机器人。请为 OpenGlide 创建专用的新机器人。

    No connection to Telegram. Trying again.
    無法連接 Telegram，正在重試。
    无法连接 Telegram，正在重试。

    No, not done
    不要，沒有執行
    不要，没有执行

    That question is over.
    這個問題已經過期。
    这个问题已经过期。

    Picture of the screen
    螢幕圖片
    屏幕图片

    What is running
    正在執行什麼
    正在执行什么

    Stop everything
    停止所有工作
    停止所有任务

    Your phone is linked to this Mac. Nobody else can give it orders.
    你的手機已連接這部 Mac。其他人不能向它下指令。
    你的手机已连接这台 Mac。其他人不能给它下指令。

    Nothing is running. Your Mac is ready.
    沒有工作正在進行。你的 Mac 已就緒。
    没有任务正在进行。你的 Mac 已就绪。

    Stopped.
    已停止。
    已停止。

    Nothing was running.
    沒有工作正在進行。
    没有任务正在进行。

    Your Mac was not reachable when you sent this, so I did not do it: “{}”
    你傳送時無法連接 Mac，所以我沒有執行：「{}」
    你发送时无法连接 Mac，所以我没有执行：“{}”

    Do it now
    現在執行
    现在执行

    Your Mac is on but locked, so nothing was done. I can't unlock it. You have to do that at the Mac.
    你的 Mac 已開機但鎖定了，所以沒有執行。我不能解鎖，你需要在 Mac 前解鎖。
    你的 Mac 已开机但锁定了，所以没有执行。我不能解锁，你需要在 Mac 前解锁。

    Another user is signed in at your Mac now, so nothing was done.
    另一位使用者正在使用你的 Mac，所以沒有執行。
    另一位用户正在使用你的 Mac，所以没有执行。

    OpenGlide may not click or type on your Mac: Accessibility is off in System Settings.
    OpenGlide 不能在你的 Mac 上點按或輸入：「系統設定」中的「輔助使用」已關閉。
    OpenGlide 不能在你的 Mac 上点击或输入：“系统设置”中的“辅助功能”已关闭。

    OpenGlide is waiting for a Yes or No at the Mac. Try again in a moment.
    OpenGlide 正在等 Mac 前的人回答。請稍後再試。
    OpenGlide 正在等 Mac 前的人回答。请稍后再试。

    That did not start. Try again.
    沒有開始執行。請再試一次。
    没有开始执行。请再试一次。

    Working on it: “{}”
    正在執行：「{}」
    正在执行：“{}”

    Show screen
    顯示螢幕
    显示屏幕

    The picture could not be sent. Try again.
    圖片無法傳送。請再試一次。
    图片无法发送。请再试一次。

    macOS did not give me a picture.
    macOS 沒有提供圖片。
    macOS 没有提供图片。

    OpenGlide may not take pictures: switch on Screen Recording for it in System Settings on your Mac.
    OpenGlide 不能擷取畫面：請在 Mac 的「系統設定」開啟它的「螢幕與系統錄音」權限。
    OpenGlide 不能截取画面：请在 Mac 的“系统设置”中开启它的“录屏与系统录音”权限。

    Orders from the phone
    從手機下指令
    从手机下指令

    OpenGlide: reachable from the phone
    OpenGlide：可從手機使用
    OpenGlide：可从手机使用

    Send orders to this Mac from anywhere, through Telegram.
    透過 Telegram，在任何地方向這部 Mac 下指令。
    通过 Telegram，在任何地方给这台 Mac 下指令。

    Connection
    連線
    连接

    Connecting to Telegram
    正在連接 Telegram
    正在连接 Telegram

    Set up once
    設定一次即可
    设置一次即可

    The bot is yours alone and free. Its token stays in this Mac's keychain. Never send the token to anyone.
    這個機械人只屬於你，而且免費。權杖只保存在這部 Mac 的鑰匙圈。切勿把權杖傳給任何人。
    这个机器人只属于你，而且免费。token 只保存在这台 Mac 的钥匙串中。切勿把 token 发给任何人。

    1. Make a bot
    1. 建立機械人
    1. 创建机器人

    In Telegram, send /newbot to BotFather and pick any name. It answers with a token.
    在 Telegram 向 BotFather 傳送 /newbot，然後取任何名字。它會回覆一個權杖。
    在 Telegram 中给 BotFather 发送 /newbot，然后取任意名字。它会回复一个 token。

    Open BotFather
    打開 BotFather
    打开 BotFather

    2. Paste its token
    2. 貼上權杖
    2. 粘贴 token

    Token
    權杖
    token

    Connect
    連接
    连接

    3. Link your phone
    3. 連接你的手機
    3. 连接你的手机

    The code works once, for ten minutes. The first phone that uses it becomes the only one that can give orders, so show it to nobody.
    這個代碼只能用一次，十分鐘內有效。第一部使用它的手機會成為唯一能下指令的手機，所以不要給別人看。
    这个二维码只能用一次，十分钟内有效。第一部使用它的手机会成为唯一能下指令的手机，所以不要给别人看。

    QR code that links your phone
    用來連接手機的 QR 碼
    用来连接手机的二维码

    Scan this with your phone's camera, then tap Start in Telegram.
    用手機相機掃描，然後在 Telegram 點「Start」。
    用手机相机扫描，然后在 Telegram 中点“Start”。

    New Code
    新代碼
    新二维码

    Linked to {}
    已連接 {}
    已连接 {}

    Write to @{} in Telegram. Nobody else can give orders.
    在 Telegram 傳訊息給 @{}。其他人不能下指令。
    在 Telegram 中给 @{} 发消息。其他人不能下指令。

    Unlink
    取消連接
    取消连接

    When you are away
    你不在時
    你不在时

    OpenGlide can't wake a sleeping Mac or unlock a locked one. With this on, leave the lid open and the charger in. Anyone standing at the Mac can then use it too.
    OpenGlide 不能喚醒睡眠中的 Mac，也不能解鎖。開啟後，請不要合上螢幕，並保持接上充電器。站在 Mac 前的人也能使用它。
    OpenGlide 不能唤醒睡眠中的 Mac，也不能解锁。开启后，请不要合上屏幕，并保持接通充电器。站在 Mac 前的人也能使用它。

    Keep this Mac awake
    保持這部 Mac 喚醒
    保持这台 Mac 唤醒

    The screen stays on while the charger is in, so the Mac does not sleep or lock by itself.
    接上充電器時螢幕會保持開啟，Mac 不會自動睡眠或鎖定。
    接通充电器时屏幕会保持开启，Mac 不会自动睡眠或锁定。

    Your phone gets a Yes or No question first.
    會先在你的手機上問你好不好。
    会先在你的手机上问你好不好。

    Run without asking, as you chose under Actions & Safety.
    按照你在「操作與安全」的選擇，直接執行而不詢問。
    按照你在“操作与安全”中的选择，直接执行而不询问。

    Your orders, OpenGlide's answers and the pictures you ask for go through Telegram, which can read them. Anyone who gets into your Telegram account can control this Mac, so turn on two-step verification there.
    你的指令、OpenGlide 的回答和你要求的圖片都會經過 Telegram，而 Telegram 可以讀取。任何進入你 Telegram 帳戶的人都能控制這部 Mac，所以請在 Telegram 開啟兩步驗證。
    你的指令、OpenGlide 的回答和你要求的图片都会经过 Telegram，而 Telegram 可以读取。任何进入你 Telegram 账户的人都能控制这台 Mac，所以请在 Telegram 中开启两步验证。

    I only take orders you write yourself, not forwarded messages.
    我只接受你親自寫的指令，不接受轉寄的訊息。
    我只接受你亲自写的指令，不接受转发的消息。

    I can't hear voice messages yet. Use the microphone on your phone's keyboard, so your words arrive as text.
    我還聽不到語音訊息。請用手機鍵盤上的麥克風，把話轉成文字傳來。
    我还听不到语音消息。请用手机键盘上的麦克风，把话转成文字发来。

    I only read text.
    我只能讀文字。
    我只能读文字。

    That is too long. Use one or two sentences.
    內容太長。請用一兩句話。
    内容太长。请用一两句话。

    That order is too old now. Send it again.
    這個指令已經過時。請重新傳送。
    这个指令已经过时。请重新发送。

    your phone
    你的手機
    你的手机

    Private mode
    私密模式
    私密模式

    On: OPENGLIDE_PRIVATE is set.
    已開啟：已設定 OPENGLIDE_PRIVATE。
    已开启：已设置 OPENGLIDE_PRIVATE。

    Turns off update checks and Claude Code's own telemetry. Your requests still go to the AI you chose.
    關閉更新檢查和 Claude Code 本身的數據收集。你的指令仍會傳送給你選擇的 AI。
    关闭更新检查和 Claude Code 自身的数据收集。你的指令仍会发送给你选择的 AI。

    Menu bar only
    只顯示在選單列
    只显示在菜单栏

    Starts without a window. The Dock icon shows only while this window is open.
    啟動時不顯示視窗。只有這個視窗打開時，Dock 才會顯示圖像。
    启动时不显示窗口。只有这个窗口打开时，程序坞才会显示图标。

    Update available: {}
    有新版本：{}
    有新版本：{}

    Update available
    有新版本
    有新版本

    OpenGlide {} is out.
    OpenGlide {} 已推出。
    OpenGlide {} 已发布。

    Update
    更新
    更新

    Check for updates
    檢查更新
    检查更新

    Off in private mode. Update by hand: git pull && Support/install.
    私密模式下已關閉。請手動更新：git pull && Support/install。
    私密模式下已关闭。请手动更新：git pull && Support/install。

    Once a day, OpenGlide asks GitHub for the newest version.
    OpenGlide 每天向 GitHub 查詢一次最新版本。
    OpenGlide 每天向 GitHub 查询一次最新版本。

    AI listening
    AI 聆聽
    AI 聆听

    Google Gemini hears you, and knows the names of your apps.
    由 Google Gemini 聽你說話，並認得你的 App 名稱。
    由 Google Gemini 听你说话，并认识你的 App 名称。

    Google Gemini hears you far better than Apple speech. Copy a free key, then press Paste Key. Your voice goes to Google.
    Google Gemini 比 Apple 語音辨識準確得多。請拷貝免費金鑰，然後按「貼上金鑰」。你的聲音會傳送給 Google。
    Google Gemini 比 Apple 语音识别准确得多。请拷贝免费密钥，然后点“粘贴密钥”。你的声音会发送给 Google。

    Paste Key
    貼上金鑰
    粘贴密钥

    The clipboard has no Gemini key. Copy it, then press Paste Key.
    剪貼簿沒有 Gemini 金鑰。請先拷貝，再按「貼上金鑰」。
    剪贴板中没有 Gemini 密钥。请先拷贝，再点“粘贴密钥”。

    OpenGlide listens in {}. Its own speech runs on this Mac.
    OpenGlide 會聽{}。它自己的語音辨識在這部 Mac 上運作。
    OpenGlide 会听{}。它自己的语音识别在这台 Mac 上运行。

    廣東話 (Cantonese)
    廣東話
    粤语

    普通话 (Mandarin)
    普通話
    普通话

    English (US)
    英文（美國）
    英语（美国）

    English (UK)
    英文（英國）
    英语（英国）

    Čeština
    捷克文
    捷克语

    Deutsch
    德文
    德语

    Español
    西班牙文
    西班牙语

    Français
    法文
    法语

    Italiano
    意大利文
    意大利语

    Nederlands
    荷蘭文
    荷兰语

    Polski
    波蘭文
    波兰语

    Português (Brasil)
    葡萄牙文（巴西）
    葡萄牙语（巴西）

    Português (Portugal)
    葡萄牙文（葡萄牙）
    葡萄牙语（葡萄牙）

    Slovenčina
    斯洛伐克文
    斯洛伐克语

    Dictation language
    聽寫語言
    听写语言

    Add {} under System Settings > Keyboard > Dictation for live words while you talk. Until then, {} writes your request when you let go of right ⌥.
    如要說話時即時看到文字，請在「系統設定」>「鍵盤」>「聽寫」加入{}。在此之前，{} 會在你放開右 ⌥ 後寫出你的話。
    如要说话时实时看到文字，请在“系统设置”>“键盘”>“听写”中添加{}。在此之前，{} 会在你松开右 ⌥ 后写出你的话。

    Gemini could not listen. Using this Mac's speech for now.
    Gemini 無法聆聽。暫時使用這部 Mac 的語音辨識。
    Gemini 无法聆听。暂时使用这台 Mac 的语音识别。

    Gemini could not listen: {}. Using this Mac's speech for now.
    Gemini 無法聆聽：{}。暫時使用這部 Mac 的語音辨識。
    Gemini 无法聆听：{}。暂时使用这台 Mac 的语音识别。

    Gemini was too slow.
    Gemini 太慢了。
    Gemini 太慢了。

    Google's limit for the live screen is used up for now. Your AI goes on without it.
    Google 的即時畫面用量暫時用完。你的 AI 會繼續工作。
    Google 的实时画面用量暂时用完。你的 AI 会继续工作。

    The live screen connection ended.
    即時畫面的連線已結束。
    实时画面的连接已结束。

    The live screen could not connect. Your AI goes on without it.
    即時畫面無法連線。你的 AI 會繼續工作。
    实时画面无法连接。你的 AI 会继续工作。

    The live screen could not connect: {}. Your AI goes on without it.
    即時畫面無法連線：{}。你的 AI 會繼續工作。
    实时画面无法连接：{}。你的 AI 会继续工作。

    The live screen keeps losing its connection. Your AI goes on without it.
    即時畫面不斷斷線。你的 AI 會繼續工作。
    实时画面不断断线。你的 AI 会继续工作。

    Trying {}…
    正在嘗試 {}…
    正在尝试 {}…

    Works with {}: {#} of 3 test orders right.
    可使用 {}：3 個測試指令中有 {} 個正確。
    可使用 {}：3 个测试指令中有 {} 个正确。

    Works with {}: {#} of 3 test orders right, first step {#} s after the last word.
    可使用 {}：3 個測試指令中有 {} 個正確，說完後 {} 秒開始第一步。
    可使用 {}：3 个测试指令中有 {} 个正确，说完后 {} 秒开始第一步。

    No live model worked with your key.
    沒有即時模型可用於你的金鑰。
    没有实时模型可用于你的密钥。

    Google said: {}
    Google 回覆：{}
    Google 回复：{}

    no connection
    沒有連線
    没有连接

    not connected
    未連線
    未连接

    refused or offline
    被拒絕或離線
    被拒绝或离线

    Enable Microphone for OpenGlide under Privacy & Security.
    請在「隱私權與安全性」為 OpenGlide 開啟麥克風。
    请在“隐私与安全性”中为 OpenGlide 开启麦克风。

    The microphone stopped. Turn hands-free on again.
    麥克風停止了。請重新開啟持續聆聽。
    麦克风停止了。请重新开启持续聆听。

    Connect a microphone to continue.
    請連接麥克風以繼續。
    请连接麦克风以继续。

    This Mac has an Intel chip, so OpenGlide uses Apple's speech recognition. The better speech model needs Apple silicon.
    這部 Mac 使用 Intel 晶片，所以 OpenGlide 使用 Apple 的語音辨識。較好的語音模型需要 Apple 晶片。
    这台 Mac 使用 Intel 芯片，所以 OpenGlide 使用 Apple 的语音识别。更好的语音模型需要 Apple 芯片。

    The installer is missing from this copy of OpenGlide. Reinstall the app.
    這份 OpenGlide 缺少安裝程式。請重新安裝 App。
    这份 OpenGlide 缺少安装程序。请重新安装 App。

    The install stopped. Check your internet connection and try again.
    安裝停止了。請檢查網絡連線，然後再試一次。
    安装停止了。请检查网络连接，然后再试一次。

    The download stopped. Check your internet connection and try again.
    下載停止了。請檢查網絡連線，然後再試一次。
    下载停止了。请检查网络连接，然后再试一次。

    The install could not start.
    無法開始安裝。
    无法开始安装。

    Starting the install
    正在開始安裝
    正在开始安装

    Step {#} of {#}: {}
    第 {1} 步，共 {2} 步：{3}
    第 {1} 步，共 {2} 步：{3}

    downloading the installer tool (uv {})
    下載安裝工具（uv {}）
    下载安装工具（uv {}）

    using uv from this Mac
    使用這部 Mac 上的 uv
    使用这台 Mac 上的 uv

    installing Python packages
    安裝 Python 套件
    安装 Python 软件包

    downloading the speech model
    下載語音模型
    下载语音模型

    downloading the speech model (about {})
    下載語音模型（約 {}）
    下载语音模型（约 {}）

    The speech model needs a Mac with Apple silicon.
    語音模型需要配備 Apple 晶片的 Mac。
    语音模型需要配备 Apple 芯片的 Mac。

    The speech model is ready.
    語音模型已就緒。
    语音模型已就绪。

    The speech model did not match its checksum, so it was not used.
    語音模型與校驗碼不符，所以沒有使用。
    语音模型与校验码不符，所以没有使用。

    The uv download did not match its checksum, so it was not used.
    下載的 uv 與校驗碼不符，所以沒有使用。
    下载的 uv 与校验码不符，所以没有使用。

    macOS cannot hear this language on this Mac yet. Set up Parakeet speech in the OpenGlide window, or add the language under Keyboard > Dictation.
    這部 Mac 的 macOS 還不能辨識這種語言。請在 OpenGlide 視窗設定語音模型，或在「鍵盤」>「聽寫」加入這種語言。
    这台 Mac 的 macOS 还不能识别这种语言。请在 OpenGlide 窗口中设置语音模型，或在“键盘”>“听写”中添加这种语言。

    On-device transcription ended. Start listening again.
    裝置上的語音辨識已結束。請重新開始聆聽。
    设备上的语音识别已结束。请重新开始聆听。

    The last words were unclear. Repeat the instruction.
    最後幾個字聽不清楚。請再說一次。
    最后几个字听不清楚。请再说一次。

    Speech recognition fell behind. Please try again.
    語音辨識跟不上。請再試一次。
    语音识别跟不上。请再试一次。

    Speech recognition ended. Start listening again.
    語音辨識已結束。請重新開始聆聽。
    语音识别已结束。请重新开始聆听。

    The microphone changed. Restart voice.
    麥克風已更換。請重新開始聆聽。
    麦克风已更换。请重新开始聆听。

    Couldn’t allocate a speech buffer.
    無法準備語音緩衝區。
    无法准备语音缓冲区。

    Couldn’t convert microphone audio.
    無法轉換麥克風的聲音。
    无法转换麦克风的声音。

    Speech recognition fell behind. Please repeat your request.
    語音辨識跟不上。請再說一次。
    语音识别跟不上。请再说一次。

    On-device streaming failed. Please repeat your request.
    裝置上的即時辨識失敗。請再說一次。
    设备上的实时识别失败。请再说一次。

    Allow Speech Recognition in Privacy & Security to use voice.
    請在「隱私權與安全性」允許語音辨識，才能使用聲音。
    请在“隐私与安全性”中允许语音识别，才能使用声音。

    Audio processing fell behind. Please repeat your request.
    聲音處理跟不上。請再說一次。
    声音处理跟不上。请再说一次。

    Audio capture failed. Please try again.
    錄音失敗。請再試一次。
    录音失败。请再试一次。

    I couldn’t confirm the whole request. Please repeat it or use hold to talk.
    我無法確認整個指令。請再說一次，或按住說話鍵說話。
    我无法确认整个指令。请再说一次，或按住说话键说话。

    The spoken request is too long. Try a shorter instruction.
    說的內容太長。請用較短的指令。
    说的内容太长。请用更短的指令。

    Couldn’t confirm the last words. Please repeat the instruction.
    無法確認最後幾個字。請再說一次。
    无法确认最后几个字。请再说一次。

    Spoken replies
    語音回答
    语音回答

    Speak replies
    說出回答
    说出回答

    Voice
    聲音
    声音

    Off
    關閉
    关闭

    In hands-free
    持續聆聽時
    持续聆听时

    Always
    永遠
    始终

    Automatic
    自動
    自动

    Automatic, {}
    自動，{}
    自动，{}

    Automatic ({})
    自動（{}）
    自动（{}）

    Own server
    自己的伺服器
    自己的服务器

    Sample
    試聽
    试听

    One short line in this voice.
    用這個聲音說一句話。
    用这个声音说一句话。

    Play Sample
    播放試聽
    播放试听

    Talk while it works
    工作時也說話
    工作时也说话

    A short line such as “On it” when a request takes longer.
    指令需時較長時，說一句簡短的話，例如「正在處理」。
    指令需要较长时间时，说一句简短的话，例如“正在处理”。

    The last reply used the Mac voice. {}
    上次回答使用了 Mac 的聲音。{}
    上次回答使用了 Mac 的声音。{}

    Shows answers without speaking.
    只顯示回答，不說出來。
    只显示回答，不说出来。

    Out loud in hands-free.
    持續聆聽時說出來。
    持续聆听时说出来。

    Out loud every time.
    每次都說出來。
    每次都说出来。

    A voice on this Mac.
    這部 Mac 上的聲音。
    这台 Mac 上的声音。

    Private mode: the Mac voice speaks.
    私密模式：使用 Mac 的聲音。
    私密模式：使用 Mac 的声音。

    Your ElevenLabs voices, including cloned ones.
    你的 ElevenLabs 聲音，包括複製的聲音。
    你的 ElevenLabs 声音，包括克隆的声音。

    A speech server on this Mac, such as Kokoro.
    這部 Mac 上的語音伺服器，例如 Kokoro。
    这台 Mac 上的语音服务器，例如 Kokoro。

    A server with the OpenAI speech format.
    使用 OpenAI 語音格式的伺服器。
    使用 OpenAI 语音格式的服务器。

    The text OpenGlide speaks goes to {}.
    OpenGlide 說的文字會傳送給 {}。
    OpenGlide 说的文字会发送给 {}。

    Private mode is on, so the Mac voice speaks instead.
    私密模式已開啟，所以改用 Mac 的聲音。
    私密模式已开启，所以改用 Mac 的声音。

    A server at localhost keeps the text on this Mac.
    localhost 上的伺服器會把文字留在這部 Mac。
    localhost 上的服务器会把文字留在这台 Mac 上。

    Personal Voice
    個人聲音
    个人声音

    Let OpenGlide speak in the voice you made on this Mac.
    讓 OpenGlide 使用你在這部 Mac 建立的聲音。
    让 OpenGlide 使用你在这台 Mac 上创建的声音。

    Allow
    允許
    允许

    Better voices
    更好的聲音
    更好的声音

    Only basic voices are installed. Premium voices are free in System Settings > Accessibility > Read & Speak > System voice > Manage Voices.
    目前只安裝了基本聲音。你可以在「系統設定」>「輔助使用」的朗讀設定中，免費下載高品質的系統聲音。
    目前只安装了基本声音。你可以在“系统设置”>“辅助功能”的朗读设置中，免费下载高品质的系统声音。

    Voice ID
    聲音 ID
    声音 ID

    Paste a voice ID
    貼上聲音 ID
    粘贴声音 ID

    Load
    載入
    载入

    ElevenLabs API key
    ElevenLabs API 金鑰
    ElevenLabs API 密钥

    Saved, also used by Voice
    已儲存，語音對話也會使用
    已保存，语音对话也会使用

    Saved. Empty keeps it
    已儲存。留空即沿用
    已保存。留空即沿用

    Optional
    可選
    可选

    Type a valid address first.
    請先輸入有效的位址。
    请先输入有效的地址。

    Saved in the keychain.
    已儲存到鑰匙圈。
    已保存到钥匙串。

    No sound from {} within {} seconds.
    {} 在 {} 秒內沒有傳來聲音。
    {} 在 {} 秒内没有传来声音。

    {} sent no sound.
    {} 沒有傳來聲音。
    {} 没有传来声音。

    {} could not be reached ({}).
    無法連接 {}（{}）。
    无法连接 {}（{}）。

    {} could not be reached.
    無法連接 {}。
    无法连接 {}。

    The speakers changed.
    喇叭已更換。
    扬声器已更换。

    The speakers could not start.
    喇叭無法啟動。
    扬声器无法启动。

    Private mode is on, so this voice service is not asked.
    私密模式已開啟，所以不會使用這個語音服務。
    私密模式已开启，所以不会使用这个语音服务。

    Loading voices
    正在載入聲音
    正在载入声音

    {} sent no list.
    {} 沒有提供列表。
    {} 没有提供列表。

    No voices found. Paste a voice ID.
    找不到聲音。請貼上聲音 ID。
    未找到声音。请粘贴声音 ID。

    {#} voices
    {} 個聲音
    {} 个声音

    that server
    該伺服器
    该服务器

    Basic
    基本
    基本

    Enhanced
    增強
    增强

    Premium
    高品質
    高品质

    {} (Personal Voice)
    {}（個人聲音）
    {}（个人声音）

    {} (Enhanced)
    {}（增強）
    {}（增强）

    {} (Premium)
    {}（高品質）
    {}（高品质）

    The server address must start with https, or http for this Mac.
    伺服器位址必須以 https 開頭；這部 Mac 上的伺服器可用 http。
    服务器地址必须以 https 开头；这台 Mac 上的服务器可用 http。

    Choose an ElevenLabs voice or paste its voice ID.
    請選擇 ElevenLabs 聲音，或貼上聲音 ID。
    请选择 ElevenLabs 声音，或粘贴声音 ID。

    Paste your ElevenLabs API key first.
    請先貼上 ElevenLabs API 金鑰。
    请先粘贴 ElevenLabs API 密钥。

    Type the speech model first, such as kokoro.
    請先輸入語音模型，例如 kokoro。
    请先输入语音模型，例如 kokoro。

    Type a voice first, such as af_heart.
    請先輸入聲音，例如 af_heart。
    请先输入声音，例如 af_heart。

    ElevenLabs did not send a voice list.
    ElevenLabs 沒有提供聲音列表。
    ElevenLabs 没有提供声音列表。

    The server did not send a voice list. Type the voice name.
    伺服器沒有提供聲音列表。請輸入聲音名稱。
    服务器没有提供声音列表。请输入声音名称。

    {} sent text instead of sound.
    {} 傳來的是文字，不是聲音。
    {} 传来的是文字，不是声音。

    {} did not accept the key.
    {} 不接受這個金鑰。
    {} 不接受这个密钥。

    {} says the account has no credit left.
    {} 表示帳戶已沒有餘額。
    {} 表示账户已没有余额。

    {} does not know that voice or address.
    {} 沒有這個聲音或位址。
    {} 没有这个声音或地址。

    {} is busy or the quota is used up.
    {} 目前繁忙，或用量已用完。
    {} 目前繁忙，或用量已用完。

    {} answered {#}
    {} 回應 {}
    {} 返回 {}

    Voice conversation ended
    語音對話已結束
    语音对话已结束

    Connecting to {}
    正在連接 {}
    正在连接 {}

    Voice conversation ended. Hands-free uses OpenGlide's own speech.
    語音對話已結束。持續聆聽會使用 OpenGlide 自己的語音辨識。
    语音对话已结束。持续聆听会使用 OpenGlide 自己的语音识别。

    Paste your {} API key first.
    請先貼上 {} API 金鑰。
    请先粘贴 {} API 密钥。

    ElevenLabs did not accept the key or the agent ID (HTTP {}).
    ElevenLabs 不接受金鑰或代理 ID（HTTP {}）。
    ElevenLabs 不接受密钥或智能体 ID（HTTP {}）。

    {} did not answer. Check the key, the model and the network.
    {} 沒有回應。請檢查金鑰、模型和網絡。
    {} 没有响应。请检查密钥、模型和网络。

    {} ended the conversation
    {} 結束了對話
    {} 结束了对话

    {} is listening. Double-tap right Option to end.
    {} 正在聆聽。連按兩下右 Option 可結束。
    {} 正在聆听。连按两下右 Option 可结束。

    {} will end the conversation soon.
    {} 即將結束對話。
    {} 即将结束对话。

    The microphone or speakers changed. Start talking again.
    麥克風或喇叭已更換。請重新開始說話。
    麦克风或扬声器已更换。请重新开始说话。

    Holding right ⌥ still uses OpenGlide's own speech. Voice requests always ask before risky steps.
    按住右 ⌥ 仍會使用 OpenGlide 自己的語音辨識。語音對話中的指令，在有風險的步驟之前永遠會先問你。
    按住右 ⌥ 仍会使用 OpenGlide 自己的语音识别。语音对话中的指令，在有风险的步骤之前始终会先问你。

    The agent needs OpenGlide's four client tools. See docs/VOICE.md.
    代理需要 OpenGlide 的四個用戶端工具。請參閱 docs/VOICE.md。
    智能体需要 OpenGlide 的四个客户端工具。请参阅 docs/VOICE.md。

    OpenGlide hears you and answers on this Mac.
    OpenGlide 在這部 Mac 上聽你說話並回答。
    OpenGlide 在这台 Mac 上听你说话并回答。

    Talk with a voice model that uses OpenGlide for you.
    與語音模型對話，由它替你使用 OpenGlide。
    与语音模型对话，由它替你使用 OpenGlide。

    OpenGlide (default)
    OpenGlide（預設）
    OpenGlide（默认）

    OpenGlide (on this Mac)
    OpenGlide（在這部 Mac 上）
    OpenGlide（在这台 Mac 上）

    Agent ID
    代理 ID
    智能体 ID

    Your ElevenLabs agent
    你的 ElevenLabs 代理
    你的 ElevenLabs 智能体

    End Conversation
    結束對話
    结束对话

    Start Talking
    開始對話
    开始对话

    {} API key
    {} API 金鑰
    {} API 密钥

    Empty for a public agent
    公開代理可留空
    公开智能体可留空

    Voice conversation ended: the setting changed.
    語音對話已結束：設定已更改。
    语音对话已结束：设置已更改。

    OpenGlide's own speech is on.
    正在使用 OpenGlide 自己的語音辨識。
    正在使用 OpenGlide 自己的语音识别。

    Saved. Press Start Talking or double-tap right ⌥.
    已儲存。請按「開始對話」或連按兩下右 ⌥。
    已保存。请点“开始对话”或连按两下右 ⌥。

    OpenGlide turns your speech into text on this Mac and speaks its own answers.
    OpenGlide 在這部 Mac 上把你的話轉成文字，並說出自己的回答。
    OpenGlide 在这台 Mac 上把你的话转成文字，并说出自己的回答。

    Your voice goes to {}, and so does what OpenGlide reads on screen when the model asks. {} bills you for it.
    你的聲音會傳送給 {}；模型要求時，OpenGlide 在螢幕上讀到的內容也會傳送。費用由 {} 收取。
    你的声音会发送给 {}；模型要求时，OpenGlide 在屏幕上读到的内容也会发送。费用由 {} 收取。

    That model name is not valid.
    模型名稱無效。
    模型名称无效。

    Paste the ID of your ElevenLabs agent first.
    請先貼上 ElevenLabs 代理的 ID。
    请先粘贴 ElevenLabs 智能体的 ID。

    OpenGlide's own speech needs no connection.
    OpenGlide 自己的語音辨識不需要連線。
    OpenGlide 自己的语音识别不需要连接。

    ElevenLabs sent an address that is not its own.
    ElevenLabs 傳來的位址不屬於它自己。
    ElevenLabs 传来的地址不属于它自己。

    ElevenLabs did not send a conversation address.
    ElevenLabs 沒有提供對話位址。
    ElevenLabs 没有提供对话地址。

    OpenAI reported an error.
    OpenAI 回報錯誤。
    OpenAI 报告错误。

    Set the agent's audio to PCM in ElevenLabs. OpenGlide cannot play u-law.
    請在 ElevenLabs 把代理的聲音格式設為 PCM。OpenGlide 不能播放 u-law。
    请在 ElevenLabs 中把智能体的声音格式设为 PCM。OpenGlide 不能播放 u-law。

    Start listening again to use the new setting.
    請重新開始聆聽，新設定才會生效。
    请重新开始聆听，新设置才会生效。

    Set up AI listening or speech on this Mac first.
    請先設定 AI 聆聽或這部 Mac 的語音模型。
    请先设置 AI 聆听或这台 Mac 上的语音模型。

    Set up AI listening or speech on this Mac in the OpenGlide window first.
    請先在 OpenGlide 視窗設定 AI 聆聽或這部 Mac 的語音模型。
    请先在 OpenGlide 窗口中设置 AI 聆听或这台 Mac 上的语音模型。

    Needs your Gemini key: switch on AI listening first.
    需要你的 Gemini 金鑰：請先開啟 AI 聆聽。
    需要你的 Gemini 密钥：请先开启 AI 聆听。

    Listening…
    聆聽中…
    聆听中…

    Release {} to send
    放開 {} 即送出
    松开 {} 即发送

    Say “stop listening” to end
    說「停止聆聽」便會結束
    说“停止聆听”就会结束

    I did not hear anything. Try again.
    我聽不到任何聲音。請再試一次。
    我没有听到任何声音。请再试一次。

    I missed that. Say it again.
    我沒聽清楚。請再說一次。
    我没听清楚。请再说一次。

    Hands-free: listening
    持續聆聽中
    持续聆听中

    Hands-free listening
    持續聆聽
    持续聆听

    Hands-free paused: {} is using the microphone
    持續聆聽已暫停：{} 正在使用麥克風
    持续聆听已暂停：{} 正在使用麦克风

    another app
    另一個 App
    另一个 App

    Hands-free paused
    持續聆聽已暫停
    持续聆听已暂停

    Hands-free off
    持續聆聽已關閉
    持续聆听已关闭

    Hands-free off after 30 quiet minutes
    30 分鐘沒有聲音，持續聆聽已關閉
    30 分钟没有声音，持续聆听已关闭

    Hands-free needs the speech model for {}. Set it up in the OpenGlide window.
    持續聆聽需要{}的語音模型。請在 OpenGlide 視窗設定。
    持续聆听需要{}的语音模型。请在 OpenGlide 窗口中设置。

    Turn on OpenGlide in System Settings, Privacy & Security, Accessibility
    請在「系統設定」>「隱私權與安全性」>「輔助使用」開啟 OpenGlide
    请在“系统设置”>“隐私与安全性”>“辅助功能”中开启 OpenGlide

    I cannot read the screen. Turn on OpenGlide in System Settings, Privacy & Security, Accessibility
    我讀不到螢幕。請在「系統設定」>「隱私權與安全性」>「輔助使用」開啟 OpenGlide
    我读不到屏幕。请在“系统设置”>“隐私与安全性”>“辅助功能”中开启 OpenGlide

    I can't see your screen yet. Allow OpenGlide under Screen & System Audio Recording, then reopen it
    我還看不到你的螢幕。請在「螢幕與系統錄音」允許 OpenGlide，然後重新打開它
    我还看不到你的屏幕。请在“录屏与系统录音”中允许 OpenGlide，然后重新打开它

    opening {}
    正在打開 {}
    正在打开 {}

    opened {}
    打開了 {}
    打开了 {}

    Stopped: I did not hear the end
    已停止：我沒聽到最後的話
    已停止：我没听到最后的话

    Waiting for you to finish
    等你說完
    等你说完

    Already did: {}. You said: {}
    已做了：{}。你說的是：{}
    已做了：{}。你说的是：{}

    Eye tracking is on. It is about {}% of the screen width off, and learns from your clicks.
    眼球追蹤已開啟。誤差約為螢幕闊度的 {}%，會從你的點按中學習。
    眼动追踪已开启。误差约为屏幕宽度的 {}%，会从你的点击中学习。

    Stopped listening
    已停止聆聽
    已停止聆听

    Starting hands-free
    正在開始持續聆聽
    正在开始持续聆听

    The speech model did not start. Quit and reopen OpenGlide.
    語音模型沒有啟動。請結束並重新打開 OpenGlide。
    语音模型没有启动。请退出并重新打开 OpenGlide。

    Listening. Start with "OpenGlide".
    聆聽中。請先說「OpenGlide」。
    聆听中。请先说“OpenGlide”。

    Listening. Just talk, no key needed.
    聆聽中。直接說話，不用按鍵。
    聆听中。直接说话，不用按键。

    Yes?
    請說
    请说

    Stopped
    已停止
    已停止

    Paste the API key for this server first.
    請先貼上這個伺服器的 API 金鑰。
    请先粘贴这个服务器的 API 密钥。

    Wait until the running request is done.
    請等正在執行的指令完成。
    请等正在执行的指令完成。

    Only you can stop or change a running request.
    只有你可以停止或更改正在執行的指令。
    只有你可以停止或更改正在执行的指令。

    {} holds passwords, so OpenGlide does not read it out.
    {} 內有密碼，所以 OpenGlide 不會讀出來。
    {} 中有密码，所以 OpenGlide 不会读出来。

    From your phone: {}
    來自你的手機：{}
    来自你的手机：{}

    Three orders are running. Send /stop, or try again when one is done.
    有三個指令正在執行。請傳送 /stop，或等其中一個完成後再試。
    有三个指令正在执行。请发送 /stop，或等其中一个完成后再试。

    Already on it
    已經在做了
    已经在做了

    Next: {}
    下一個：{}
    下一个：{}

    {} did not take the keyboard. {} has it, so I pressed nothing.
    {} 沒有取得鍵盤，目前由 {} 使用，所以我沒有按任何鍵。
    {} 没有取得键盘，目前由 {} 使用，所以我没有按任何键。

    {} did not take the keyboard. I pressed nothing.
    {} 沒有取得鍵盤，所以我沒有按任何鍵。
    {} 没有取得键盘，所以我没有按任何键。

    Waiting for {}
    正在等 {}
    正在等 {}

    {} is closed.
    {} 已關閉。
    {} 已关闭。

    The window I was using in {} is gone.
    我在 {} 使用的視窗已經不見了。
    我在 {} 中使用的窗口已经不见了。

    I could not bring {} back to the front.
    我無法把 {} 移回最前方。
    我无法把 {} 移回最前面。

    After that: {}
    之後：{}
    之后：{}

    Not done: the request before it failed.
    沒有執行：之前的指令失敗了。
    没有执行：之前的指令失败了。

    The other requests moved the pointer. Point and say it again when they are done.
    其他指令移動了游標。請等它們完成後，再指著目標說一次。
    其他指令移动了指针。请等它们完成后，再指着目标说一次。

    No app in front.
    最前方沒有 App。
    最前面没有 App。

    Looking for {}
    正在找 {}
    正在找 {}

    Found {}
    找到 {}
    找到 {}

    Another app came to the front, so I stopped scrolling.
    另一個 App 移到了最前方，所以我停止捲動。
    另一个 App 移到了最前面，所以我停止滚动。

    I scrolled to the {} and did not see {}.
    我捲動到{}，但沒看到 {}。
    我滚动到{}，但没看到 {}。

    I scrolled a long way and did not see {}.
    我捲動了很長一段，但沒看到 {}。
    我滚动了很长一段，但没看到 {}。

    end
    底部
    底部

    top
    頂部
    顶部

    Scrolling. Say faster, slower or stop.
    捲動中。可以說「快一點」、「慢一點」或「停」。
    滚动中。可以说“快一点”、“慢一点”或“停”。

    That is the end.
    已經到底了。
    已经到底了。

    scrolled to the end
    捲動到底
    滚动到底

    Working on a request
    正在執行指令
    正在执行指令

    I was not getting any further, so I stopped.
    沒有進展，所以我停止了。
    没有进展，所以我停止了。

    Trying another way
    正在嘗試其他方法
    正在尝试其他方法

    That took over 20 minutes, so I stopped.
    已超過 20 分鐘，所以我停止了。
    已超过 20 分钟，所以我停止了。

    Claude refused, asking {}
    Claude 拒絕了，改問 {}
    Claude 拒绝了，改问 {}

    I got a plan I could not read, so I stopped.
    我收到無法理解的計劃，所以停止了。
    我收到无法理解的计划，所以停止了。

    I clicked “{}”, but nothing opened.
    我按了「{}」，但沒有打開任何東西。
    我点了“{}”，但没有打开任何东西。

    Checking that nothing is left
    正在檢查有沒有遺漏
    正在检查有没有遗漏

    That one is too hard for now.
    這個指令目前太難了。
    这个指令目前太难了。

    Thinking harder
    正在深入思考
    正在深入思考

    Step {#}: {}
    第 {} 步：{}
    第 {} 步：{}

    The plan broke off part way, so I stopped. Check the screen.
    計劃中途中斷，所以我停止了。請檢查螢幕。
    计划中途中断，所以我停止了。请检查屏幕。

    Looking at the screen
    正在看螢幕
    正在看屏幕

    I ran out of tries, so I stopped.
    嘗試次數已用完，所以我停止了。
    尝试次数已用完，所以我停止了。

    Heard, not done: “{}”
    聽到，但沒有執行：「{}」
    听到，但没有执行：“{}”

    Heard, not done: “{}”. Say “OpenGlide” first to make sure.
    聽到，但沒有執行：「{}」。先說「OpenGlide」便能確保執行。
    听到，但没有执行：“{}”。先说“OpenGlide”就能确保执行。

    I did not click “{}” for a voice request. Say the text itself.
    語音指令不會按「{}」。請直接說出上面的文字。
    语音指令不会点击“{}”。请直接说出上面的文字。

    I did not type or click in {}, because you did not name it. Say its name if you want that.
    我沒有在 {} 輸入或點按，因為你沒有提到它。如有需要，請說出它的名稱。
    我没有在 {} 中输入或点击，因为你没有提到它。如有需要，请说出它的名称。

    Waiting for your yes
    等你同意
    等你同意

    Not done. You did not confirm.
    沒有執行。你沒有確認。
    没有执行。你没有确认。

    No app found for that address.
    找不到能打開這個位址的 App。
    未找到能打开这个地址的 App。

    That control is not on the list.
    這個控制項不在列表上。
    这个控件不在列表中。

    Another app covers that place. Bring its window to the front first.
    另一個 App 擋住了那個位置。請先把目標視窗移到最前方。
    另一个 App 挡住了那个位置。请先把目标窗口移到最前面。

    Click into a text field first.
    請先點一下文字欄位。
    请先点一下输入框。

    I did not type {}, because you did not say it.
    我沒有輸入 {}，因為你沒有說過。
    我没有输入 {}，因为你没有说过。

    I did not press {} for a voice request. Say the text itself.
    語音指令不會按 {}。請直接說出文字。
    语音指令不会按 {}。请直接说出文字。

    Notification Center is not running.
    「通知中心」沒有執行。
    “通知中心”没有运行。

    Notification Center is empty or did not open.
    「通知中心」是空的，或沒有打開。
    “通知中心”是空的，或没有打开。

    I can't find an app called {}.
    我找不到名為 {} 的 App。
    我找不到名为 {} 的 App。

    {} is gone.
    {} 已經不見了。
    {} 已经不见了。

    I only open addresses you say. Use web google with their words.
    我只會打開你說過的位址。
    我只会打开你说过的地址。

    I only open addresses you say.
    我只會打開你說過的位址。
    我只会打开你说过的地址。

    I did not open {}, because you did not say it.
    我沒有打開 {}，因為你沒有說過。
    我没有打开 {}，因为你没有说过。

    I did not search for that, because you did not say it.
    我沒有搜尋這個，因為你沒有說過。
    我没有搜索这个，因为你没有说过。

    I can't open that site.
    我不能打開這個網站。
    我不能打开这个网站。

    The app in front changed.
    最前方的 App 已改變。
    最前面的 App 已改变。

    “{}” is covered by something.
    「{}」被其他東西擋住了。
    “{}”被其他东西挡住了。

    Another app covers that control.
    另一個 App 擋住了這個控制項。
    另一个 App 挡住了这个控件。

    That control is gone.
    這個控制項已經不見了。
    这个控件已经不见了。

    I never type into password fields.
    我不會在密碼欄位輸入。
    我不会在密码栏中输入。

    That text is a dangerous shell command.
    這段文字是危險的指令行命令。
    这段文字是危险的命令行命令。

    That is too much text to check for this app.
    文字太多，無法為這個 App 檢查。
    文字太多，无法为这个 App 检查。

    I only type one plain line at a time in this app.
    在這個 App 中，我每次只輸入一行純文字。
    在这个 App 中，我每次只输入一行纯文本。

    Click a {} with no name?
    要按一個沒有名稱的 {} 嗎？
    要点击一个没有名称的 {} 吗？

    Click “{}”?
    要按「{}」嗎？
    要点击“{}”吗？

    Click “{}”? Only the AI can name it, from the picture.
    要按「{}」嗎？這個名稱只是 AI 從圖片中看到的。
    要点击“{}”吗？这个名称只是 AI 从图片中看到的。

    Type this here? {}
    要在這裡輸入嗎？{}
    要在这里输入吗？{}

    Type several lines? Line breaks can send a message.
    要輸入多行文字嗎？換行可能會送出訊息。
    要输入多行文字吗？换行可能会发送消息。

    Paste here? It can run or send something.
    要在這裡貼上嗎？可能會執行或送出內容。
    要在这里粘贴吗？可能会运行或发送内容。

    Press Return? It can send or submit.
    要按 Return 嗎？可能會送出或提交。
    要按 Return 吗？可能会发送或提交。

    Press {}?
    要按 {} 嗎？
    要按 {} 吗？

    Open {}?
    要打開 {} 嗎？
    要打开 {} 吗？

    Open {}? You did not name it.
    要打開 {} 嗎？你沒有提到它。
    要打开 {} 吗？你没有提到它。

    Search {} for “{}”?
    要在 {} 搜尋「{}」嗎？
    要在 {} 搜索“{}”吗？

    To {}: “{}”
    傳給 {}：「{}」
    发给 {}：“{}”

    To {}
    傳給 {}
    发给 {}

    Hands-free paused: another app is using the microphone
    持續聆聽已暫停：另一個 App 正在使用麥克風
    持续聆听已暂停：另一个 App 正在使用麦克风

    Ask before risky steps
    有風險的步驟先問我
    有风险的步骤先问我

    Only listen after "OpenGlide"
    說「OpenGlide」後才聆聽
    说“OpenGlide”后才聆听

    Settings…
    設定…
    设置…

    Close Window
    關閉視窗
    关闭窗口

    Edit
    編輯
    编辑

    Cut
    剪下
    剪切

    Select All
    全選
    全选

    Any click or key press stops it
    點一下或按任何鍵便會停止
    点击或按任意键即可停止

    Show OpenGlide
    顯示 OpenGlide
    显示 OpenGlide

    Accessibility Settings…
    輔助使用設定…
    辅助功能设置…

    Click to start or stop listening. Right-click for the menu.
    按一下開始或停止聆聽。按右鍵打開選單。
    点击开始或停止聆听。右键点击打开菜单。

    OpenGlide, listening
    OpenGlide，聆聽中
    OpenGlide，聆听中

    OpenGlide, working
    OpenGlide，工作中
    OpenGlide，工作中

    OpenGlide, hands-free
    OpenGlide，持續聆聽
    OpenGlide，持续聆听

    OpenGlide asks: {}
    OpenGlide 問：{}
    OpenGlide 问：{}

    Enable Camera for OpenGlide under Privacy & Security.
    請在「隱私權與安全性」為 OpenGlide 開啟相機。
    请在“隐私与安全性”中为 OpenGlide 开启摄像头。

    No camera found.
    找不到相機。
    未找到摄像头。

    The camera is not available.
    相機無法使用。
    摄像头无法使用。

    Look at the dot
    看著圓點
    看着圆点

    No screen found.
    找不到螢幕。
    未找到屏幕。

    I can't see your face. Check the camera and the light.
    我看不到你的臉。請檢查相機和光線。
    我看不到你的脸。请检查摄像头和光线。

    Now keep looking at the dot while you slowly turn and nod your head
    現在繼續看著圓點，同時慢慢轉頭和點頭
    现在继续看着圆点，同时慢慢转头和点头

    Eye tracking setup stopped.
    眼球追蹤設定已停止。
    眼动追踪设置已停止。

    I could not see your eyes well enough. Try with more light.
    我看不清你的眼睛。請在較亮的地方再試。
    我看不清你的眼睛。请在更亮的地方再试。

    That was too rough to use. Sit closer, add light, and try again.
    結果太不準確，無法使用。請坐近一點、增加光線，再試一次。
    结果太不准确，无法使用。请坐近一点、增加光线，再试一次。

    macOS does not allow pictures yet. The owner must switch on OpenGlide under Screen & System Audio Recording in System Settings, then reopen it.
    macOS 還不允許擷取畫面。請在「系統設定」的「螢幕與系統錄音」開啟 OpenGlide，然後重新打開它。
    macOS 还不允许截取画面。请在“系统设置”的“录屏与系统录音”中开启 OpenGlide，然后重新打开它。

    There is no screen to look at.
    沒有螢幕可看。
    没有屏幕可看。

    Looking at pictures needs macOS 14 or later. Names still work.
    查看畫面需要 macOS 14 或以上版本。名稱仍可使用。
    查看画面需要 macOS 14 或更高版本。名称仍可使用。

    There is no window to look at.
    沒有視窗可看。
    没有窗口可看。

    I never take pictures of password apps.
    我不會擷取密碼 App 的畫面。
    我不会截取密码 App 的画面。

    That window is not on a screen.
    這個視窗不在螢幕上。
    这个窗口不在屏幕上。

    macOS refused the input event.
    macOS 拒絕了輸入動作。
    macOS 拒绝了输入操作。

    Unknown key.
    不明的按鍵。
    未知的按键。

    macOS refused the key.
    macOS 拒絕了這個按鍵。
    macOS 拒绝了这个按键。

    The volume of these speakers cannot be set from the Mac.
    這些喇叭的音量不能從 Mac 調校。
    这些扬声器的音量不能从 Mac 调节。

    turned the volume up
    調高了音量
    调高了音量

    turned the volume down
    調低了音量
    调低了音量

    muted the sound
    已靜音
    已静音

    switched the sound on
    已開啟聲音
    已开启声音

    something already plays
    已經在播放
    已经在播放

    nothing was playing
    沒有正在播放的內容
    没有正在播放的内容

    started the music
    開始播放音樂
    开始播放音乐

    paused the music
    暫停了音樂
    暂停了音乐

    went to the next song
    跳到下一首歌
    跳到下一首歌

    went to the previous song
    回到上一首歌
    回到上一首歌

    made the screen brighter
    調亮了螢幕
    调亮了屏幕

    made the screen darker
    調暗了螢幕
    调暗了屏幕

    set the volume to {}%
    把音量設為 {}%
    把音量设为 {}%

    started after {#} s
    {} 秒後開始
    {} 秒后开始

    hearing the end {#} s
    聽完最後的話 {} 秒
    听完最后的话 {} 秒

    AI {#} s
    AI {} 秒
    AI {} 秒

    steps at {#} s
    各步驟在 {} 秒
    各步骤在 {} 秒

    all done after {#} s
    {} 秒後全部完成
    {} 秒后全部完成

    {#} s
    {} 秒
    {} 秒

    {#} steps, last: {}
    共 {} 步，最後：{}
    共 {} 步，最后：{}

    Left alone. It sounded like talk, not an order.
    沒有理會。聽起來像聊天，不像指令。
    没有理会。听起来像聊天，不像指令。

    You went on talking, so it became part of the next order.
    你繼續說話，所以它併入了下一個指令。
    你继续说话，所以它并入了下一个指令。

    Stopped for your next order.
    為了你的下一個指令而停止。
    为了你的下一个指令而停止。

    Stopped because you used the mouse or keyboard.
    因為你使用了滑鼠或鍵盤而停止。
    因为你使用了鼠标或键盘而停止。

    Stopped by you.
    由你停止。
    由你停止。

    Before that: {}
    在此之前：{}
    在此之前：{}

    clicked “{}”
    按了「{}」
    点击了“{}”

    clicked “{}” in the picture
    按了圖片中的「{}」
    点击了图片中的“{}”

    clicked {} “{}”
    按了「{2}」
    点击了“{2}”

    pressed {}
    按了 {}
    按了 {}

    typed {#} characters
    輸入了 {} 個字
    输入了 {} 个字

    searched {}
    搜尋了 {}
    搜索了 {}

    scrolled {}
    捲動了 {}
    滚动了 {}

    closed Notification Center
    關閉了「通知中心」
    关闭了“通知中心”

    opened Notification Center
    打開了「通知中心」
    打开了“通知中心”

    clicked {} "{}"
    按了「{2}」
    点击了“{2}”

    clicked "{}" in the picture
    按了圖片中的「{}」
    点击了图片中的“{}”

    found "{}"
    找到「{}」
    找到“{}”

    brought the "{}" window to the front
    把「{}」視窗移到最前方
    把“{}”窗口移到最前面

    down {#}
    向下 {} 行
    向下 {} 行

    up {#}
    向上 {} 行
    向上 {} 行

    Write what your Mac should do, such as “open Safari and search for ramen” or 打開備忘錄.
    寫出你想 Mac 做的事，例如「打開 Safari，搜尋拉麵」或「打開備忘錄」。
    写出你想让 Mac 做的事，例如“打开 Safari，搜索拉面”或“打开备忘录”。

    /screen sends a picture of the screen
    /screen 傳送螢幕圖片
    /screen 发送屏幕图片

    /status says what is running
    /status 查看正在執行什麼
    /status 查看正在执行什么

    /stop stops everything
    /stop 停止所有工作
    /stop 停止所有任务

    OpenGlide: setting up Claude Code
    OpenGlide：正在設定 Claude Code
    OpenGlide：正在设置 Claude Code

    OpenGlide: setting up Codex for your ChatGPT plan
    OpenGlide：正在為你的 ChatGPT 方案設定 Codex
    OpenGlide：正在为你的 ChatGPT 订阅设置 Codex

    Done. Go back to OpenGlide. You can close this window.
    完成。請返回 OpenGlide。你可以關閉這個視窗。
    完成。请返回 OpenGlide。你可以关闭这个窗口。

    Install Homebrew from https://brew.sh first, then press Set up again.
    請先從 https://brew.sh 安裝 Homebrew，然後再按一次「設定」。
    请先从 https://brew.sh 安装 Homebrew，然后再点一次“设置”。

    OpenGlide: setting up a free AI model that runs on this Mac
    OpenGlide：正在設定在這部 Mac 上執行的免費 AI 模型
    OpenGlide：正在设置在这台 Mac 上运行的免费 AI 模型

    This downloads Ollama and the model {}, several GB in all.
    會下載 Ollama 和模型 {}，合共數 GB。
    会下载 Ollama 和模型 {}，共数 GB。

    Ollama did not install. Get it from https://ollama.com/download, open it once, then press Set Up again.
    Ollama 沒有安裝成功。請從 https://ollama.com/download 下載並打開一次，然後再按「設定」。
    Ollama 没有安装成功。请从 https://ollama.com/download 下载并打开一次，然后再点“设置”。

    Ollama did not start. Open the Ollama app, then press Set Up again.
    Ollama 沒有啟動。請打開 Ollama App，然後再按「設定」。
    Ollama 没有启动。请打开 Ollama App，然后再点“设置”。

    The model did not download. Check your internet connection and free disk space, then press Set Up again.
    模型沒有下載成功。請檢查網絡連線和磁碟空間，然後再按「設定」。
    模型没有下载成功。请检查网络连接和磁盘空间，然后再点“设置”。

    Updating OpenGlide from {}
    正在從 {} 更新 OpenGlide
    正在从 {} 更新 OpenGlide

    OpenGlide is up to date. You can close this window.
    OpenGlide 已是最新版本。你可以關閉這個視窗。
    OpenGlide 已是最新版本。你可以关闭这个窗口。

    The update did not finish. The releases page has the steps.
    更新沒有完成。發佈頁面有操作步驟。
    更新没有完成。发布页面有操作步骤。

    English
    English
    English

    繁體中文
    繁體中文
    繁體中文

    简体中文
    简体中文
    简体中文

    Language, menu bar, updates, privacy and permissions.
    語言、選單列、更新、私隱和權限。
    语言、菜单栏、更新、隐私和权限。

    About {#} GB.
    約 {} GB。
    约 {} GB。

    Orders that need no AI keep working.
    不需要 AI 的指令仍可使用。
    不需要 AI 的指令仍可使用。

    OpenGlide asks Claude fewer questions ahead of time until then.
    在此之前，OpenGlide 會減少預先詢問 Claude 的次數。
    在此之前，OpenGlide 会减少提前询问 Claude 的次数。

    Slower
    較慢
    较慢

    Normal
    正常
    正常

    Faster
    較快
    较快

    Hands-free
    持續聆聽
    持续聆听
    """#
}
