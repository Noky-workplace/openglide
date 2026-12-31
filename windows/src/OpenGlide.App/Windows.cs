using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Shapes;
using OpenGlide.Core;
using static OpenGlide.App.Native;
using static OpenGlide.Core.Tongue;
using Forms = System.Windows.Forms;
using Drawing = System.Drawing;

namespace OpenGlide.App;

internal static class Look
{
    public static readonly Brush Ink = Frozen(Color.FromRgb(0xF2, 0xF2, 0xF2));
    public static readonly Brush Soft = Frozen(Color.FromRgb(0xA8, 0xA8, 0xA8));
    public static readonly Brush Panel = Frozen(Color.FromArgb(0xEE, 0x16, 0x16, 0x18));
    public static readonly Brush Ground = Frozen(Color.FromRgb(0x16, 0x16, 0x18));
    public static readonly Brush Card = Frozen(Color.FromRgb(0x1F, 0x1F, 0x23));
    public static readonly Brush Line = Frozen(Color.FromRgb(0x2E, 0x2E, 0x34));
    public static readonly Brush Accent = Frozen(Color.FromRgb(0xE8, 0x8A, 0x3C));
    public static readonly Brush Good = Frozen(Color.FromRgb(0x6F, 0xCF, 0x97));
    public static readonly Brush Warn = Frozen(Color.FromRgb(0xF0, 0xB4, 0x6A));
    /// <summary>With the Chinese font of the language that shows, so that Traditional and Simplified characters each get their own shapes.</summary>
    public static FontFamily Font => Now switch { Tongue.Traditional => Hant, Tongue.Simplified => Hans, _ => Latin };
    private static readonly FontFamily Latin = new("Segoe UI Variable Text, Segoe UI"), Hant = new("Segoe UI Variable Text, Segoe UI, Microsoft JhengHei UI"), Hans = new("Segoe UI Variable Text, Segoe UI, Microsoft YaHei UI");

    private static SolidColorBrush Frozen(Color c) { var b = new SolidColorBrush(c); b.Freeze(); return b; }

    /// <summary>
    /// Only the pill is left out of screenshots and screen recordings, so the AI and recordings never see it. Settings and the
    /// typed box stay visible, so the owner can share them when asking for help. A refusal (older Windows) changes nothing.
    /// </summary>
    public static void Protect(Window w)
    {
        var hwnd = new WindowInteropHelper(w).Handle;
        if (hwnd != 0) _ = SetWindowDisplayAffinity(hwnd, WDA_EXCLUDEFROMCAPTURE);
    }

    private const string StylesXaml = """
        <ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
          <Style TargetType="Button">
            <Setter Property="Foreground" Value="#F2F2F2"/>
            <Setter Property="Background" Value="#2A2A2E"/>
            <Setter Property="BorderBrush" Value="#3A3A40"/>
            <Setter Property="Padding" Value="14,6"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="Button">
                  <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#38383E"/></Trigger>
                    <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Background" Value="#44444A"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#E88A3C"/></Trigger>
                    <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
          <Style x:Key="Chip" TargetType="RadioButton">
            <Setter Property="Foreground" Value="#D8D8D8"/>
            <Setter Property="Margin" Value="0,0,6,6"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="RadioButton">
                  <Border x:Name="b" Background="#242428" BorderBrush="#3A3A40" BorderThickness="1" CornerRadius="14" Padding="12,5">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#303036"/></Trigger>
                    <Trigger Property="IsChecked" Value="True">
                      <Setter TargetName="b" Property="Background" Value="#3A2A1E"/>
                      <Setter TargetName="b" Property="BorderBrush" Value="#E88A3C"/>
                      <Setter Property="Foreground" Value="#FFFFFF"/>
                    </Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#E88A3C"/></Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </ResourceDictionary>
        """;

    private static ResourceDictionary? styles;
    private static bool stylesFailed;

    /// <summary>The dark button and chip styles. A parse failure is logged once and leaves the default look.</summary>
    public static ResourceDictionary? Styles()
    {
        if (styles is not null || stylesFailed) return styles;
        try { styles = (ResourceDictionary)XamlReader.Parse(StylesXaml); }
        catch (Exception e) { stylesFailed = true; Log("styles", e); }
        return styles;
    }

    /// <summary>The pill's colours for a normal window: dark ground, light text, a dark title bar.</summary>
    public static void Dark(Window w)
    {
        w.Background = Ground;
        w.Foreground = Ink;
        w.FontFamily = Font;
        w.FontSize = 13;
        w.Language = Now switch { Tongue.Traditional => XmlLanguage.GetLanguage("zh-Hant"), Tongue.Simplified => XmlLanguage.GetLanguage("zh-Hans"), _ => XmlLanguage.GetLanguage("en-US") };
        if (Styles() is { } s) w.Resources.MergedDictionaries.Add(s);
        w.SourceInitialized += (_, _) =>
        {
            try { DarkTitle(new WindowInteropHelper(w).Handle); } catch (Exception e) { Log("dark title", e); }
        };
    }

    public static Style? Chip => Styles()?["Chip"] as Style;
}

/// <summary>
/// The pill at the bottom centre: listening, thinking, the current step, the result. One fixed window spans the bottom of the
/// work area, so a new text never resizes or moves it; the pill sits centred inside. It never takes focus. It lets clicks
/// through, except on Yes and No while it asks (the clear part around the pill always lets clicks through).
/// </summary>
internal sealed class Overlay : Window
{
    private const double StripDip = 170;
    private readonly TextBlock text = new() { Foreground = Look.Ink, FontSize = 15, TextWrapping = TextWrapping.Wrap, MaxWidth = 560, VerticalAlignment = VerticalAlignment.Center, FontFamily = Look.Font };
    private readonly Ellipse dot = new() { Width = 9, Height = 9, Margin = new Thickness(0, 0, 10, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly StackPanel buttons = new() { Orientation = Orientation.Horizontal, Margin = new Thickness(14, 0, 0, 0), Visibility = Visibility.Collapsed, VerticalAlignment = VerticalAlignment.Center };
    private nint hwnd;
    private bool clickable;
    /// <summary>The monitor's work area and DPI while a request runs, so the pill does not jump between screens mid-job.</summary>
    private (RECT Work, uint Dpi)? locked;
    private (RECT Work, uint Dpi)? last;

    public event Action<bool>? Answered;

    public Overlay()
    {
        WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent; Topmost = true;
        ShowInTaskbar = false; ShowActivated = false; ResizeMode = ResizeMode.NoResize; SizeToContent = SizeToContent.Manual;
        Width = 10; Height = 10; Left = -32000; Top = -32000;
        Title = "OpenGlide";
        if (Look.Styles() is { } s) Resources.MergedDictionaries.Add(s);
        Button Make(string label, bool yes)
        {
            var b = new Button { Content = T(label), Tag = yes, FontFamily = Look.Font, Padding = new Thickness(14, 4, 14, 4), Margin = new Thickness(6, 0, 0, 0), Focusable = false };
            b.Click += (_, _) => Answered?.Invoke(yes);
            return b;
        }
        buttons.Children.Add(Make("Yes", true));
        buttons.Children.Add(Make("No", false));
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        row.Children.Add(dot); row.Children.Add(text); row.Children.Add(buttons);
        var pill = new Border
        {
            Background = Look.Panel, CornerRadius = new CornerRadius(20), Padding = new Thickness(18, 10, 18, 10), Child = row,
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 24), MaxWidth = 720,
        };
        Content = new Grid { Background = Brushes.Transparent, Children = { pill } };
        SourceInitialized += (_, _) =>
        {
            hwnd = new WindowInteropHelper(this).Handle;
            Restyle(false);
            Look.Protect(this);
            HwndSource.FromHwnd(hwnd)?.AddHook(OnMessage);
        };
    }

    /// <summary>WPF resizes the window itself when it moves to a screen with another scale. Put it back afterwards.</summary>
    private nint OnMessage(nint h, int msg, nint wParam, nint lParam, ref bool handled)
    {
        if (msg == WM_DPICHANGED) Dispatcher.BeginInvoke(() => { if (last is { } a) Place(a, true); });
        return 0;
    }

    /// <summary>Click-through unless it asks a question. Never activates, never shows in Alt+Tab.</summary>
    private void Restyle(bool click)
    {
        clickable = click;
        if (hwnd == 0) return;
        var ex = (long)GetWindowLongPtr(hwnd, GWL_EXSTYLE) | WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TOPMOST;
        ex = click ? ex & ~WS_EX_TRANSPARENT : ex | WS_EX_TRANSPARENT;
        SetWindowLongPtr(hwnd, GWL_EXSTYLE, (nint)ex);
    }

    /// <summary>The screen of the app being worked on: the front app, else the last app, else the one under the pointer.</summary>
    private static (RECT Work, uint Dpi) AreaFor(Engine e)
    {
        var target = GetForegroundWindow();
        if (target == 0 || Pid(target) == Environment.ProcessId || Front.IsShell(target)) target = e.LastApp;
        nint mon;
        if (target != 0 && IsWindow(target)) mon = MonitorFromWindow(target, MONITOR_DEFAULTTONEAREST);
        else { GetCursorPos(out var p); mon = MonitorFromPoint(p, MONITOR_DEFAULTTONEAREST); }
        var info = new MONITORINFO { cbSize = System.Runtime.InteropServices.Marshal.SizeOf<MONITORINFO>() };
        var work = GetMonitorInfoW(mon, ref info) ? info.rcWork : new RECT { Right = 1280, Bottom = 800 };
        uint dpi = 96;
        try { if (GetDpiForMonitor(mon, MDT_EFFECTIVE_DPI, out var x, out _) == 0 && x > 0) dpi = x; } catch (Exception ex) { Log("dpi", ex); }
        return (work, dpi);
    }

    /// <summary>Across the bottom of the work area, above the taskbar. Physical pixels, so every monitor scale works.</summary>
    private void Place((RECT Work, uint Dpi) area, bool force = false)
    {
        if (hwnd == 0) return;
        last = area;
        var w = area.Work;
        var height = (int)Math.Ceiling(StripDip * area.Dpi / 96.0);
        int x = w.Left, y = w.Bottom - height, width = w.Right - w.Left;
        var me = Rect(hwnd);
        if (!force && me.Left == x && me.Top == y && me.Right - me.Left == width && me.Bottom - me.Top == height)
        {
            // Same place: only make sure it is still above other top-most windows.
            SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            return;
        }
        SetWindowPos(hwnd, HWND_TOPMOST, x, y, width, height, SWP_NOACTIVATE);
    }

    public void Show(Engine e)
    {
        if (!e.Visible)
        {
            Hide();
            if (!e.Running) locked = null;
            return;
        }
        text.Text = e.Shown; text.FontFamily = Look.Font;
        foreach (var b in buttons.Children.OfType<Button>()) b.Content = T((bool)b.Tag ? "Yes" : "No");
        dot.Fill = e.Listening ? Brushes.IndianRed : e.Phase == Phase.Idle ? Look.Soft : Look.Accent;
        var asking = e.Question is not null && !e.Listening;
        buttons.Visibility = asking ? Visibility.Visible : Visibility.Collapsed;
        if (hwnd == 0) new WindowInteropHelper(this).EnsureHandle();
        if (asking != clickable) Restyle(asking);
        (RECT, uint) area;
        if (e.Running && locked is { } l) area = l;
        else
        {
            area = AreaFor(e);
            locked = e.Running ? area : null;
        }
        Place(area);
        if (!IsVisible) Show();
    }
}

/// <summary>The typed request box (the typed-box hotkey or the tray). It hands the request back to the app that was in front.</summary>
internal sealed class AskBox : Window
{
    private readonly TextBox box = new() { FontSize = 16, Padding = new Thickness(8), BorderThickness = new Thickness(0), Background = Brushes.Transparent, Foreground = Look.Ink, CaretBrush = Look.Ink, FontFamily = Look.Font };
    private readonly TextBlock hint = new() { Foreground = Look.Soft, FontSize = 12, Margin = new Thickness(8, 0, 8, 6), FontFamily = Look.Font };
    private nint target;

    /// <summary>The words and the app that was in front when the box opened.</summary>
    public event Action<string, nint>? Sent;

    public AskBox()
    {
        WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent; Topmost = true;
        ShowInTaskbar = false; ResizeMode = ResizeMode.NoResize; Width = 620; SizeToContent = SizeToContent.Height;
        WindowStartupLocation = WindowStartupLocation.CenterScreen; Title = T("Type a request");
        hint.Text = T("Type a request, then press Enter. Esc closes.");
        var stack = new StackPanel();
        stack.Children.Add(box); stack.Children.Add(hint);
        Content = new Border { Background = Look.Panel, CornerRadius = new CornerRadius(14), Padding = new Thickness(10), Child = stack };
        Deactivated += (_, _) => Hide();
        box.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Hide(); e.Handled = true; }
            else if (e.Key == Key.Enter && box.Text.Trim().Length > 0)
            {
                var t = box.Text.Trim();
                box.Clear();
                e.Handled = true;
                Sent?.Invoke(t, target);
            }
        };
    }

    /// <summary>Opens in front with the cursor in the box. <paramref name="app"/> is the app the request is for.</summary>
    public void Open(nint app)
    {
        target = app;
        Title = T("Type a request"); hint.Text = T("Type a request, then press Enter. Esc closes."); hint.FontFamily = box.FontFamily = Look.Font;
        Show();
        Activate();
        var me = new WindowInteropHelper(this).Handle;
        if (!IsActive && me != 0) Raise(me);
        box.Focus();
        Keyboard.Focus(box);
    }
}

/// <summary>
/// What hears the owner: the language, Gemini with a key, and the speech models on this PC. Only the buttons here start a download, never the talk key.
/// It follows <see cref="SpeechSetup.Changed"/> (worker threads).
/// </summary>
internal sealed class SpeechSetupPanel : StackPanel
{
    private static readonly SpeechEngine[] Engines = { SpeechEngine.Parakeet, SpeechEngine.SenseVoice, SpeechEngine.Whisper };
    private readonly Main main;
    private readonly Button listen = new() { HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 0, 0, 0), Padding = new Thickness(20, 10, 20, 10), FontWeight = FontWeights.SemiBold, Background = new SolidColorBrush(Color.FromRgb(0x5A, 0x3A, 0x1E)), BorderBrush = Look.Accent, Foreground = Brushes.White };
    private readonly TextBlock cloud = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 0) };
    private readonly PasswordBox key = new() { Padding = new Thickness(6, 4, 6, 4) };
    private readonly StackPanel keyRow = new();
    private readonly Button forget = new() { Content = T("Forget the key"), HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 8, 0, 0) };
    private readonly TextBlock state = new() { Foreground = Look.Soft, TextWrapping = TextWrapping.Wrap };
    private readonly TextBlock stage = new() { Foreground = Look.Soft, Margin = new Thickness(0, 6, 0, 0), TextWrapping = TextWrapping.Wrap };
    private readonly ProgressBar bar = new() { Height = 6, Minimum = 0, Maximum = 100, Margin = new Thickness(0, 8, 0, 0), Foreground = Look.Accent, Background = Look.Line, BorderThickness = new Thickness(0) };
    private readonly Button setup = new() { HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 10, 0, 0), BorderBrush = Look.Accent };
    private readonly Button cancel = new() { Content = T("Cancel"), HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 8, 0, 0) };
    private readonly WrapPanel whisperChips;
    private CancellationTokenSource? install;
    private string? keyProblem;

    public SpeechSetupPanel(Main main)
    {
        this.main = main;
        var s = main.Settings;
        listen.Click += (_, _) => main.ToggleHandsFree();
        Children.Add(listen);
        Children.Add(SettingsWindow.Note("Listens until you click again: here, on the tray icon, or with two quick taps of the talk key. Say “stop listening” to end it."));

        Children.Add(Label("I speak"));
        Children.Add(Pick(Languages.All.Select(l => (l.Id, l.Name)), s.Language, id => { s.Language = id; main.Save(); main.ApplyListening(); }));
        Children.Add(Label("and sometimes"));
        Children.Add(Pick(Languages.All.Select(l => (l.Id, l.Name)).Prepend(("", "nothing else")), s.Also, id => { s.Also = id; main.Save(); main.ApplyListening(); }));

        Children.Add(Head("Gemini listens (best, needs a free key)"));
        Children.Add(cloud);
        keyRow.Children.Add(Label("Gemini key (saved encrypted on this PC)"));
        keyRow.Children.Add(key);
        var row = new WrapPanel();
        var get = new Button { Content = T("Get a free key"), Margin = new Thickness(0, 8, 8, 0) };
        get.Click += (_, _) => Apps.Shell(GeminiSession.KeyPage);
        var save = new Button { Content = T("Save key"), Margin = new Thickness(0, 8, 0, 0), BorderBrush = Look.Accent };
        save.Click += async (_, _) => await SaveKey(save);
        row.Children.Add(get); row.Children.Add(save);
        keyRow.Children.Add(row);
        Children.Add(keyRow);
        forget.Click += (_, _) => { keyProblem = null; main.SetGeminiKey(null); Refresh(); };
        Children.Add(forget);
        var use = new CheckBox { Content = T("Let Gemini listen when a key is saved"), Foreground = Look.Ink, IsChecked = s.AiListening, Margin = new Thickness(0, 10, 0, 0) };
        use.Click += (_, _) => { s.AiListening = use.IsChecked == true; main.Save(); main.ApplyListening(); Refresh(); };
        Children.Add(use);
        Children.Add(SettingsWindow.Note("Your voice goes to Google while you talk, never between talks. Google does not offer Gemini in every place, such as mainland China and Hong Kong. The speech on this PC works everywhere."));

        Children.Add(Head("Speech on this PC"));
        Children.Add(SettingsWindow.Chips("engine", new[] { "Parakeet (English)", "SenseVoice (廣東話, 普通话, English)", "Whisper (small, English)" }, Array.IndexOf(Engines, SpeechSetup.Preferred), i =>
        {
            SpeechSetup.Preferred = Engines[i];
            s.Engine = SpeechModels.Word(Engines[i]);
            main.Save();
        }));
        whisperChips = SettingsWindow.Chips("speech", new[] { "Fast (base.en)", "More accurate (small.en)" }, s.Speech == "small.en" ? 1 : 0, i =>
        {
            s.Speech = i == 1 ? "small.en" : "base.en";
            SpeechSetup.WhisperModel = s.Speech;
            main.Save();
        });
        Children.Add(whisperChips);
        Children.Add(state);
        Children.Add(setup);
        Children.Add(bar);
        Children.Add(stage);
        Children.Add(cancel);
        Children.Add(SettingsWindow.Note("The voice never leaves this PC with these. They also take over when Gemini does not answer."));
        setup.Click += (_, _) => Start(SpeechSetup.Preferred);
        cancel.Click += (_, _) => SpeechSetup.Cancel();
        Loaded += (_, _) => { SpeechSetup.Changed -= OnChanged; SpeechSetup.Changed += OnChanged; Refresh(); };
        Unloaded += (_, _) => SpeechSetup.Changed -= OnChanged;
        Refresh();
    }

    private static TextBlock Label(string text) => new() { Text = T(text), Foreground = Look.Soft, Margin = new Thickness(0, 10, 0, 4) };
    private static TextBlock Head(string text) => new() { Text = T(text), FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 18, 0, 6) };

    private static ComboBox Pick(IEnumerable<(string Id, string Name)> items, string now, Action<string> changed)
    {
        var box = new ComboBox { HorizontalAlignment = HorizontalAlignment.Left, MinWidth = 180 };
        foreach (var (id, name) in items) { box.Items.Add(new ComboBoxItem { Content = T(name), Tag = id }); if (id == now) box.SelectedIndex = box.Items.Count - 1; }
        box.SelectionChanged += (_, _) => { if (box.SelectedItem is ComboBoxItem { Tag: string id }) changed(id); };
        return box;
    }

    /// <summary>Asks Google for its model list, which is free, before the key replaces anything.</summary>
    private async Task SaveKey(Button button)
    {
        var typed = key.Password.Trim();
        keyProblem = null;
        if (!GeminiSession.LooksLikeKey(typed)) { keyProblem = "That does not look like a Gemini key. It starts with AIza or AQ. and has no spaces."; Refresh(); return; }
        button.IsEnabled = false;
        try { await GeminiSession.Models(typed); }
        catch (BrainError e) when (e.Code == "api_key_rejected") { keyProblem = "Google did not accept this key."; }
        // No answer now says nothing about the key.
        catch (BrainError) { }
        finally { button.IsEnabled = true; }
        if (keyProblem is null) { key.Clear(); try { main.SetGeminiKey(typed); } catch (Exception e) { Log("save key", e); keyProblem = "The key could not be saved on this PC."; } }
        Refresh();
    }

    /// <summary>Called on worker threads.</summary>
    private void OnChanged() => Dispatcher.BeginInvoke(Refresh);

    /// <summary>Stops listening for changes; the window calls this when it closes.</summary>
    public void Detach() => SpeechSetup.Changed -= OnChanged;

    private async void Start(SpeechEngine engine)
    {
        install?.Dispose();
        install = new CancellationTokenSource();
        try
        {
            await SpeechSetup.StartInstall(engine, new Progress<SpeechProgress>(_ => Refresh()), install.Token);
        }
        catch (OperationCanceledException) { }
        catch (Exception e) when (e is DiveError) { }
        catch (Exception e) { Log("speech setup", e); }
        Refresh();
    }

    private static string EngineName(SpeechEngine e) => e switch { SpeechEngine.Parakeet => "Parakeet", SpeechEngine.SenseVoice => "SenseVoice", _ => "Whisper" };

    public void Refresh()
    {
        listen.Content = T(main.HandsFreeOn ? "Stop listening" : "Start listening");
        var has = main.HasGeminiKey;
        cloud.Text = T(keyProblem ?? (has ? main.Settings.AiListening ? "Gemini listens. A key is saved." : "A key is saved, but Gemini does not listen." : "No key yet."));
        cloud.Foreground = keyProblem is not null ? Look.Warn : has && main.Settings.AiListening ? Look.Good : Look.Soft;
        keyRow.Visibility = has ? Visibility.Collapsed : Visibility.Visible;
        forget.Visibility = has ? Visibility.Visible : Visibility.Collapsed;

        var st = SpeechSetup.Status;
        var pref = st.Preferred;
        var busy = st.Installing is not null;
        var errorText = busy ? null : st.Error;
        state.Text = T(errorText ?? (busy ? $"Setting up {EngineName(st.Installing!.Engine)}." : st.Active == pref ? $"{EngineName(pref)} is ready."
            : st.Active is { } a ? $"{EngineName(a)} is ready and is used until {EngineName(pref)} is set up."
            : $"{EngineName(pref)} is not set up yet."));
        state.Foreground = errorText is not null ? Look.Warn : st.Active is not null && !busy ? Look.Good : Look.Soft;

        setup.Content = T((errorText is null ? "Set up " : "Try again: ") + EngineName(pref) + " (" + SpeechSetup.SizeText(pref) + " download)");
        setup.Visibility = !busy && (!st.Has(pref) || errorText is not null) ? Visibility.Visible : Visibility.Collapsed;

        bar.Visibility = stage.Visibility = cancel.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;
        if (st.Installing is { } p)
        {
            bar.IsIndeterminate = p.Stage != SpeechStage.Downloading;
            bar.Value = p.Fraction * 100;
            stage.Text = T(p.Stage switch
            {
                SpeechStage.Downloading => $"Downloading {(int)(p.Fraction * 100)}%",
                SpeechStage.Checking => "Checking",
                SpeechStage.Unpacking => "Unpacking",
                SpeechStage.Loading => "Loading",
                SpeechStage.Ready => "Ready",
                _ => "Working",
            });
        }
        whisperChips.Visibility = pref == SpeechEngine.Whisper ? Visibility.Visible : Visibility.Collapsed;
    }
}

/// <summary>
/// Settings, and on first launch the welcome window: the AI model, the microphone, the talk key, the typed-box hotkey,
/// speech. Dark, in the pill's colours.
/// </summary>
internal sealed class SettingsWindow : Window
{
    private readonly Main main;
    private readonly bool welcome;
    public bool Welcome => welcome;
    private readonly AiPanel ai;
    private readonly TextBlock mic = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 2, 0, 0) };
    private readonly ComboBox micPick = new() { Margin = new Thickness(0, 8, 0, 0), HorizontalAlignment = HorizontalAlignment.Left, MinWidth = 280 };
    private bool fillingMics;
    private readonly TextBlock typed = new() { TextWrapping = TextWrapping.Wrap, Foreground = Look.Soft, Margin = new Thickness(0, 2, 0, 0) };
    private readonly TextBlock hooks = new() { TextWrapping = TextWrapping.Wrap, Foreground = Look.Warn, Margin = new Thickness(0, 12, 0, 0) };
    private readonly SpeechSetupPanel speech;

    public SettingsWindow(Main main, bool welcome)
    {
        this.main = main; this.welcome = welcome;
        var settings = main.Settings;
        Look.Dark(this);
        Title = T(welcome ? "Welcome to OpenGlide" : "OpenGlide settings");
        Width = 520; SizeToContent = SizeToContent.Height; ResizeMode = ResizeMode.CanMinimize;
        MaxHeight = SystemParameters.WorkArea.Height * 0.92;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        speech = new SpeechSetupPanel(main);
        var s = new StackPanel { Margin = new Thickness(24, 18, 24, 22) };

        if (welcome)
        {
            s.Children.Add(new TextBlock { Text = T("Welcome to OpenGlide"), FontSize = 22, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 0, 0, 6) });
            s.Children.Add(Note("Hold a key, say what you want done on this PC, let go. Or click once and just talk. Check these once, then you are set."));
        }

        var aiCard = Card("AI model");
        ai = new AiPanel(main);
        aiCard.Children.Add(ai);
        s.Children.Add(aiCard.Parent as UIElement);

        var speechCard = Card("Listening");
        speechCard.Children.Add(speech);
        s.Children.Add(speechCard.Parent as UIElement);

        var micCard = Card("Microphone");
        micCard.Children.Add(mic);
        micCard.Children.Add(micPick);
        micPick.SelectionChanged += (_, _) =>
        {
            if (fillingMics || micPick.SelectedItem is not ComboBoxItem { Tag: var tag }) return;
            main.SetMic(tag as string);
        };
        var privacy = new Button { Content = T("Open microphone privacy settings"), HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 8, 0, 0) };
        privacy.Click += (_, _) => Apps.Shell("ms-settings:privacy-microphone");
        micCard.Children.Add(privacy);
        s.Children.Add(micCard.Parent as UIElement);


        var talkCard = Card("Talk key");
        var keys = Desktop.TalkKeys.ToList();
        var main4 = keys.Take(4).ToList();
        var fkeys = keys.Skip(4).ToList();
        var fPick = new ComboBox { Width = 120, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 4, 0, 0) };
        foreach (var k in fkeys) fPick.Items.Add(new ComboBoxItem { Content = k.Name, Tag = k.Id });
        var current = fkeys.FindIndex(k => k.Id == settings.Hotkey);
        fPick.SelectedIndex = Math.Max(0, current);
        fPick.Visibility = current >= 0 ? Visibility.Visible : Visibility.Collapsed;
        fPick.SelectionChanged += (_, _) =>
        {
            if (fPick.SelectedItem is ComboBoxItem { Tag: string id } && fPick.IsVisible) { settings.Hotkey = id; main.Save(); }
        };
        void PickTalk(Desktop.TalkKey k) { settings.Hotkey = k.Id; main.Save(); }
        var names = main4.Select(k => Capital(k.Name)).Append("Other key").ToArray();
        talkCard.Children.Add(Chips("talk", names, current >= 0 ? 4 : main4.FindIndex(k => k.Id == settings.Hotkey), i =>
        {
            if (i < 4) { fPick.Visibility = Visibility.Collapsed; PickTalk(main4[i]); }
            else { fPick.Visibility = Visibility.Visible; PickTalk(fkeys[Math.Max(0, fPick.SelectedIndex)]); }
        }));
        talkCard.Children.Add(fPick);
        talkCard.Children.Add(Note("Hold it and speak, let go to send. Tap it twice to keep listening. Caps Lock, the Copilot key and F13 to F24 stop doing their usual job while chosen."));
        s.Children.Add(talkCard.Parent as UIElement);

        var typeCard = Card("Typed box");
        var combos = Desktop.TypeCombos.ToList();
        typeCard.Children.Add(Chips("typed", combos.Select(c => c.Name).ToArray(), combos.FindIndex(c => c.Id == settings.TypeHotkey), i =>
        {
            settings.TypeHotkey = combos[i].Id;
            main.Save();
        }));
        typeCard.Children.Add(typed);
        s.Children.Add(typeCard.Parent as UIElement);

        if (!welcome)
        {
            var modeCard = Card("When to ask");
            modeCard.Children.Add(Chips("mode", new[] { "Ask before risky steps", "Never ask" }, settings.Asks ? 0 : 1, i => { settings.Asks = i == 0; main.Save(); }));
            modeCard.Children.Add(Note("Password fields and dangerous commands are refused in both modes."));
            s.Children.Add(modeCard.Parent as UIElement);

            var workCard = Card("While it works");
            CheckBox Switch(string text, bool on, Action<bool> set)
            {
                var box = new CheckBox { Content = T(text), Foreground = Look.Ink, IsChecked = on, Margin = new Thickness(0, 2, 0, 4) };
                box.Click += (_, _) => { set(box.IsChecked == true); main.Save(); };
                return box;
            }
            workCard.Children.Add(Switch("Talking stops what it is doing", settings.TakesOver, on => settings.TakesOver = on));
            workCard.Children.Add(Switch("Show the bar only when needed", settings.Quiet, on => settings.Quiet = on));
            workCard.Children.Add(Note("The bar then shows while you hold the key, for answers, questions and problems, not for every step."));
            s.Children.Add(workCard.Parent as UIElement);
        }

        var startCard = Card("Startup");
        var start = new CheckBox { Content = T("Start at login"), Foreground = Look.Ink, IsChecked = Login.Available && settings.StartAtLogin && !Login.TurnedOffInWindows, IsEnabled = Login.Available };
        start.Checked += (_, _) => { settings.StartAtLogin = true; Login.Allow(); Login.Apply(true); main.Save(); };
        start.Unchecked += (_, _) => { settings.StartAtLogin = false; Login.Apply(false); main.Save(); };
        startCard.Children.Add(start);
        startCard.Children.Add(Note("OpenGlide opens in the tray when you sign in to Windows."));
        s.Children.Add(startCard.Parent as UIElement);

        // In both languages, so that anybody who cannot read the window finds it.
        var tongueCard = Card(Now == English ? "Interface language · 介面語言 · 界面语言" : T("Interface language") + " · Interface language");
        tongueCard.Children.Add(Chips("tongue", Choices.Select(c => c.Name).ToArray(), Math.Max(0, Choices.ToList().FindIndex(c => c.Id == settings.Interface)), i => main.SetInterface(Choices[i].Id)));
        s.Children.Insert(welcome ? 2 : 0, (UIElement)tongueCard.Parent);

        if (!welcome) s.Children.Add(UpdateCard.Build(main.Updater));
        s.Children.Add(hooks);

        var bottom = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 16, 0, 0) };
        if (!welcome)
        {
            var logs = new Button { Content = T("Open logs folder") };
            logs.Click += (_, _) => main.OpenLogs();
            bottom.Children.Add(logs);
        }
        else
        {
            var done = new Button { Content = T("Done"), Padding = new Thickness(22, 7, 22, 7), BorderBrush = Look.Accent };
            done.Click += (_, _) => { settings.Welcomed = true; main.Save(); Close(); };
            bottom.Children.Add(done);
        }
        s.Children.Add(bottom);

        Content = new ScrollViewer { Content = s, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled };
        // The microphone list changes rarely: read it when the window opens or comes back, not on every pill update.
        Activated += (_, _) => RefreshMic();
        Closed += (_, _) => speech.Detach();
        RefreshMic();
        Refresh();
    }

    private void RefreshMic()
    {
        List<MicDevice> devices = new();
        try { devices = main.MicDevices(); } catch (Exception ex) { Log("mic list", ex); }
        var count = devices.Count;
        fillingMics = true;
        try
        {
            micPick.Items.Clear();
            micPick.Items.Add(new ComboBoxItem { Content = T("Windows default"), Tag = null });
            foreach (var d in devices) micPick.Items.Add(new ComboBoxItem { Content = d.Name, Tag = d.Id });
            var saved = main.Settings.MicDevice;
            var at = saved is null ? 0 : micPick.Items.Cast<ComboBoxItem>().ToList().FindIndex(i => i.Tag as string == saved);
            micPick.SelectedIndex = Math.Max(0, at);
        }
        finally { fillingMics = false; }
        micPick.Visibility = count == 0 ? Visibility.Collapsed : Visibility.Visible;
        mic.Text = T(count switch
        {
            0 => "No microphone found. Plug one in, or let desktop apps use the microphone in Windows Settings, Privacy, Microphone.",
            1 => "1 microphone found.",
            _ => $"{count} microphones found.",
        });
        mic.Foreground = count == 0 ? Look.Warn : Look.Good;
    }

    private static string Capital(string s) => s.Length == 0 ? s : char.ToUpperInvariant(s[0]) + s[1..];

    /// <summary>A rounded card with a heading. Returns the inner stack; its parent is the card.</summary>
    private static StackPanel Card(string head)
    {
        var inner = new StackPanel();
        inner.Children.Add(new TextBlock { Text = T(head), FontWeight = FontWeights.SemiBold, FontSize = 14, Margin = new Thickness(0, 0, 0, 8) });
        _ = new Border { Background = Look.Card, BorderBrush = Look.Line, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(12), Padding = new Thickness(16, 12, 16, 14), Margin = new Thickness(0, 12, 0, 0), Child = inner };
        return inner;
    }

    public static TextBlock Note(string t) => new() { Text = T(t), Foreground = Look.Soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 0) };

    /// <summary>One choice as a row of chips. Chips with the same group name share one selection, even across rows.</summary>
    public static WrapPanel Chips(string group, string[] items, int selected, Action<int> changed)
    {
        var panel = new WrapPanel();
        for (int i = 0; i < items.Length; i++)
        {
            var n = i;
            var r = new RadioButton { Content = T(items[i]), GroupName = "openglide-" + group, IsChecked = i == selected };
            if (Look.Chip is { } style) r.Style = style; else r.Margin = new Thickness(0, 0, 12, 6);
            if (Look.Chip is null) r.Foreground = Look.Ink;
            r.Checked += (_, _) => changed(n);
            panel.Children.Add(r);
        }
        return panel;
    }

    public void Refresh()
    {
        ai.Refresh();
        typed.Text = T(main.TypeComboText);
        hooks.Text = T(main.HooksProblem ?? "");
        hooks.Visibility = main.HooksProblem is null ? Visibility.Collapsed : Visibility.Visible;
        speech.Refresh();
    }

    /// <summary>Brings the window in front, even when another app has the focus.</summary>
    public void Bring()
    {
        if (!IsVisible) Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Activate();
        var me = new WindowInteropHelper(this).Handle;
        if (me != 0 && GetForegroundWindow() != me) Raise(me);
    }
}

/// <summary>The icon in the notification area.</summary>
internal sealed class Tray : IDisposable
{
    private readonly Forms.NotifyIcon icon;
    private readonly Drawing.Icon image;
    private readonly Drawing.Icon live;
    private readonly Forms.ToolStripMenuItem hint, listen, typeItem, problem;
    private readonly Forms.ToolStripMenuItem update = new("") { Visible = false };
    private readonly Forms.ToolStripSeparator updateGap = new() { Visible = false };
    private Action? onUpdate;
    private string updateText = "";
    private readonly List<(Forms.ToolStripMenuItem Item, string English)> plain = new();

    private Forms.ToolStripMenuItem Plain(Forms.ToolStripMenuItem item, string english) { plain.Add((item, english)); item.Text = T(english); return item; }

    /// <summary>The menu in the language that was just chosen. <see cref="SetText"/> does the lines that change.</summary>
    public void Relabel()
    {
        foreach (var (item, english) in plain) item.Text = T(english);
        update.Text = T(updateText);
    }

    /// <summary>A left click on the icon starts and stops listening. The menu has the rest.</summary>
    public Tray(Action type, Action toggle, Action settings, Action logs, Action quit)
    {
        var menu = new Forms.ContextMenuStrip();
        hint = new Forms.ToolStripMenuItem("") { Enabled = false };
        problem = new Forms.ToolStripMenuItem("") { Enabled = false, Visible = false };
        update.Click += (_, _) => onUpdate?.Invoke();
        menu.Items.Add(update);
        menu.Items.Add(updateGap);
        menu.Items.Add(hint);
        menu.Items.Add(Plain(new Forms.ToolStripMenuItem { Enabled = false }, "Any click or key press stops it"));
        menu.Items.Add(problem);
        menu.Items.Add(new Forms.ToolStripSeparator());
        listen = new Forms.ToolStripMenuItem(T("Start listening"), null, (_, _) => toggle());
        menu.Items.Add(listen);
        typeItem = new Forms.ToolStripMenuItem(T("Type a request"), null, (_, _) => type());
        menu.Items.Add(typeItem);
        menu.Items.Add(Plain(new Forms.ToolStripMenuItem("", null, (_, _) => settings()), "Open settings"));
        menu.Items.Add(Plain(new Forms.ToolStripMenuItem("", null, (_, _) => logs()), "Open logs"));
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(Plain(new Forms.ToolStripMenuItem("", null, (_, _) => quit()), "Quit OpenGlide"));
        image = Load();
        live = Dotted(image);
        icon = new Forms.NotifyIcon { Text = "OpenGlide", Icon = image, ContextMenuStrip = menu, Visible = true };
        icon.MouseClick += (_, e) => { if (e.Button == Forms.MouseButtons.Left) toggle(); };
    }

    /// <summary>The icon has a red dot while the microphone is on.</summary>
    public void Listening(bool on) => icon.Icon = on ? live : image;

    private static Drawing.Icon Dotted(Drawing.Icon plain)
    {
        using var bmp = plain.ToBitmap();
        using (var g = Drawing.Graphics.FromImage(bmp))
        {
            g.SmoothingMode = Drawing.Drawing2D.SmoothingMode.AntiAlias;
            using var red = new Drawing.SolidBrush(Drawing.Color.FromArgb(240, 60, 60));
            var d = bmp.Width * 0.5f;
            g.FillEllipse(red, bmp.Width - d, bmp.Height - d, d, d);
        }
        var handle = bmp.GetHicon();
        try { using var borrowed = Drawing.Icon.FromHandle(handle); return (Drawing.Icon)borrowed.Clone(); }
        finally { DestroyIcon(handle); }
    }

    /// <summary>Updates the menu with the real keys, and a line when something does not work.</summary>
    public void SetText(string talkName, string? typeCombo, string? trouble, bool listening)
    {
        hint.Text = T(listening ? "Listening: just talk" : $"Hold {talkName} and speak");
        listen.Text = T(listening ? "Stop listening" : "Start listening");
        typeItem.Text = T(typeCombo is null ? "Type a request" : $"Type a request ({typeCombo})");
        problem.Text = trouble is null ? "" : Clip(T(trouble), 90);
        problem.Visible = trouble is not null;
        icon.Text = T(trouble is null ? listening ? "OpenGlide is listening. Click to stop" : "OpenGlide. Click to start listening" : "OpenGlide: something needs a look");
    }

    /// <summary>"Update available: vX" at the top of the menu, or nothing.</summary>
    public void ShowUpdate(string? text, Action click)
    {
        onUpdate = click;
        updateText = text ?? "";
        update.Text = T(updateText);
        update.Visible = updateGap.Visible = text is not null;
    }

    private static string Clip(string s, int n) => s.Length <= n ? s : s[..(n - 3)] + "...";

    /// <summary>The app icon in every size Windows asks for. Drawn by hand only when the resource is missing.</summary>
    private static Drawing.Icon Load()
    {
        try
        {
            using var stream = typeof(Tray).Assembly.GetManifestResourceStream("OpenGlide.ico");
            if (stream is not null) return new Drawing.Icon(stream, Forms.SystemInformation.SmallIconSize);
        }
        catch (Exception e) { Log("tray icon", e); }
        return Draw();
    }

    /// <summary>The app mark (five grey bars and a white dot on a black tile, as in OpenGlide.ico), at 32 pixels.
    /// The handle from GetHicon is copied into a managed icon and then freed.</summary>
    private static Drawing.Icon Draw()
    {
        using var bmp = new Drawing.Bitmap(32, 32);
        using (var g = Drawing.Graphics.FromImage(bmp))
        {
            g.SmoothingMode = Drawing.Drawing2D.SmoothingMode.AntiAlias;
            g.Clear(Drawing.Color.Transparent);
            // The icon's own numbers, in its 1024-pixel square: tile from 100 to 924.
            float S(float v) => (v - 100) * 32f / 824f;
            using (var tile = new Drawing.Drawing2D.GraphicsPath())
            {
                const float r = 7f;
                tile.AddArc(0, 0, r * 2, r * 2, 180, 90); tile.AddArc(32 - r * 2, 0, r * 2, r * 2, 270, 90);
                tile.AddArc(32 - r * 2, 32 - r * 2, r * 2, r * 2, 0, 90); tile.AddArc(0, 32 - r * 2, r * 2, r * 2, 90, 90);
                tile.CloseFigure();
                using var black = new Drawing.SolidBrush(Drawing.Color.FromArgb(12, 12, 12));
                g.FillPath(black, tile);
            }
            using var grey = new Drawing.SolidBrush(Drawing.Color.FromArgb(107, 107, 107));
            foreach (var (x, top, bottom) in new (float, float, float)[] { (216, 447, 576), (345, 370, 653), (473, 228, 512), (603, 370, 653), (731, 447, 576) })
            {
                float w = 77 * 32f / 824f;
                using var bar = new Drawing.Drawing2D.GraphicsPath();
                bar.AddArc(S(x), S(top), w, w, 180, 180); bar.AddArc(S(x), S(bottom) - w, w, w, 0, 180); bar.CloseFigure();
                g.FillPath(grey, bar);
            }
            using var dot = new Drawing.SolidBrush(Drawing.Color.FromArgb(248, 248, 246));
            g.FillEllipse(dot, S(428), S(621), 168 * 32f / 824f, 168 * 32f / 824f);
        }
        var handle = bmp.GetHicon();
        try
        {
            using var borrowed = Drawing.Icon.FromHandle(handle);
            return (Drawing.Icon)borrowed.Clone();
        }
        finally { DestroyIcon(handle); }
    }

    public void Dispose()
    {
        try
        {
            icon.Visible = false;
            icon.Dispose();
            image.Dispose();
            live.Dispose();
        }
        catch (Exception e) { Log("tray", e); }
    }
}
