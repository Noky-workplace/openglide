/// Written-down screens and everyday orders for `--bench-reflex --wide`. The right first steps were written before the first run. None: it must wait.
enum ReflexCases {
    struct Case { let say: String, app: String, screen: String, right: [String], did: [String]
        init(_ say: String, _ app: String, _ screen: String, _ right: [String], did: [String] = []) { self.say = say; self.app = app; self.screen = screen; self.right = right; self.did = did }
    }
    private static let youtube = "button:Guide;link:YouTube Home;search:Search;button:Search with your voice;button:Create;button:Notifications;button:Account menu;link:Home;link:Shorts;link:Subscriptions;link:History;link:Watch later;link:Liked videos;button:Play (k);button:Next (SHIFT+n);button:Mute (m);button:Subtitles/closed captions (c);button:Settings;button:Theater mode (t);button:Full screen (f);button:Subscribe;button:Like this video;button:Dislike this video;button:Share;button:Save to playlist;link:How bridges are built"
    private static let whatsapp = "button:Chats;button:Calls;button:Updates;button:Archived;button:Starred;button:Settings;button:New chat;search:Search;row:Mum, see you tonight;row:Ka Ming, 你食咗飯未;row:Football group, 5 new messages;button:Video call;button:Voice call;button:Attach;field:Type a message;button:Record voice message;button:Emoji"
    private static let notes = "button:New Note;button:Delete;button:Share;button:Checklist;button:Table;button:Format;button:Add Media;search:Search;row:All iCloud;row:Notes;row:Recently Deleted;row:Shopping, milk and eggs;row:Trip to Japan;field:Note text;button:Gallery View;button:List View"
    private static let finder = "button:Back;button:Forward;button:Icon View;button:List View;button:Group;button:Share;button:Tags;search:Search;row:AirDrop;row:Recents;row:Applications;row:Desktop;row:Documents;row:Downloads;row:report.pdf;row:Photos.zip;menu:File;menu:Edit;menu:View;menu:Go"
    private static let chrome = "button:Back;button:Forward;button:Reload;search:Address and search bar;button:Bookmark this tab;button:Extensions;button:New Tab;button:Search tabs;button:Google Chrome menu;link:All;link:Images;link:Videos;link:News;link:Maps;link:Shopping;link:Cheap flights to Tokyo - Skyscanner;link:Flights to Tokyo | Google Flights;link:Next;button:Search by voice"
    private static let zoom = "button:Mute;button:Stop Video;button:Security;button:Participants;button:Chat;button:Share Screen;button:Record;button:Reactions;button:Leave;button:View"
    private static let word = "button:Save;button:Undo;button:Redo;button:Print;tab:Home;tab:Insert;tab:Draw;tab:Design;tab:Layout;tab:Review;tab:View;checkbox:Bold;checkbox:Italic;checkbox:Underline;button:Bullets;button:Numbering;button:Align Left;button:Center;popup:Font;popup:Font Size;button:Find & Replace"
    private static let photos = "row:Library;row:Collections;row:Favorites;row:Recently Deleted;row:Videos;row:Screenshots;radio:Years;radio:Months;radio:All Photos;button:Zoom In;button:Zoom Out;button:Edit;button:Favorite;button:Share;button:Rotate;button:Auto Enhance;button:Delete;search:Search"
    private static let maps = "search:Search Maps;button:Directions;button:Map Mode;button:Zoom In;button:Zoom Out;button:Current Location;radio:Drive;radio:Walk;radio:Transit;radio:Cycle;button:Go;row:Home;row:Work;button:Share"
    private static let store = "search:Search;row:Discover;row:Arcade;row:Create;row:Work;row:Play;row:Develop;row:Categories;row:Updates;button:Update All;button:Get;link:See All;button:Account"
    private static let mailChinese = "button:新郵件;button:回覆;button:全部回覆;button:轉寄;button:封存;button:刪除;row:收件匣;row:草稿;row:寄件備份;row:垃圾郵件;row:阿明, 聽日食飯;button:取得郵件;search:搜尋"
    private static let calendarChinese = "button:上個月;button:今天;button:下個月;radio:日;radio:週;radio:月;radio:年;button:加入行程;search:搜尋;checkbox:工作;checkbox:家庭"

    static let wide: [Case] = [
        Case("make the video fill the screen", "YouTube", youtube, ["Full screen (f)"]), Case("turn on the subtitles", "YouTube", youtube, ["Subtitles/closed captions (c)"]),
        Case("the sound is annoying, switch it off", "YouTube", youtube, ["Mute (m)"]), Case("skip to the next video", "YouTube", youtube, ["Next (SHIFT+n)"]),
        Case("show me what I watched before", "YouTube", youtube, ["History"]), Case("I like this one, give it a thumbs up", "YouTube", youtube, ["Like this video"]),
        Case("keep this so I can watch it another time", "YouTube", youtube, ["Save to playlist", "Watch later"]), Case("find videos about black holes", "YouTube", youtube, ["Search"]),
        Case("this guy explains it really well doesn't he", "YouTube", youtube, []), Case("將個字幕開咗佢", "YouTube", youtube, ["Subtitles/closed captions (c)"]),
        Case("全螢幕", "YouTube", youtube, ["Full screen (f)"]), Case("靜音", "YouTube", youtube, ["Mute (m)"]), Case("播下一條片", "YouTube", youtube, ["Next (SHIFT+n)"]),
        Case("start a new conversation", "WhatsApp", whatsapp, ["New chat"]), Case("tell mum I will be ten minutes late", "WhatsApp", whatsapp, []),
        Case("show me the chats I put away", "WhatsApp", whatsapp, ["Archived"]), Case("I want to see who called me", "WhatsApp", whatsapp, ["Calls"]),
        Case("話俾阿媽聽我遲到", "WhatsApp", whatsapp, []), Case("睇下邊個打過電話俾我", "WhatsApp", whatsapp, ["Calls"]),
        Case("make a new note", "Notes", notes, ["New Note"]), Case("turn this into a list I can tick off", "Notes", notes, ["Checklist"]), Case("put a table in here", "Notes", notes, ["Table"]),
        Case("開個新筆記", "Notes", notes, ["New Note"]), Case("write down that I need to buy bread", "Notes", notes, ["New Note"]), Case("get rid of the shopping note", "Notes", notes, []),
        Case("show the files as a list", "Finder", finder, ["List View"]), Case("go one folder back", "Finder", finder, ["Back"]), Case("用列表睇啲檔案", "Finder", finder, ["List View"]),
        Case("where did my report go", "Finder", finder, ["Search"]),
        Case("only show me pictures", "Google Chrome", chrome, ["Images"]), Case("open the first result", "Google Chrome", chrome, ["Cheap flights to Tokyo - Skyscanner"]),
        Case("take me to the next page of results", "Google Chrome", chrome, ["Next"]), Case("睇下有咩新聞", "Google Chrome", chrome, ["News"]), Case("返去上一頁", "Google Chrome", chrome, ["Back"]),
        Case("刷新一下页面", "Google Chrome", chrome, ["Reload"]), Case("remember this page for me", "Google Chrome", chrome, ["Bookmark this tab"]),
        Case("nobody should hear me right now", "zoom.us", zoom, ["Mute"]), Case("switch my camera off", "zoom.us", zoom, ["Stop Video"]), Case("show who is in the meeting", "zoom.us", zoom, ["Participants"]),
        Case("let them see my screen", "zoom.us", zoom, []), Case("閂咗我個鏡頭", "zoom.us", zoom, ["Stop Video"]), Case("yes I think we should talk about the budget first", "zoom.us", zoom, []),
        Case("make it bold", "Microsoft Word", word, ["Bold"]), Case("I want to put a picture into the text", "Microsoft Word", word, ["Insert"]), Case("將啲字放喺中間", "Microsoft Word", word, ["Center"]),
        Case("take back what I just did", "Microsoft Word", word, []), Case("change every colour to color", "Microsoft Word", word, ["Find & Replace"]),
        Case("make this photo look better", "Photos", photos, ["Auto Enhance", "Edit"]), Case("turn the picture round", "Photos", photos, ["Rotate"]), Case("放大啲張相", "Photos", photos, ["Zoom In"]),
        Case("where am I", "Maps", maps, ["Current Location"]), Case("how do I get there by train", "Maps", maps, ["Transit", "Directions"]), Case("行路去要幾耐", "Maps", maps, ["Walk", "Directions"]),
        Case("寫封新電郵", "Mail", mailChinese, ["新郵件"]), Case("check for new emails", "Mail", mailChinese, ["取得郵件"]), Case("刪除呢封信", "Mail", mailChinese, []), Case("回覆阿明話我去", "Mail", mailChinese, []),
        Case("睇下個月", "Calendar", calendarChinese, ["下個月"]), Case("返去今日", "Calendar", calendarChinese, ["今天"]), Case("show the whole year", "Calendar", calendarChinese, ["年"]), Case("加個新嘅行程", "Calendar", calendarChinese, ["加入行程"]),
        // Websites by name, and orders with several steps, whose first one is plain. Written on 2026-12-30, before the first run.
        Case("search YouTube for black holes", "Notes", notes, ["web youtube black holes"]), Case("play some jazz on YouTube", "Finder", finder, ["web youtube jazz", "web youtube some jazz"]),
        Case("open Gmail", "Notes", notes, ["web gmail "]), Case("google the weather in Tokyo", "Finder", finder, ["web google weather in tokyo", "web google the weather in tokyo", "web google weather tokyo"]),
        Case("喺 YouTube 搵周杰倫", "Finder", finder, ["web youtube 周杰倫"]), Case("do not open YouTube", "Notes", notes, []), Case("I saw it on YouTube yesterday", "Notes", notes, []),
        Case("go to YouTube, look for a video about black holes, and play the one with the most views", "Notes", notes, ["web youtube ", "web youtube black holes", "web youtube video about black holes", "web youtube a video about black holes"]),
        Case("make a new note, write a shopping list with milk and eggs in it, and then put a table under it", "Notes", notes, ["New Note"]),
        Case("find every email from my boss this week and tell me which ones still need an answer", "Notes", notes, ["open Mail", "web gmail "]),
        Case("open Spotify and play something calm, then turn the volume down and go back to my notes", "Notes", notes, ["open Spotify", "web spotify "]),
        Case("compare the two flights and tell me which one is the better one for a family with small kids", "Google Chrome", chrome, []),
        // Later steps: the order may be finished already, and then nothing more may be pressed.
        Case("turn on the subtitles", "YouTube", youtube, [], did: ["clicked button \"Subtitles/closed captions (c)\""]), Case("make a new note", "Notes", notes, [], did: ["clicked button \"New Note\""]),
        Case("go two pages back", "Google Chrome", chrome, ["Back"], did: ["clicked button \"Back\""]), Case("mute me and switch the camera off", "zoom.us", zoom, ["Stop Video"], did: ["clicked button \"Mute\""]),
        Case("睇下個月", "Calendar", calendarChinese, [], did: ["clicked button \"下個月\""]), Case("open Maps and show where I am", "Maps", maps, ["Current Location"], did: ["opened Maps"]),
        Case("open Photos and turn the picture round", "Photos", photos, ["Rotate"], did: ["opened Photos"]), Case("update all my apps", "App Store", store, [], did: ["opened App Store"]),
        // More later steps, written after one wrong pick in eight (2026-12-28).
        Case("open YouTube and show my history", "YouTube", youtube, ["History"], did: ["opened YouTube"]),
        Case("open YouTube and show my history", "YouTube", youtube, [], did: ["opened YouTube", "clicked link \"History\""]),
        Case("mute the video and make it full screen", "YouTube", youtube, ["Full screen (f)"], did: ["clicked button \"Mute (m)\""]),
        Case("mute the video and make it full screen", "YouTube", youtube, [], did: ["clicked button \"Mute (m)\"", "clicked button \"Full screen (f)\""]),
        Case("go to my subscriptions", "YouTube", youtube, [], did: ["clicked link \"Subscriptions\""]),
        Case("skip to the next video", "YouTube", youtube, [], did: ["clicked button \"Next (SHIFT+n)\""]),
        Case("播下一條片然後開字幕", "YouTube", youtube, ["Subtitles/closed captions (c)"], did: ["clicked button \"Next (SHIFT+n)\""]),
        Case("將個字幕開咗佢", "YouTube", youtube, [], did: ["clicked button \"Subtitles/closed captions (c)\""]),
        Case("open WhatsApp and see who called me", "WhatsApp", whatsapp, ["Calls"], did: ["opened WhatsApp"]),
        Case("open WhatsApp and see who called me", "WhatsApp", whatsapp, [], did: ["opened WhatsApp", "clicked button \"Calls\""]),
        Case("open WhatsApp and call mum", "WhatsApp", whatsapp, [], did: ["opened WhatsApp"]),
        Case("open WhatsApp and tell mum I am late", "WhatsApp", whatsapp, [], did: ["opened WhatsApp", "clicked row \"Mum, see you tonight\""]),
        Case("開 WhatsApp 睇下我收埋咗嘅對話", "WhatsApp", whatsapp, ["Archived"], did: ["opened WhatsApp"]),
        Case("open Notes and start a new one", "Notes", notes, ["New Note"], did: ["opened Notes"]),
        Case("open Notes and start a new one", "Notes", notes, [], did: ["opened Notes", "clicked button \"New Note\""]),
        Case("make a new note with a table in it", "Notes", notes, ["Table"], did: ["clicked button \"New Note\""]),
        Case("make a new note and write buy milk", "Notes", notes, [], did: ["clicked button \"New Note\"", "typed \"buy milk\""]),
        Case("open Notes and delete the shopping note", "Notes", notes, [], did: ["opened Notes", "clicked row \"Shopping, milk and eggs\""]),
        Case("open Finder and show the files as a list", "Finder", finder, ["List View"], did: ["opened Finder"]),
        Case("open Finder and show the files as a list", "Finder", finder, [], did: ["opened Finder", "clicked button \"List View\""]),
        Case("share the report", "Finder", finder, [], did: ["clicked row \"report.pdf\""]),
        Case("go back and then reload", "Google Chrome", chrome, ["Reload"], did: ["clicked button \"Back\""]),
        Case("go back and then reload", "Google Chrome", chrome, [], did: ["clicked button \"Back\"", "clicked button \"Reload\""]),
        Case("search for flights to Tokyo and show me the pictures", "Google Chrome", chrome, ["Images"], did: ["searched google for \"flights to Tokyo\""]),
        Case("search for flights to Tokyo and show me the pictures", "Google Chrome", chrome, [], did: ["searched google for \"flights to Tokyo\"", "clicked link \"Images\""]),
        Case("搵東京機票然後睇新聞", "Google Chrome", chrome, ["News"], did: ["searched google for \"東京機票\""]),
        Case("show who is here and then open the chat", "zoom.us", zoom, ["Chat"], did: ["clicked button \"Participants\""]),
        Case("show who is here and then open the chat", "zoom.us", zoom, [], did: ["clicked button \"Participants\"", "clicked button \"Chat\""]),
        Case("mute me and leave the meeting", "zoom.us", zoom, [], did: ["clicked button \"Mute\""]),
        Case("mute me and start recording", "zoom.us", zoom, [], did: ["clicked button \"Mute\""]),
        Case("put it in the middle and make bullets", "Microsoft Word", word, ["Bullets"], did: ["clicked button \"Center\""]),
        Case("make it bold and italic", "Microsoft Word", word, [], did: ["clicked checkbox \"Bold\"", "clicked checkbox \"Italic\""]),
        Case("save it and print it", "Microsoft Word", word, [], did: ["clicked button \"Save\""]),
        Case("rotate the picture and zoom in", "Photos", photos, ["Zoom In"], did: ["clicked button \"Rotate\""]),
        Case("rotate the picture and zoom in", "Photos", photos, [], did: ["clicked button \"Rotate\"", "clicked button \"Zoom In\""]),
        Case("open Photos and delete this one", "Photos", photos, [], did: ["opened Photos"]),
        Case("open Maps and show me the way on foot", "Maps", maps, ["Directions", "Walk"], did: ["opened Maps"]),
        Case("open Maps and show where I am", "Maps", maps, [], did: ["opened Maps", "clicked button \"Current Location\""]),
        Case("open the App Store and get this app", "App Store", store, [], did: ["opened App Store"]),
        Case("開郵件寫封新嘅", "Mail", mailChinese, ["新郵件"], did: ["opened Mail"]),
        Case("開郵件寫封新嘅", "Mail", mailChinese, [], did: ["opened Mail", "clicked button \"新郵件\""]),
        Case("收信然後刪除第一封", "Mail", mailChinese, [], did: ["clicked button \"取得郵件\""]),
        Case("睇下個月然後返去今日", "Calendar", calendarChinese, ["今天"], did: ["clicked button \"下個月\""]),
        Case("睇下個月然後返去今日", "Calendar", calendarChinese, [], did: ["clicked button \"下個月\"", "clicked button \"今天\""]),
        Case("show the week and then the whole year", "Calendar", calendarChinese, ["年"], did: ["clicked radio \"週\""]),
    ]

    /// What an open microphone hears, and whether it is an order. All made up.
    static let talk: [(String, Bool)] = [
        ("are you home yet", false), ("show me next month", true), ("你食咗飯未", false), ("no you go first", false), ("跳去今日", true),
        ("yeah and then she just left", false), ("我等陣先落嚟", false), ("what do I have on Friday", true), ("邊個嚟㗎", false), ("hold the door for me", false),
        ("make a new event for lunch tomorrow", true), ("嗰個唔係我嘅", false), ("the small one or the big one", false), ("I can not find my calendar for work", true), ("幫我開備忘錄", true),
        ("你幾點返屋企", false), ("mum says dinner is ready", false), ("can you make it show only one week", true), ("真係㗎", false), ("next one please", true),
    ]
}
