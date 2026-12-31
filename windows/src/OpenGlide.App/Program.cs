using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Threading;
using OpenGlide.Core;
using static OpenGlide.App.Native;

namespace OpenGlide.App;

internal static class Program
{
    private const string MutexName = "Local\\OpenGlide.Windows.SingleInstance";
    private const string ShowName = "Local\\OpenGlide.Windows.ShowSettings";
    private static Main? running;

    [STAThread]
    public static int Main()
    {
        AppDomain.CurrentDomain.UnhandledException += (_, e) =>
        {
            if (e.ExceptionObject is Exception ex) { Log("crash", ex); }
            // The process ends now. Without this the tray keeps a dead icon until the mouse passes over it.
            running?.RemoveTray();
        };
        TaskScheduler.UnobservedTaskException += (_, e) => { Log("task", e.Exception); e.SetObserved(); };

        using var mutex = new Mutex(true, MutexName, out var first);
        if (!first)
        {
            // OpenGlide runs already. Started again, it opens the settings of the running one. This process was just started
            // by the owner, so it may hand the right to come to the front over to the running one.
            try
            {
                AllowSetForegroundWindow(ASFW_ANY);
                using var show = EventWaitHandle.OpenExisting(ShowName);
                show.Set();
            }
            catch (Exception e) { Log("second start", e); }
            return 0;
        }
        AppLog.Info("start", $"OpenGlide {typeof(Program).Assembly.GetName().Version} on {Environment.OSVersion.VersionString}, {System.Runtime.InteropServices.RuntimeInformation.ProcessArchitecture}");
        ClaudeSession.Diagnostics = text => AppLog.Info("claude", text);
        using var signal = new EventWaitHandle(false, EventResetMode.AutoReset, ShowName);
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        var main = running = new Main(app.Dispatcher);
        app.DispatcherUnhandledException += (_, e) =>
        {
            Log("ui", e.Exception);
            e.Handled = true;
            main.Oops();
        };
        app.Startup += (_, _) => main.Start();
        app.Exit += (_, _) => main.Dispose();
        var waiter = new Thread(() =>
        {
            while (signal.WaitOne()) app.Dispatcher.BeginInvoke(main.OpenSettings);
        }) { IsBackground = true, Name = "OpenGlide second start" };
        waiter.Start();
        return app.Run();
    }
}

/// <summary>Wires the parts together on the UI thread.</summary>
internal sealed class Main(Dispatcher ui) : IDisposable
{
    private const int TypeHotkey = 1;
    public Settings Settings { get; } = Settings.Load();

    /// <summary>The owner chose the language of OpenGlide's own texts: the settings window is made again in it.</summary>
    public void SetInterface(string id)
    {
        Settings.Interface = id;
        Settings.Save();
        ApplyInterface();
        tray?.Relabel(); UpdateTray();
        // After the click that chose it has ended.
        ui.BeginInvoke(() =>
        {
            if (window is not { } old) return;
            window = null;
            Open(old.Welcome);
            if (window is { } now) { now.Left = old.Left; now.Top = old.Top; }
            old.Close();
        });
    }
    public void ApplyInterface() => Tongue.Use(Settings.Interface, System.Globalization.CultureInfo.CurrentUICulture.Name);

    public Engine Engine { get; private set; } = null!;
    private Overlay? overlay;
    private AskBox? ask;
    private SettingsWindow? window;
    private Tray? tray;
    public Updater? Updater { get; private set; }
    private Hooks? hooks;
    private Speech speech = null!;
    private HwndSource? messages;
    private Desktop.Combo? typeCombo;
    private string? typeComboTaken;

    // The talk key: the microphone starts at once, the pill only after the key was held alone for a moment.
    private DispatcherTimer? talkTimer;
    private bool talkShown, micOn, warnedClaude;

    /// <summary>The active microphones for the settings window.</summary>
    public List<MicDevice> MicDevices() => speech.Devices();

    /// <summary>The owner picked a microphone (null: follow the Windows default).</summary>
    public void SetMic(string? id)
    {
        Settings.MicDevice = id;
        speech.DeviceId = id;
        Settings.Save();
    }
    public string? HooksProblem => hooks?.Problem;

    /// <summary>What settings say about the typed-box hotkey.</summary>
    public string TypeComboText => typeCombo is null
        ? "No hotkey is free right now. Use Type a request in the tray menu."
        : typeComboTaken is null ? $"{typeCombo.Name} opens the typed box." : $"{typeComboTaken} is used by another app, so {typeCombo.Name} opens the typed box.";

    public void Start()
    {
        Try("start at login", () => Login.Apply(Settings.StartAtLogin));
        Try("interface language", ApplyInterface);
        // Speech comes first so the warm-up starts at once, with the saved choices.
        Try("speech", () =>
        {
            SpeechSetup.Preferred = SpeechModels.Engine(Settings.Engine);
            SpeechSetup.WhisperModel = Settings.Speech;
            speech = new Speech { DeviceId = Settings.MicDevice };
        });
        speech ??= new Speech();
        Try("listening", () =>
        {
            gemini = new LiveEar { Names = () => speech.Vocabulary };
            gemini.Problem += why => { Engine?.Finish(why + (SpeechSetup.Status.Ready ? " Using this PC's speech for now." : ""), true); };
            ear = new BestEar(gemini, new LocalEar(speech, () => Settings.Speech));
            free = new HandsFree(() => ear);
            free.Partial += (text, paused) => Engine.Overheard(text, paused);
            free.Words += (text, quiet) => Engine.Heard(text, From.Open, quiet * 1000, 0, ear.Heard);
            ApplyListening();
        });
        Screen.EnableAppAccessibility();
        // The tray comes first: whatever fails after it, the owner can still open settings, read the log or quit.
        Try("tray", () => tray = new Tray(() => ui.BeginInvoke(OpenAsk, DispatcherPriority.ApplicationIdle), ToggleHandsFree, OpenSettings, OpenLogs, () => Application.Current.Shutdown()));
        Try("engine", () =>
        {
            Engine = new Engine(Settings);
            Engine.Changed += () => { overlay?.Show(Engine); window?.Refresh(); };
            Engine.Halted += () => { CancelTalk(); speech.Stop(); };
            Engine.ListeningOff += () => SetHandsFree(false);
            Engine.AppsLoaded += names => ui.BeginInvoke(() => speech.Vocabulary = names);
        });
        if (Engine is null) { UpdateTray(); return; }
        Try("overlay", () =>
        {
            overlay = new Overlay();
            overlay.Answered += yes => Engine.Reply(yes);
        });
        Try("typed box", () =>
        {
            ask = new AskBox();
            ask.Sent += (text, app) =>
            {
                // Give the request back to its app before the box goes, so the request never lands on OpenGlide.
                if (app != 0) Raise(app);
                ask.Hide();
                Engine.StepAside();
                Engine.Handle(text);
            };
        });
        Try("hooks", () =>
        {
            hooks = new Hooks(ui, Settings.Hotkey);
            hooks.Talk += (down, alone) => { if (down) TalkDown(); else _ = TalkUp(alone); };
            hooks.TalkJoined += TalkJoined;
            hooks.Touched += escape => Engine.Touched(escape);
            hooks.Front += hwnd => Engine.LastApp = hwnd;
            hooks.Health += _ => { UpdateTray(); window?.Refresh(); };
            if (Front.Current() is { } f) Engine.LastApp = f.Hwnd;
        });
        Try("messages", () =>
        {
            // A hidden top-level window gets the typed-box hotkey, the session lock and sleep. Message-only windows miss broadcasts.
            var p = new HwndSourceParameters("OpenGlide messages") { Width = 0, Height = 0, WindowStyle = 0, ExtendedWindowStyle = (int)WS_EX_TOOLWINDOW };
            messages = new HwndSource(p);
            messages.AddHook(OnMessage);
            RegisterTypeHotkey();
            if (!WTSRegisterSessionNotification(messages.Handle, NOTIFY_FOR_THIS_SESSION)) AppLog.Info("session", "lock notifications are off");
        });
        UpdateTray();
        Try("updates", () => { Updater = new Updater(Settings, ui, tray, () => Application.Current.Shutdown()); Updater.Start(); });
        _ = Engine.StartAsync();
        if (!Settings.Welcomed) ui.BeginInvoke(OpenWelcome, DispatcherPriority.ApplicationIdle);
    }

    private static void Try(string part, Action a)
    {
        try { a(); }
        catch (Exception e) { Log("start " + part, e); }
    }

    /// <summary>An unexpected failure on the UI thread. It is logged; the owner sees a short line, and OpenGlide keeps running.</summary>
    public void Oops()
    {
        try { Engine?.Finish("Something went wrong. Try again."); } catch (Exception e) { Log("oops", e); }
    }

    /// <summary>Tries the saved combo, then the others, so a combo another app holds never leaves the box without a key.</summary>
    private void RegisterTypeHotkey()
    {
        if (messages is null) return;
        UnregisterHotKey(messages.Handle, TypeHotkey);
        typeCombo = null; typeComboTaken = null;
        foreach (var c in Desktop.TypeComboOrder(Settings.TypeHotkey))
        {
            if (RegisterHotKey(messages.Handle, TypeHotkey, c.Mods | MOD_NOREPEAT, c.Vk)) { typeCombo = c; break; }
            AppLog.Info("hotkey", $"{c.Name} is taken (error {System.Runtime.InteropServices.Marshal.GetLastWin32Error()})");
        }
        var wanted = Desktop.TypeCombo(Settings.TypeHotkey);
        if (typeCombo is not null && typeCombo != wanted) typeComboTaken = wanted.Name;
        UpdateTray();
    }

    private void UpdateTray() => tray?.SetText(Settings.HotkeyName, typeCombo?.Name, hooks?.Problem, HandsFreeOn);

    private nint OnMessage(nint hwnd, int msg, nint wParam, nint lParam, ref bool handled)
    {
        switch (msg)
        {
            case WM_HOTKEY when wParam == TypeHotkey: OpenAsk(); handled = true; break;
            // Locked, switched user or asleep: nobody watches the screen, so everything stops.
            case WM_WTSSESSION_CHANGE when (int)wParam is WTS_SESSION_LOCK or WTS_CONSOLE_DISCONNECT or WTS_REMOTE_DISCONNECT:
            case WM_POWERBROADCAST when (int)wParam == PBT_APMSUSPEND:
                SetHandsFree(false, false);
                Engine?.Stop();
                break;
        }
        return 0;
    }

    /// <summary>Opens the typed box for the app that was in front.</summary>
    public void OpenAsk()
    {
        if (ask is null || Engine is null) return;
        if (ask.IsVisible) { ask.Open(Engine.LastApp); return; }
        var front = GetForegroundWindow();
        var app = front != 0 && Pid(front) != Environment.ProcessId && !Front.IsShell(front) ? front : Engine.LastApp;
        ask.Open(app);
    }

    public void OpenSettings() => Open(false);

    private void OpenWelcome() => Open(true);

    private void Open(bool welcome)
    {
        // The second-start signal can arrive before Start has built the parts.
        if (Engine is null) return;
        if (window is null)
        {
            var mine = window = new SettingsWindow(this, welcome);
            mine.Closed += (_, _) => { if (window == mine) window = null; };
        }
        window.Bring();
    }

    /// <summary>Saves the settings and applies them: the talk key, the typed-box hotkey, the tray text.</summary>
    public void Save()
    {
        Settings.Save();
        hooks?.SetKey(Settings.Hotkey);
        if (typeCombo?.Id != Settings.TypeHotkey || typeComboTaken is not null) RegisterTypeHotkey();
        UpdateTray();
        window?.Refresh();
    }

    public void OpenLogs()
    {
        try
        {
            Directory.CreateDirectory(AppLog.Folder);
            Process.Start(new ProcessStartInfo("explorer.exe") { ArgumentList = { AppLog.Folder }, UseShellExecute = false });
        }
        catch (Exception e) { Log("open logs", e); }
    }

    // ---- listening -------------------------------------------------------------------------------------------------

    private LiveEar? gemini;
    private BestEar ear = null!;
    private HandsFree free = null!;
    private Resampler? freeRate;
    private DispatcherTimer? watch;
    private readonly Stopwatch time = Stopwatch.StartNew();
    private double lastSound;
    private int restarts;
    private string? heldBy;
    private bool looking;

    /// <summary>The server name the Gemini key is saved under. The same key serves as the AI's key.</summary>
    private static readonly string GeminiKeyName = new ModelChoice(ModelKind.Api, GeminiSession.Address).KeyName!;

    /// <summary>OpenGlide listens all the time, and a pause ends each request.</summary>
    public bool HandsFreeOn { get; private set; }
    public bool HasGeminiKey => !string.IsNullOrEmpty(Secrets.Store.Get(GeminiKeyName));
    /// <summary>Something can hear the owner: a model on this PC, or Gemini.</summary>
    private bool CanHear => SpeechSetup.Status.Ready || gemini?.Key is not null;

    /// <summary>The key, the language and the engine as the settings say.</summary>
    public void ApplyListening()
    {
        speech.Traditional = Settings.Language.Contains("Hant") || Settings.Also.Contains("Hant");
        if (gemini is null) return;
        gemini.Language = Settings.Language; gemini.Also = Settings.Also;
        gemini.Key = Settings.AiListening ? Secrets.Store.Get(GeminiKeyName) : null;
    }

    /// <summary>Saves the key for listening. When the AI is Gemini too, it uses the same one.</summary>
    public void SetGeminiKey(string? key)
    {
        if (string.IsNullOrWhiteSpace(key)) Secrets.Store.Delete(GeminiKeyName); else Secrets.Store.Set(GeminiKeyName, key.Trim());
        ApplyListening();
        if (Settings.Model.Kind == ModelKind.Api && Settings.Model.KeyName == GeminiKeyName) Engine.ApplyModel();
        window?.Refresh();
    }

    public void ToggleHandsFree() => SetHandsFree(!HandsFreeOn);

    public void SetHandsFree(bool on, bool tell = true)
    {
        if (on == HandsFreeOn || Engine is null) return;
        if (on)
        {
            if (!CanHear) { NeedSpeech(); return; }
            free.Reset(); freeRate = null; heldBy = null; restarts = 0; lastSound = time.Elapsed.TotalSeconds;
            // The microphone's thread hands every piece over with the time it came.
            if (!speech.Open((sound, rate) => { var at = time.Elapsed.TotalSeconds; ui.BeginInvoke(() => Feed(sound, rate, at), DispatcherPriority.Input); })) { NoMic(); return; }
            HandsFreeOn = true;
            watch = new DispatcherTimer(TimeSpan.FromSeconds(1), DispatcherPriority.Background, (_, _) => Watch(), ui);
            watch.Start();
            if (tell) Engine.Finish("Listening. Just talk. Click the tray icon to stop.");
        }
        else
        {
            HandsFreeOn = false;
            watch?.Stop(); watch = null;
            speech.Shut(); free.Reset();
            if (tell) Engine.Finish("Not listening any more.");
        }
        tray?.Listening(HandsFreeOn);
        UpdateTray();
        window?.Refresh();
    }

    private void Feed(float[] sound, int rate, double at)
    {
        if (!HandsFreeOn) return;
        lastSound = at; restarts = 0;
        if (heldBy is not null) return;
        if (freeRate?.Rate != rate) freeRate = new Resampler(rate);
        free.Feed(freeRate.Add(sound), at);
    }

    /// <summary>Every second: a microphone that went away opens again, and a call in another app is left alone.</summary>
    private async void Watch()
    {
        if (time.Elapsed.TotalSeconds - lastSound > 3)
        {
            lastSound = time.Elapsed.TotalSeconds;
            if (++restarts > 5) { SetHandsFree(false, false); Engine.Finish("The microphone stopped. Click the tray icon to listen again.", true); return; }
            speech.Restart();
        }
        if (looking) return;
        looking = true;
        try
        {
            var other = await Task.Run(speech.OtherRecorder);
            if (!HandsFreeOn || (other is null) == (heldBy is null)) return;
            heldBy = other; free.Reset();
            Engine.Finish(other is null ? "Listening again." : $"Paused, because {other} uses the microphone.");
        }
        finally { looking = false; }
    }

    private void NeedSpeech()
    {
        // Nothing here starts a download. Setup happens in the window.
        Engine.Finish(SpeechSetup.Status.Error ?? "Speech is not set up yet. Open OpenGlide to set it up.", true);
        if (Settings.Welcomed) OpenSettings(); else OpenWelcome();
    }

    private void NoMic() => Engine.Finish("No microphone. Check Windows Settings, Privacy, Microphone, and let desktop apps use it.", true);

    // ---- the talk key ----------------------------------------------------------------------------------------------

    /// <summary>The words of a held talk go to Gemini while the owner still talks.</summary>
    private DispatcherTimer? stream;
    private Resampler? heldRate;
    private readonly List<float> held = new();
    private int heldAt;
    private double tapped = -10, downAt;

    private void TalkDown()
    {
        downAt = time.Elapsed.TotalSeconds;
        // The microphone is on already. Only a double tap matters.
        if (HandsFreeOn) return;
        CancelTalk();
        // Recording starts now so no word is lost. Nothing shows yet: this may be right Ctrl+C.
        micOn = CanHear && speech.Start();
        // Only the connection opens here. No sound goes out before the bar shows.
        if (micOn) { ear.Clear(); ear.Wake(); }
        talkTimer = new DispatcherTimer(TimeSpan.FromMilliseconds(Desktop.TalkShowMs), DispatcherPriority.Input, (_, _) => ShowTalk(), ui);
        talkTimer.Start();
    }

    /// <summary>The key was held alone long enough: this is talk.</summary>
    private void ShowTalk()
    {
        talkTimer?.Stop(); talkTimer = null;
        if (!CanHear) { NeedSpeech(); return; }
        if (!micOn) { NoMic(); return; }
        // Once, say plainly that the AI is not ready, such as signed out or a server that is off, instead of failing after the words.
        if (!warnedClaude && !Engine.AiReady && !Engine.AiStatus.StartsWith("Checking", StringComparison.Ordinal))
        {
            warnedClaude = true;
            speech.Stop(); micOn = false;
            Engine.Finish(Engine.AiStatus, true);
            Engine.RecheckServer();
            return;
        }
        talkShown = true;
        Engine.BeginListening();
        held.Clear(); heldAt = 0; heldRate = null;
        if (!ear.Cloud) return;
        stream = new DispatcherTimer(TimeSpan.FromMilliseconds(100), DispatcherPriority.Input, (_, _) => Stream(), ui);
        stream.Start();
    }

    private void Stream()
    {
        var (sound, rate) = speech.Since(heldAt);
        if (sound.Length == 0 || held.Count > 180 * AudioMath.SpeechRate) return;
        heldAt += sound.Length;
        if (heldRate?.Rate != rate) heldRate = new Resampler(rate);
        held.AddRange(heldRate.Add(sound));
        _ = ear.Hear(held, false);
    }

    private void EndStream() { stream?.Stop(); stream = null; }

    /// <summary>Another key joined the talk key: a shortcut. Before the pill shows, drop it without a trace.</summary>
    private void TalkJoined()
    {
        if (talkShown || HandsFreeOn) return;
        CancelTalk();
    }

    private void CancelTalk()
    {
        talkTimer?.Stop(); talkTimer = null;
        EndStream();
        if (!talkShown && micOn) speech.Stop();
        micOn = false;
    }

    /// <summary>Two quick taps of the talk key switch hands-free on and off.</summary>
    private void Tap()
    {
        var now = time.Elapsed.TotalSeconds;
        if (now - tapped < 0.45) { tapped = -10; ToggleHandsFree(); } else tapped = now;
    }

    private async Task TalkUp(bool alone)
    {
        talkTimer?.Stop(); talkTimer = null;
        if (!talkShown)
        {
            // A tap or a shortcut: nothing showed, so nothing to undo.
            if (micOn) speech.Stop();
            micOn = false;
            if (alone && time.Elapsed.TotalSeconds - downAt < 0.35) Tap();
            return;
        }
        talkShown = false; micOn = false;
        // A stop already ended the listening and dropped the microphone.
        if (!speech.Recording) { EndStream(); return; }
        // Right Ctrl with another key is a shortcut, not talk.
        if (!alone) { EndStream(); speech.Stop(); ear.Clear(); Engine.EndListening(null); return; }
        // Read before any await: a Stop during the mic wait must also drop these words.
        var generation = Engine.Generation;
        var released = Stopwatch.StartNew();
        var finished = await speech.Finish();
        EndStream();
        if (finished is not { } got) { ear.Clear(); Engine.EndListening(null); return; }
        if (Engine.Generation != generation) return;
        if (got.Why is not null) { ear.Clear(); Engine.EndListening(got.Why); return; }
        Engine.Transcribing();
        try
        {
            var text = (await ear.Hear(got.Audio, true))?.Trim();
            var by = ear.Heard;
            // Stop, the session lock and sleep all go through Engine.Stop: words heard before it must not run after it.
            if (Engine.Generation != generation) return;
            ear.Clear();
            if (string.IsNullOrEmpty(text)) Engine.EndListening("I did not catch that. Try again.");
            else Engine.Heard(text, From.Held, released.Elapsed.TotalMilliseconds, got.TailMs, by);
        }
        catch (Exception e)
        {
            Log("transcribe", e);
            if (Engine.Generation != generation) return;
            Engine.EndListening("Speech to text failed. Try the typed box: " + (typeCombo?.Name ?? "the tray menu") + ".");
        }
    }

    public void RemoveTray()
    {
        try { tray?.Dispose(); tray = null; } catch (Exception) { }
    }

    public void Dispose()
    {
        // Each step may throw (the microphone stop waits on a task). None may keep the others from running.
        try
        {
            SpeechSetup.Cancel("app_quit");
            try { SetHandsFree(false, false); gemini?.Dispose(); } catch (Exception e) { Log("listening", e); }
            Updater?.Dispose();
            Screen.RestoreAppAccessibility();
            try { Engine?.Shutdown(); } catch (Exception e) { Log("shutdown", e); }
            try { hooks?.Dispose(); } catch (Exception e) { Log("hooks", e); }
            try { speech?.Dispose(); } catch (Exception e) { Log("speech", e); }
            if (messages is not null)
            {
                try
                {
                    UnregisterHotKey(messages.Handle, TypeHotkey);
                    WTSUnRegisterSessionNotification(messages.Handle);
                    messages.Dispose();
                }
                catch (Exception e) { Log("messages", e); }
            }
            RemoveTray();
        }
        catch (Exception e) { Log("dispose", e); }
    }
}
