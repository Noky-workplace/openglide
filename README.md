# OpenGlide
**Talk to your Mac or Windows PC and AI clicks, types and scrolls for you.** OpenGlide is a free, open-source alternative to OpenAI's Skydive. It works with free AI models, with the Claude or ChatGPT plan you already have, or with your own API key.

[繁體中文](README.zh-Hant.md) · [Install](#install) · [Choose your AI](#choose-your-ai) · [What leaves your Mac](#what-leaves-your-mac) · [Contribute](CONTRIBUTING.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/home-dark.png">
  <img src="docs/images/home-light.png" width="600" alt="The OpenGlide window: hold right Option and speak, with a list of the last orders it heard">
</picture>

Hold **right Option**, say what you want, let go. Or click **Start Listening**, or the menu bar icon, and just talk.

"Open Notes and write a shopping list." "Where are my AirPods?" "Keep scrolling." "打開備忘錄." "喺YouTube搵周杰倫."

## Why OpenGlide
- **Use the AI you already have:** your Claude or ChatGPT plan, a free Google Gemini key, a model on your own Mac, OpenRouter, DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax, or any server with the OpenAI chat format.
- **Cantonese and Mandarin orders (beta):** plain orders in Chinese, or mixed with English, run without an AI plan. Your Mac can hear Chinese [by itself](#languages) on Apple silicon, with no key.
- **In English and Chinese:** the window, menu and messages come in English, Traditional Chinese and Simplified Chinese. They follow your Mac, or your choice under General > Interface language.
- **Orders from your phone (beta):** write to your own private Telegram bot and your Mac does it. The messages go through Telegram, never through a server of ours.
- **Simple commands use no AI call:** open, scroll, search, volume and [more](#built-in-voice-commands).
- **It sees your screen only as far as you allow:** it reads the names of buttons, fields and rows through macOS Accessibility. With "Look at pictures" on, the AI also gets a picture of the window in front with every request.
- **No tracking:** OpenGlide collects no usage data. Speech becomes text on your Mac, unless you use AI listening or connect a cloud voice model.

OpenGlide is built on [OsmoDive](https://github.com/shreyvaughn/osmodive) by Shrey Vaughn, which did most of the work. See [Credits](#credits).

> **Early version.** It clicks and types for you, and it can make mistakes. Text on a web page could also try to mislead the AI. Keep "Ask before risky steps" on until you trust it, and do not leave it alone with anything important.

## What you need
- macOS 14 or later, on Apple silicon or Intel
- One AI from [the table below](#choose-your-ai). Two of them are free
- For good speech recognition and hands-free, one of these: a free Gemini key for **AI listening**, or NVIDIA Parakeet on this Mac (Apple silicon, about 2.5 GB of disk space). For Cantonese and Mandarin it is SenseVoice instead of Parakeet, a download of about 160 MB plus the packages that run it. Without any of these, OpenGlide uses Apple's speech recognition, which mishears much more

**On a Windows PC:** Windows 10 version 2004 or later, or Windows 11. The Windows version is a beta and does less. This page is about the Mac app; [what works on Windows and how to install it](windows/README.md) has its own page.

## Install
1. Download `OpenGlide.dmg` from the [releases page](https://github.com/Noky-workplace/openglide/releases), open it and drag OpenGlide to Applications.
2. Open it once. macOS says it cannot check the app, because it is not signed with a paid Apple developer certificate.
3. Go to System Settings > Privacy & Security, scroll down and click **Open Anyway**.
4. In the OpenGlide window, follow "Finish setup". **Set Up Free AI** takes you to the free Gemini key.

Then allow what macOS asks for: **Accessibility** (to read controls and click), **Microphone** and **Speech Recognition**. Eye tracking also asks for the camera, and "Look at pictures" for **Screen & System Audio Recording**, both only if you turn them on.

### Build it yourself
You need Xcode with Swift 6.2 or later.
```bash
git clone https://github.com/Noky-workplace/openglide && cd openglide
Support/install
```
A build from source keeps its macOS permissions when you update, because it is always signed with the same certificate made on your Mac.

## Menu bar only
Turn on "Menu bar only" under General to keep OpenGlide out of the Dock. It then starts without a window, and holding the talk key works as usual. "Show OpenGlide" in the menu bar menu, or opening the app again, brings the window and the Dock icon back until you close the window. The window still opens at start while Accessibility is off. The switch is off by default.

## Updating
OpenGlide asks GitHub for the newest release when it starts and once a day. Only that request is made, with nothing about you. When a newer version is out, the window and the menu bar icon show an Update button.

- **Installed from the download:** Update opens the releases page. Download the new version and replace the old one. Without a paid Apple certificate, macOS sees each download as a new app. OpenGlide removes its old, dead Accessibility row by itself and asks again, so switch it on once more after an update. If it is on in the list and OpenGlide still says it is off, press **Turn On** on Home.
- **Built from source:** Update opens Terminal and runs `git pull --ff-only` and `Support/install` in your clone.
- **To switch it off,** turn off "Check for updates", or turn on [private mode](#private-mode).

## Choose your AI
Pick it in the OpenGlide window under "AI Model". On first start OpenGlide checks what is already set up on this Mac and uses it, Claude first, then ChatGPT. A running Ollama or LM Studio is filled in when you pick "Local model". Each choice shows "Ready", "Not signed in" or "Not set up". "Set Up" opens Terminal to install the tool and sign you in, and OpenGlide switches over once you are signed in.

| Choice | What you need | Cost | State |
|---|---|---|---|
| Google Gemini | A key from [Google AI Studio](https://aistudio.google.com/apikey), no card needed | Free within Google's daily limits, see [Free AI](#free-ai) | New in OpenGlide. AI listening has been used with a real key on one Mac (0.4.0 and 0.4.2). Gemini as the main AI is not tested with a real key yet |
| Claude plan | [Claude Code](https://code.claude.com), signed in | Counts toward your plan | Tested. Quick requests use Sonnet 5.5, hard ones Opus 5.6. You can pick Opus 5.6 for everything: it understands more and uses your plan faster. Haiku 5.5 is a choice too, but it is less exact |
| Claude API key (fast) | An Anthropic API key | Billed per token to your Anthropic account, not your plan | Beta, not tested with a real key. Quick requests use Sonnet 5.5, hard ones Opus 5.5. Opus 5.5 for everything and Haiku 5.5, which is less exact, are choices. Talks to Anthropic directly and keeps OpenGlide's rules in Anthropic's prompt cache |
| ChatGPT plan | [Codex CLI](https://github.com/openai/codex), signed in with ChatGPT (`codex login`) | Counts toward your plan | Beta. Pick a recommended model, or one under "Other models" (they work but may be slower). The connection in 0.4.3 is tested only against a stand-in server, not with real GPT answers yet |
| Local model | "Set Up" installs [Ollama](https://ollama.com) and a model. LM Studio works too | Free | Beta. See [Local models](#local-models) |
| API key | Any server with the OpenAI chat format: OpenAI, OpenRouter, DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax and others. "Presets" fills in the address | You pay per request | Beta, not tested with a real account. The Chinese services follow their official documents and have not been tried with a real key yet |

- OpenGlide never reads your Claude or ChatGPT sign-in. It starts the official command line program, which handles that itself. To see if you are signed in it runs `claude auth status` and `codex login status`.
- Codex runs with its shell, apps, web search, MCP servers and every other optional feature switched off. If the shell or another known tool stays on, OpenGlide does not start it.
- API keys are saved in your macOS keychain, one per server. "Get a Key" opens the key page for OpenAI, OpenRouter, Gemini or Anthropic. "Paste" fills the key from your clipboard if it looks like one. "Test" checks it with free calls, such as the model list, never a paid request.
- With a Claude API key, OpenGlide sends one small request when it starts or when you switch to it, so the rules are cached before you speak. That request is billed too, at about 2 cents with Sonnet 5.5 and less with Haiku 5.5. It does not repeat while OpenGlide sits idle.
- Want another model? "Copy Setup Prompt" copies a prompt for Claude Code, Codex or any AI. Paste it there and it walks you through the setup. It tells your AI never to ask for your key: you paste the key into OpenGlide only.
- Your AI provider's terms apply. Check that yours allows this use of your plan.
- A small local model will follow the steps less well than a large one.

## Free AI
| | Google Gemini | Local model |
|---|---|---|
| Cost | Free, no card | Free |
| Limit | About 500 requests a day and 15 a minute with Gemini 3.5 Flash-Lite, in December 2026. One spoken request can use several, because OpenGlide starts plans while you talk. Google changes these limits and shows yours in AI Studio | None |
| Privacy | On the free plan Google may use what you send to improve its products, and people may read it. That includes names and text OpenGlide reads on your screen | Stays on your Mac |
| Quality | Better at longer requests | Less exact, see [Local models](#local-models) |

Hard requests go to Gemini 3.8 Flash, which has a much smaller free allowance. When it is used up, OpenGlide goes back to Flash-Lite.

OpenRouter also has free models: pick "API key", then "OpenRouter, free models" under "Presets". It chooses a different model each time, so results vary, and accounts without credit get about 50 requests a day.

## Voice
By default OpenGlide turns your speech into text on your Mac and speaks its own answers. You can also connect a speech-to-speech model with your own key. Pick it in the OpenGlide window under "Voice", paste the key, then press "Start talking" or double-tap right Option. That model hears you and talks back. It works your Mac only through OpenGlide: it hands each request to OpenGlide, which plans it with your chosen AI and runs it with the same checks and questions as always.

| Choice | What you need | Cost | State |
|---|---|---|---|
| OpenGlide (default) | Nothing more | Free | Tested |
| Gemini Live | A Gemini API key | Google bills you | Beta, not tested with a real account |
| ElevenLabs Agents | An agent with OpenGlide's four tools, see [docs/VOICE.md](docs/VOICE.md) | ElevenLabs bills you | Beta, not tested with a real account |
| OpenAI Realtime | An OpenAI API key | OpenAI bills you | Beta, not tested with a real account |

- While the conversation is on, your voice goes to that company, and so does what OpenGlide reads on screen when the model asks.
- Rules about naming an app, address or window check what you said, as the provider wrote it down. A request that names one you did not say asks first, and questions such as "Send?" always need your click. Each request must come from your latest words.
- The provider hears everything near the microphone, so other audio in the room, such as a video, can be heard as you.
- Holding right Option still uses OpenGlide's own speech. So does hands-free.
- Keys are saved in your macOS keychain.

### Spoken replies
OpenGlide can say its short answers out loud. It is off at first. Under Listening > Spoken replies you choose when (off, in hands-free, or always), the voice, and the speed. Play Sample lets you hear it.

**Ignore music and videos** is off by default. Switch it on under Listening if sound from this Mac sets off hands-free. The macOS filter can make your voice less clear.

**Talk while it works** is off by default. Switch it on and OpenGlide says a short line such as "On it" when a request needs more than 1.5 seconds, and "Still working on it" on long ones. The lines are fixed, so they need no extra AI turn, and the work goes on while it speaks. In hands-free it stays quiet when the microphone has no echo cancelling, so "stop" is always heard.

- **A Mac voice** is the default. Automatic picks the best one installed for your language. Premium voices sound far better and are a free download: System Settings > Accessibility > Read & Speak (Spoken Content on older macOS) > System voice > Manage Voices. With a Personal Voice made on this Mac, click Allow and it joins the list.
- **ElevenLabs** speaks with any of your ElevenLabs voices, including cloned ones. It uses the same ElevenLabs key as the Voice connector. ElevenLabs bills you.
- **Your own server** with the OpenAI speech format, such as [Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI) on this Mac (`http://localhost:8880/v1`, model `kokoro`, voice `af_heart`) or OpenRouter. Plain `http` works only for localhost.

With ElevenLabs, or a server that is not on this Mac, the text OpenGlide speaks goes to that company. If a cloud voice fails or sends no sound within 4 seconds, the Mac voice says the line and the settings show why. In private mode a cloud voice is not used: the Mac voice speaks instead. A server at localhost still works. The connected speech-to-speech conversation keeps its own voice.

## Use it
- **Bar on screen:** it shows answers, problems and questions, then goes away. While you hold the key it also shows your words. To see every step too, switch off "Only when I need it" under Listening.
- **Talk:** hold right Option, or tap it twice for hands-free. A click on the menu bar icon also starts and stops hands-free, and a right-click opens its menu. Letting go ends a request. In hands-free, a short pause ends it.
- **Talking takes over:** the moment you talk, OpenGlide stops what it is doing and follows only the new words. Switch it off under Listening to run several requests at once instead.
- **Complicated orders:** with a Claude plan, Sonnet starts on the first step at once. For long orders Opus thinks about the whole order at the same time, and its thoughts guide the steps after that. In 7 test orders on a MacBook Air, Sonnet's first words came after 0.9 seconds and Opus's after 1.8. This adds one or two Opus answers per long order to your usage. Under AI Model you can pick Opus for every step instead.
- **Difficult words:** under Listening, add the names it gets wrong, and pick a second language you mix in, such as Cantonese or Mandarin. A second language needs AI listening. If you mostly speak Cantonese or Mandarin, pick it as your [language](#languages) instead: that needs no key. The names go to Google with AI listening, and to the AI you chose.
- **Several at once:** with "Talking takes over" off, start a second or third request while the first one runs. They think at the same time and take turns with the mouse and keyboard. A request for an app that is busy waits. Say "also", "at the same time" or "meanwhile" between separate tasks, such as "send Anna a message and also start a timer for 10 minutes", and they run side by side in the same way, unless one needs the other ("send it", "that one"). Without those words, one request stays one request.
- **Instant mode:** on at first. You can switch it off in the OpenGlide window. Parts you have finished start while you say the rest. In "open Mail, check the inbox, then open Notes", it opens Mail and checks the inbox before you finish. A part is finished when the next one starts with "then", "and then", "also", a comma or a full stop and a command word, or "and" with a new command. In hands-free, a short pause finishes only a short command such as "close this window" or "mute". While you hold the key, a breath of about half a second finishes "zoom in" or "switch to Mail" too, and about one second finishes "click Save", "search for Coldplay" or "play the first song", so it acts before you let go. If you then add words to that part ("search for Pink... Floyd"), it holds still and carries on with the full words. A part that was already done is not undone: it tells you, and does what you said in the end. "Search for Coldplay" with Spotify in front uses no AI. The part you are still saying waits until you finish. Each part waits for the one before it. A message ("text Anna...", "reply to Tom...") is one part up to "also". Sending, deleting, paying, Return, and anything it would ask about wait until you finish. "Actually", "no" or "stop" holds every part. If you stop part way, or it does not hear your last words, the parts stop.
- **Stop:** say "stop", or click or press any key. That ends every running request. "Stop listening" ends hands-free.
- **Your own shortcut:** in the OpenGlide window, open "Listening" and press "Record", then the keys you want. It can be right Option, right Command, right Control, the Globe key, an F-key, or a key with modifiers such as Control+Option+Space. Holding and tapping twice work the same with each. "Reset" brings back right Option. OpenGlide refuses keys you type with and common shortcuts such as Command+C, and says why. It cannot always tell that another app uses the same keys. If both react, pick another one.
- **Point:** say "this" or "here" with the pointer on something, or look at it with eye tracking on.
- **Eye tracking (experimental):** rough, an area of the screen rather than a point. Press "Set up again" and follow the dots for about 40 seconds. It then learns from where you click. "Show a ring where I look" shows its guess.
- **Live screen (beta):** off at first, under Listening. Needs AI listening with your Gemini key. While you talk, a Gemini Live model hears you and gets pictures of your whole screen, about one a second, and starts the first step. The AI you picked works on the same order at the same time, and does the rest. Your voice and those pictures go to Google. On Google's free plan, Google may use them to improve its products, and people may see them. Password apps are left out by macOS, and no picture is saved on your Mac. Switching it on runs a test with a drawn picture and your Mac's voice; the result is saved in `~/Library/Logs/OpenGlide/live-test.json`. It has not been tested with a real key yet.
- **Scroll until:** "Scroll until you find a math video" scrolls screen by screen and stops when it shows. With a Claude plan the small Haiku model judges each screen by its meaning. Nothing on the page is pressed unless you ask for that too.
- **What it heard:** Home lists your last eight orders, the words OpenGlide heard, what came of them and where the time went. One it left alone has a Do It button. The list is in memory only. Copy puts a report of up to 30 orders on the clipboard, with each step. "Record my orders" is off at first; it writes the same to `~/Library/Logs/OpenGlide/words.jsonl` on your Mac, and switching it off deletes that file.
- **Type an order:** on the Home page, when you cannot talk. It is about the window behind OpenGlide.
- **From your phone:** open Phone in the OpenGlide window and follow three steps: make your own free bot with BotFather in Telegram, paste its token, scan the QR code. Then write to that bot from anywhere, such as "open Safari and search for ramen". It answers with the result, asks risky steps with Yes and No buttons unless you chose "Never ask", and `/screen` sends a picture of the screen. Only the one Telegram account that scanned the code can give orders; everyone else gets no answer. Forwarded messages are never orders, and one that arrives more than 90 seconds late waits for your tap. The Mac must be awake and unlocked: OpenGlide cannot wake or unlock it. "Keep this Mac awake" keeps the screen on while the charger is in; leave the lid open.
- **Windows by place:** "close the app above Claude", "go to the window on the left". It works from the places of your open windows and needs no picture.
- **Look at pictures:** off at first. Needs macOS 14 or later. Switch it on: OpenGlide understands much more when it sees what you see. The AI you chose then gets a picture of the front window with every request and after every change, and can ask for the whole screen. Those pictures leave your Mac when that AI is in the cloud, such as Claude, ChatGPT or Gemini. A local AI gets a picture only when it asks for one.
- **Long jobs:** one request can take up to 60 rounds or 20 minutes. It looks at the screen after each round and keeps notes between apps.
- **Follow-ups:** "no, the other one" works. It remembers the last eight things you asked, what came of them and where, until you quit the app. This stays in memory and is never written to disk.
- **Interrupt it:** speak while it works and it stops clicking and typing until it knows what you mean. "No, the other one" or "make it blue" changes the running request, and it keeps the steps that were right. A separate wish runs next to it. "Stop" ends everything, and what you say next can correct the stopped request. In hands-free, other voices in the room can hold it still for up to about 10 seconds.
- **Only after its name:** in hands-free, switch on "Only listen after OpenGlide". Then it ignores all talk that does not start with "OpenGlide". You can also say the name, wait, and then say what you want. "Stop" works without the name. Holding the talk shortcut never needs the name.
- **Go back:** "go back to that", "is the download finished?". It returns to the app and window of that request and reads how it stands now. On a website it returns to the window, which may show another page by then.
- **If it ignores you:** start with "OpenGlide" or "Dive".

Parts of an order that name an app or a button exactly run without any AI: "open Calendar and go to next month". The AI gets only what is left. When a Claude answer has not begun after 1.8 seconds, OpenGlide asks a second session the same thing and follows the first one that answers, which counts as one more turn of your plan.

With a Claude plan and a model that thinks first, such as Opus, **Quick first step** (under Listening) sends the same control names and your request to the small Haiku model too. It may only click something harmless in the list or open an app or a website you named. Your own model checks that step, goes on from it, and puts it right if it was wrong. While you talk it is asked about the words so far, up to five times per order, so its step is often ready when you stop. Nothing runs before your last word. This uses a little more of your plan.

It starts before you finish the sentence: "Open Spotify and..." opens Spotify while you say the rest. With a Claude plan and Instant mode on, it also works out the app from ordinary talk: at "can you send a message to Anna that..." a quick Claude model gets the words so far and the name of the app in front, never the screen, and Messages opens before you finish (up to three such questions per request, which count as usage). It never opens a terminal, a password app or System Settings this way. If you stop to think in the middle of a sentence, both halves become one request. Everything else, such as typing, clicking and sending, waits for your last word, or for the end of its own part with Instant mode. While you talk the AI may already plan. With a plan or an API key, those early plans count as usage (up to three per request with Claude or ChatGPT, one with an API key, two with Gemini while its limit has room, none with a local model). With Ollama, the model reads the screen while you talk, so only your words are left at the end. In a request with several rounds it also starts the next round while the new screen settles. If the screen turns out different, that answer is dropped, and it still counts as usage (at most two per request with Claude or ChatGPT, one with an API key or Gemini, none with a local model).

With an API key it opens the connection to your AI server when you start to talk. That is an empty request: it holds no key, no words and nothing from the screen.

Hands-free is off at launch. It switches off when the screen locks or sleeps, and after 30 quiet minutes. It lets go of the microphone while another app records.

## Languages
OpenGlide listens in English unless you pick another language under Listening > Language: Czech, Dutch, French, German, Italian, Polish, Portuguese, Slovak, Spanish, Cantonese or Mandarin. OpenGlide's own speech runs on your Mac in every language.

- **Parakeet writes the words.** English uses Parakeet v2 as before. Cantonese and Mandarin use SenseVoice, see below. The other languages use Parakeet v3, about 2.5 GB, which "Set Up" installs for the language you picked, pinned to one revision like v2. Hold-to-talk and hands-free both need it.
- **Live words while you talk come from macOS.** Only English comes installed for dictation on the Mac. Add your language under System Settings > Keyboard > Dictation and the words show while you speak. Until then, Parakeet writes the whole request when you let go of right Option.
- **Chinese.** Plain orders in Cantonese or Mandarin, in Traditional or Simplified characters or mixed with English, run without any AI: "打開備忘錄", "喺YouTube搵周杰倫", "碌落啲", "大聲啲". Everything else goes to your AI as you said it. There are two ways to be heard:
  - **On your Mac, no key:** pick Cantonese or Mandarin under Listening > Language, then "Set Up". It downloads SenseVoice Small, about 160 MB plus packages, and needs Apple silicon. It hears English mixed in too. So far it was tested on a GitHub Mac with 14 orders spoken by computer voices, not yet with real people. Please [tell us](https://github.com/Noky-workplace/openglide/issues) what it gets wrong.
  - **With AI listening:** keep English as the language, add a Gemini key and pick Chinese under Listening > I also speak. A Mac set up for Chinese has it picked at first.
- **Safety in every language at once.** Buttons that send, pay, delete, buy, install or sign out ask first in English, Czech, Slovak, German, Polish, French, Spanish, Italian, Portuguese, Dutch and Chinese, whatever language you speak, because apps show buttons in the language of your Mac. The lists are in `Sources/DiveCore/Words.swift`; additions are welcome.
- **What you say counts in English and your language.** Spoken stop, stop listening, yes and no work in both. Other languages' words never count, so a Spanish "para" on TV does not stop an English speaker's work, and English behaves exactly as before. A spoken yes only ever answers while you hold right Option. Lone short words are the hardest thing for Parakeet v3, so "Stop" is the surest way to stop in any language.
- The AI answers in the language you speak. Spoken replies use the best installed macOS voice for your language, or the voice you chose under Spoken replies.
- More languages Parakeet v3 hears (Danish, Greek, Swedish, Ukrainian and others) can join with their words in `Words.swift`.

## Built-in voice commands
These run at once, with no AI call. Risky keys still wait for your Yes in "Ask before risky steps". Everything else goes to your AI.

- "Stop", "cancel", "never mind": stops every running request.
- "Open Safari", "open the Notes app": opens or switches to an installed app.
- "Open a new tab in Safari", "new window in Chrome", "close the tab in Safari": brings that app to the front, then presses the shortcut.
- "New tab", "new window", "close this tab", "reopen the closed tab", "next tab", "previous tab", "minimize this window": presses the shortcut in the app in front.
- "Copy", "paste", "undo", "redo", "select all", "zoom in", "zoom out", "page down", "page up": presses the shortcut in the app in front.
- "Command W", "Command-Shift-T", "press escape", "press command s": presses those keys.
- "Scroll down", "scroll up a little", "scroll down a lot": scrolls the page.
- "Again", "a little more": repeats the last scroll, within 15 seconds.
- "Keep scrolling", "scroll down slowly", "keep scrolling up": scrolls slowly until you say stop.
- "Scroll to the bottom", "scroll to the top": goes to the end or the start of the page.
- "Show my notifications": opens Notification Center.
- "Volume up", "set the volume to 40", "mute the sound": changes the sound of the Mac.
- "Pause the music", "next song", "previous song": works the app that plays, whatever is in front.
- "Make the screen brighter", "brightness down": changes the screen like the brightness keys.
- "Take a screenshot": saves a picture of the screen like Command-Shift-3.
- "Search YouTube for jazz", "search Coldplay on Spotify", "google weather", "open wikipedia": opens the site or its search. Also works for Google, Instagram, Reddit, GitHub, Amazon, LinkedIn, X, TikTok, Facebook, Gmail and Maps.
- "Type hello world": types the words where the cursor is.
- "Click", "double click", "right click": clicks where the pointer is.
- "Click Save", "press Send", "choose Settings": clicks the control with that name, when only one has it. Otherwise the AI picks.

Some more depend on the app in front: "go back", "go forward" and "refresh the page" in a browser, "go to Downloads" in Finder, and "open Safari and search for ramen".

## Local models
"Set Up" under "Local model" opens Terminal, installs Ollama and downloads `qwen3.5:9b`, or `qwen3.5:4b` on a Mac with less than 16 GB of memory. OpenGlide has not tested these two yet.

**Pick a model that can skip thinking.** Some models always think first, which can take minutes for each step. Ollama's `qwen3:4b` is one of them. To check yours, run `curl -s localhost:11434/api/show -d '{"model":"NAME"}'` and look at `thinking` near the end: `false` in its `values` means it can be switched off. OpenGlide then does that for you.

- **Ollama:** OpenGlide asks for a 16K context by itself and keeps the model loaded for 30 minutes. That needs more memory than the size of the download: `qwen3:4b` (2.5 GB) used 5.1 GB.
- **LM Studio and others:** set the context to 16K when you load the model, and switch thinking off there.
- **Two requests at once** wait for each other, because Ollama answers one at a time unless you set `OLLAMA_NUM_PARALLEL`.
- A model that can see pictures is only needed with "Look at pictures" on.

### Tested local models
OsmoDive's author tested these two, and recommends neither. Tested with Ollama 0.40.11 on an Apple M5 with 24 GB that was busy with other work, by checking the planned steps, not by running them on screen.

| Model | Result |
|---|---|
| `qwen3:8b` | Not recommended yet. Fast once loaded: about 3 seconds for a typical plan and under 9 at worst. Too often wrong: 7 of 22 requests were right in each of two rounds. Asked to archive one email, it pressed Archive before selecting it |
| `qwen3:4b` | Not recommended. It always thinks, so "Open a new tab in Safari" took minutes, and the steps were wrong |

The [built-in voice commands](#built-in-voice-commands) need no model.

## Two modes
- **Ask before risky steps** (default): sending, deleting and paying wait for your Yes. In hands-free, Yes needs a click, because the microphone hears other people too.
- **Never ask:** every step runs, including sending, deleting and paying.

Password fields and dangerous shell text are refused in both. So are web addresses you did not say: it searches for them instead. With "Never ask" it types in a terminal, code editor or AI app only when you name that app or it was in front when you spoke. Requests from a connected voice model always ask before risky steps, even with "Never ask" on, and they never type an email address, phone number or web address you did not say. These checks are rules written in code. They lower the risk, and they cannot catch everything.

## What leaves your Mac
Simple commands send nothing. For everything else, your chosen AI gets:
- your request, and up to eight earlier ones with their app, window title and result
- the name of the app in front, the names of your installed apps, and the names of visible controls (a list row can contain an email subject, for example)
- the visible text of a window, when the request needs reading
- the names and places of your open windows, when you talk about where something is
- with "Look at pictures" on: a picture of the front window with every request and after every step that changes the screen, sometimes of the whole screen. It can hold anything visible there, such as messages. OpenGlide leaves its own window and known password apps out, and never saves a picture to disk

With ElevenLabs or a server that is not on this Mac as the voice for spoken replies (off at first), that company gets the text OpenGlide speaks, such as "Opened Notes" or a short answer about your screen. The Mac voice and a server at localhost keep it on your Mac.

With a connected voice model (off at first), that company also gets your voice while the conversation is on, the requests its model passes on and, when the model asks, the name of the app in front with the names of its controls and its visible text.

With your phone linked (off at first), your orders, the answers and the pictures you ask for with `/screen` go through Telegram. Chats with bots are not end-to-end encrypted, so Telegram can read them. Password apps are left out of the pictures. The bot's token and the number of your Telegram account stay in your keychain. Your Mac asks Telegram for messages; it opens no port. Whoever gets into your Telegram account can control the Mac, so switch on two-step verification there, and press Unlink if you lose the phone.

With Live screen on, pictures of your whole screen also go to Google while you talk, in hands-free also when the talk is not for OpenGlide.

With AI listening, the sound of each talk goes to Google while you speak, and in hands-free that is anything said near the microphone. On Google's free plan, Google may use it to improve its products, and people may hear it. It is on by itself only when Gemini is the AI you picked, and you can switch it off under Listening. It has been used with a real Gemini key on one Mac, where some short orders were slow or not heard on 0.4.0. How well AI listening hears Cantonese and Mandarin has not been tested yet. With SenseVoice or Parakeet, the sound stays on your Mac.

In hands-free, talk that is not a command also goes to the AI, which is told to ignore it. With "Only listen after OpenGlide" on, talk without the name stays on your Mac. While "Look at pictures" is on, such talk also sends a picture of the front window. Audio leaves the Mac only with a connected voice model. Camera pictures never leave the Mac. With a local model and OpenGlide's own voice, this list goes only to that model on your Mac. Websites and searches you ask for open in your browser as usual.

OpenGlide has no account and no server of its own. Timings are written to `~/Library/Logs/OpenGlide/timings.jsonl` on your Mac, without your words, unless you switch on "Record my orders" on Home. It sends no usage data to anyone.

## Private mode
Private mode is one switch under General > Privacy that stops OpenGlide's own background traffic on the Mac. It is off until you turn it on. While it is on:

- **No update checks:** OpenGlide stops asking GitHub for new versions, so update by hand with `git pull && Support/install`.
- **A quieter Claude Code:** OpenGlide starts it with `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`, which turns off its telemetry, error reports and auto-updater. Changing the switch stops a running request and restarts the AI.

**What still leaves your Mac:** everything in [What leaves your Mac](#what-leaves-your-mac). Your requests, with the names of controls on screen, still go to the AI you chose, the empty request that opens its connection still goes out when you use an API key, and your audio still goes to a voice model if you connected one. Spoken replies use the Mac voice instead of a cloud voice; a speech server at localhost still works. Set up buttons still download what they install, and links open in your browser. Codex, for the ChatGPT choice, has its own settings for what it sends.

To set it from Terminal, run `OPENGLIDE_PRIVATE=1 Support/install`, or `OPENGLIDE_PRIVATE=0` to turn it off.

## What it cannot do
- Follow video or games live. It sees single pictures, about one a second at best with Live screen on.
- Work well in apps that name their buttons badly while "Look at pictures" is off.
- Track your eyes precisely. A webcam gives an area, not a point, and the accuracy has not been measured.


## OpenGlide vs OpenAI Skydive
|  | OpenGlide | OpenAI Skydive |
|---|---|---|
| Price | Free and open source (MIT), with free AI models or a plan you already have | Uses the limits of a paid ChatGPT plan |
| AI | Gemini, local models, Claude, ChatGPT, OpenRouter and others | ChatGPT |
| Reads the screen | Control names, and a picture with every request if you allow it | A live video of the whole desktop |
| Source code | Public | Closed |

## How it works
1. Key down: the app scans the front window while you talk (`Screen.swift`).
2. Speech becomes text (`Speech/`). With AI listening, Gemini hears it while you talk (`LiveEar.swift`). Otherwise Apple shows live words and NVIDIA Parakeet decides the final text, both on the Mac.
3. `Router.swift` runs simple commands with no AI call.
4. Anything else goes to the AI as a numbered list of control names. It answers with one step per line, and each step runs as it arrives. If it needs another look, the next turn starts on the first good read of the new screen and is used only if two later reads agree (`NextTurn.swift`).
5. With "Look at pictures" on, each turn carries a picture of the front window (`Look.swift`).
6. `Safety.swift` checks every step.

To add another AI, write one type that follows `Brain` (`ClaudeSession.swift`) and add it to `Models.swift`.

Tests: `swift test`. They use stand-ins, so they need no account and no network. They use the Python 3 that comes with Xcode.

Code, log and settings names still say "Dive", the first name of this project.

## FAQ
**Is it really free?** The app is. For the AI, a Gemini key within Google's free limits and local models cost nothing. Claude and ChatGPT plans and API keys cost what those companies charge.

**Does it work with Claude?** Yes. It uses your Claude Code login, so requests count toward your Claude plan. No API key is needed.

**Does it work with ChatGPT or Codex?** Yes, through the Codex CLI signed in with ChatGPT.

**Is it safe to let it click for me?** It is an early version and it makes mistakes. Keep "Ask before risky steps" on. Any click or key press by you stops it.

## Credits
OpenGlide started as a copy of [OsmoDive](https://github.com/shreyvaughn/osmodive) 0.8.0 by Shrey Vaughn (MIT). The voice control, screen reading, safety checks and most of the code are from there. OpenGlide adds the free Gemini and one-click local AI setup and the Mac download, and leaves out the usage tracking. The Windows version grew from OsmoDive's early Windows app.

OsmoDive itself builds on other open-source projects. [NOTICES.md](NOTICES.md) names them all.

OpenGlide is an independent project. It is not made or approved by OpenAI, Google, Anthropic or Apple.

## Contribute
Bug reports, new languages and tests with AI services we have not tried are the most useful help. Start with [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems [in private](SECURITY.md).

## License
MIT. See [LICENSE](LICENSE) and [NOTICES.md](NOTICES.md) for the projects it builds on.
