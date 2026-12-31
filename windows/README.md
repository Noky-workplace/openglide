# OpenGlide for Windows (early)

Control your PC by voice or by typing, with the AI you choose. This is newer than the Mac app and does less.

It has been tested on GitHub's Windows machines (Windows Server, no microphone, a stand-in for the AI). It has not been tested yet with a real microphone, a real AI account and a real Gemini key on somebody's PC. Please [report](https://github.com/Noky-workplace/openglide/issues) what goes wrong.

## Install

1. Download `OpenGlide-Windows-Setup.exe` (most PCs) or `OpenGlide-Windows-Setup-arm64.exe` (Snapdragon and other ARM PCs) from the [releases page](https://github.com/Noky-workplace/openglide/releases).
2. Run it. It needs no administrator. The app is not signed with a paid certificate, so Windows may show "Windows protected your PC". Choose More info, then Run anyway, only if you downloaded it from this page.
3. The welcome window opens. Choose your AI, set up a speech model, and check the microphone.

## Requirements

- Windows 10 version 2004 or later, or Windows 11. x64 or ARM64. Nothing else to install for the app itself.
- An AI, one of:
  - your Claude plan, through [Claude Code](https://claude.com/claude-code): in PowerShell run `irm https://claude.ai/install.ps1 | iex`, then `claude` once to sign in. Haiku 5.5 is the default because it answers fastest.
  - a key for Gemini, DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax, OpenAI, OpenRouter or another https address. Buttons fill in the address and a quick model. The Chinese services follow their official documents and have not been tried with a real key yet
  - a local model with Ollama or LM Studio
- A microphone that desktop apps may use (Windows Settings, Privacy, Microphone). Typing works without one.
- A speech model on the PC, set up in the app: English (Parakeet, about 482 MB), or Chinese, Cantonese and English (SenseVoice), or the smaller Whisper. The talk key never downloads anything.

## What works

- **Click once to keep listening.** Click the tray icon, or tap the talk key twice, and just talk. A red dot shows that the microphone is on. It turns off when the PC locks or sleeps, and pauses while another app records.
- **Or hold a key.** Hold right Ctrl, speak, let go. Settings offer other keys. Ctrl+Alt+Space opens a box to type in.
- **Talking takes over.** New words stop the work that runs. So do "stop", 停, a click or a key press by you.
- **Speech stays on the PC** unless you save a Gemini key under Listening. Then Google turns your speech into text, which is more exact, and the model on the PC steps in when Google does not answer.
- **Chinese orders**: Cantonese and Mandarin, also mixed with English. They go through the AI; only the short instant orders are English.
- **In your language.** The app and its setup program speak English, Traditional and Simplified Chinese. They follow Windows; the first card in settings changes the app.
- **Quiet.** It never speaks. The small bar shows only when there is something to say or ask.
- **Instant without an AI:** open apps, folders and websites, "search Bilibili for lo-fi", scroll, press keys, click a button by its name.
- **With the AI:** click, type, read and work through several steps in the front window. When an order was about several things, it checks again before it says done.
- **Asks before risky steps** such as sending, deleting or paying. Words from the open microphone never count as a yes: press Yes, or hold the talk key. Password fields and dangerous commands are always refused.
- Starts when you sign in to Windows. Turn it off in settings under Startup.

## Not there yet

- Pictures of the screen, the window list, moving between windows by name.
- More than one request at a time. One runs and up to five wait.
- Plans that start while you are still talking.
- Orders from your phone, and the ChatGPT plan.
- Apps that run as administrator: Windows blocks a normal app from controlling them, and OpenGlide says so.

## Privacy

No usage tracking and no account. The words of your request and the text of the front window go to the AI you chose. Speech goes to Google only with a Gemini key under Listening. Keys are encrypted for your Windows account in `%AppData%\OpenGlide\keys`. Logs stay in `%LOCALAPPDATA%\OpenGlide\logs` and never hold what you said or typed.

## Updates

OpenGlide asks GitHub for the newest release when it starts and once a day. When there is one for Windows, the tray menu and settings show an Update button. It downloads the zip, checks its name, size and SHA-256, closes, swaps the files and starts again. If that fails, the releases page opens. Settings and speech models are kept. To switch the checks off, untick "Check for updates once a day".

## Where it comes from

The Windows app started as the early Windows app of [OsmoDive](https://github.com/shreyvaughn/osmodive) by Shrey Vaughn (MIT). OpenGlide adds hands-free listening, listening with Gemini, Chinese speech on the PC, DeepSeek and Qwen, "talking takes over" and the installer, and leaves out its usage tracking. [NOTICES.md](../NOTICES.md) names everything it builds on.

- `src/OpenGlide.Core`: the rules (steps, router, safety, prompts, the AI sessions, hands-free). It has its own tests.
- `src/OpenGlide.App`: the app (WPF). It reads the screen with UI Automation and acts with real mouse and keyboard input.

## Build

Needs the .NET 10 SDK pinned in `global.json`. It builds on a Mac or Linux too, but only runs on Windows.

```
cd windows
dotnet build -c Release
dotnet test -c Release
dotnet publish src/OpenGlide.App -c Release -r win-x64 --self-contained true -o out/win-x64
dotnet publish src/OpenGlide.App -c Release -r win-arm64 --self-contained true -o out/win-arm64
```

Run `OpenGlide.exe` from the output folder. It lives in the notification area.

The version comes from the `VERSION` file at the top of the repository. `.github/workflows/windows.yml` builds the zips and installers (`ci/OpenGlide.iss`), then installs, starts, updates and uninstalls the app on a Windows machine. It publishes nothing.

`tests/OpenGlide.WindowsCheck` takes over the keyboard and mouse of a real Windows desktop for some minutes:

- On its own it opens Notepad, reads it, types, presses keys, installs the speech models into `%LOCALAPPDATA%\OpenGlide\models` and turns test sentences into text, also through hands-free listening. Skip parts with `--no-speech` or `--no-whisper`.
- With `--orders <claude.exe>` it runs whole orders through the app's own engine. The plans come from a stand-in (`tests/OpenGlide.StandIn`), so it proves the rules, not how good or fast a real AI is. Put the stand-in at `%USERPROFILE%\.local\bin\claude.exe` on a test machine only.

```
dotnet publish tests/OpenGlide.WindowsCheck -c Release -r win-x64 --self-contained false -o out/check-bin
out/check-bin/OpenGlide.WindowsCheck.exe --out out/check
```

## Manual test checklist

Use a Windows PC, or a Windows 11 ARM VM in Parallels or UTM. Check each one:

1. Start OpenGlide for the first time. The tray icon shows and the dark welcome window opens. It says "Claude Code for Windows, signed in" and finds the microphone.
2. In the welcome window set up a speech model. Watch the download, check, unpack and load stages until it says it is on, then press Done. Cancel and press it again: the download resumes. Start OpenGlide again: no welcome window.
3. Hold right Ctrl, say "open notepad", let go. Notepad opens.
4. Say "type hello from OpenGlide". The text appears in Notepad.
5. Open Settings, then say "click Bluetooth and devices". It clicks the control with that name.
6. In a long web page, say "scroll down". The page moves.
7. In an email or chat, ask it to send a message. It asks first; press No. Nothing is sent.
8. Start a longer request, then click anywhere. It stops and the pill says Stopped. A click on the taskbar does not stop it.
9. Press Ctrl+Alt+Space, type "open calculator", press Enter. Calculator opens. Do the same from the tray menu.
10. Start a request, then lock the PC with Win+L. After unlock nothing is running.
11. Open an app as administrator and ask OpenGlide to use it. It says Windows blocks it.
12. Take a screenshot while the pill shows. The pill is not in it.
13. With Notepad in front, press right Ctrl+C quickly. No pill shows and nothing is recorded.
14. Hold right Ctrl while a request is typing. Typing waits until you let go and never sends Ctrl+ keys.
15. Start OpenGlide a second time. The settings of the running one come to the front.
16. Choose right Alt as the talk key, talk with it in Notepad. The menu bar does not open.
17. Open the tray menu, Open logs. The folder with `app.log` opens.
18. In settings pick Local model with Ollama running, press List models, then Use this model. It says "Ready to use" and a request works.
19. Pick API key, paste a key, press List models and Use this model. A request works. `settings.json` and `app.log` do not contain the key.
20. Paste a wrong key. It says the server did not accept it. Press Forget the saved key: it asks for a key.
21. Start OpenGlide again. The same AI is still chosen. Pick Claude plan: it checks Claude Code again.
22. Sign out of Windows and in again. The OpenGlide tray icon is there and no window opens.
23. Turn "Start at login" off in settings, sign out and in. OpenGlide does not start. Turn it on again, turn it off in Task Manager under Startup apps, open settings: the box is off.
24. Click the tray icon once. It gets a red dot. Say "open notepad", then "type hello", without touching anything. Click it again: the dot goes and nothing is heard.
25. While a longer request runs in hands-free, say something else. The work stops at once and the new words are done.
26. With a Gemini key saved under Listening, talk. `timings.jsonl` says `"ear":"gemini"`. Take the network away and talk again: it says `"ear":"local"`.
27. Choose the Chinese speech model and Cantonese. Say 「打開記事本」. Notepad opens.
28. In settings choose 繁體中文, then 简体中文, then English. The window comes back in that language each time, and so do the tray menu and the bar.
29. Start a recording in another app (Voice Recorder). Hands-free pauses and comes back after it.
