using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;
using OpenGlide.Core;

namespace OpenGlide.App;

/// <summary>The languages OpenGlide's own rules know words of. Gemini gets the code; the speech models on this PC find the language by themselves.</summary>
internal static class Languages
{
    public static readonly IReadOnlyList<(string Id, string Name)> All = new[]
    {
        ("en-US", "English (US)"), ("en-GB", "English (UK)"), ("yue-Hant-HK", "廣東話"), ("cmn-Hant-TW", "國語"), ("cmn-Hans-CN", "普通话"),
    };
    public static bool Chinese(string id) => id.StartsWith("yue", StringComparison.Ordinal) || id.StartsWith("cmn", StringComparison.Ordinal);
    /// <summary>From the language of Windows.</summary>
    public static string Default => System.Globalization.CultureInfo.InstalledUICulture.Name.ToLowerInvariant() switch
    {
        "zh-hk" or "zh-mo" => "yue-Hant-HK", "zh-tw" => "cmn-Hant-TW", "en-gb" => "en-GB",
        var n when n.StartsWith("zh", StringComparison.Ordinal) => "cmn-Hans-CN", _ => "en-US",
    };
}

/// <summary>The owner's choices, in %AppData%\OpenGlide\settings.json. No keys, no text the owner said.</summary>
internal sealed class Settings
{
    /// <summary>True: risky steps ask first. False: nothing asks. Password fields and dangerous shell text stay refused in both.</summary>
    [JsonPropertyName("asks")] public bool Asks { get; set; } = true;
    /// <summary>The talk key: an id from <see cref="Desktop.TalkKeys"/>. Right Alt is AltGr on many layouts, so right Ctrl is the default.</summary>
    [JsonPropertyName("hotkey")] public string Hotkey { get; set; } = Desktop.DefaultTalkKey;
    /// <summary>The typed-box hotkey: an id from <see cref="Desktop.TypeCombos"/>.</summary>
    [JsonPropertyName("typeHotkey")] public string TypeHotkey { get; set; } = Desktop.TypeCombos[0].Id;
    /// <summary>The welcome window was closed with Done once.</summary>
    [JsonPropertyName("welcomed")] public bool Welcomed { get; set; }
    /// <summary>"base.en" or "small.en".</summary>
    [JsonPropertyName("speech")] public string Speech { get; set; } = "base.en";
    /// <summary>What hears the owner on this PC: "parakeet" (English), "sensevoice" (Cantonese, Mandarin, English, Japanese, Korean) or "whisper".</summary>
    [JsonPropertyName("engine")] public string Engine { get; set; } = SpeechModels.Word(Languages.Chinese(Languages.Default) ? SpeechEngine.SenseVoice : SpeechEngine.Parakeet);
    /// <summary>Gemini hears the owner when a Gemini key is saved. Off: the voice never leaves this PC.</summary>
    [JsonPropertyName("aiListening")] public bool AiListening { get; set; } = true;
    /// <summary>The language the owner speaks, and a second one they mix in (or empty). From <see cref="Languages.All"/>.</summary>
    [JsonPropertyName("language")] public string Language { get; set; } = Languages.Default;
    [JsonPropertyName("also")] public string Also { get; set; } = Languages.Default.StartsWith("en", StringComparison.Ordinal) ? "" : "en-US";
    /// <summary>The language of OpenGlide's own texts: an id from <see cref="Tongue.Choices"/>. Empty: the same as Windows.</summary>
    [JsonPropertyName("interface")] public string Interface { get; set; } = "";
    /// <summary>The bar at the bottom shows only while the owner talks, for answers, questions and problems, not for every step.</summary>
    [JsonPropertyName("quiet")] public bool Quiet { get; set; } = true;
    /// <summary>New words end the work that runs. Off: they wait until it is done.</summary>
    [JsonPropertyName("takesOver")] public bool TakesOver { get; set; } = true;
    /// <summary>The microphone's device id, or null for the Windows default.</summary>
    [JsonPropertyName("micDevice")] public string? MicDevice { get; set; }
    /// <summary>The AI: the Claude plan, a local model or an API key. The key itself is in <see cref="Secrets"/>. ChatGPT is not on Windows yet.</summary>
    [JsonPropertyName("model")] public ModelChoice Model { get; set; } = new(ModelKind.Claude);
    /// <summary>Open OpenGlide when the owner signs in to Windows. On by default.</summary>
    [JsonPropertyName("startAtLogin")] public bool StartAtLogin { get; set; } = true;
    /// <summary>Ask GitHub once a day for a newer OpenGlide. On by default.</summary>
    [JsonPropertyName("checkUpdates")] public bool CheckUpdates { get; set; } = true;

    public static string Folder => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "OpenGlide");
    public static string LocalFolder => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "OpenGlide");
    private static string File => Path.Combine(Folder, "settings.json");
    private static readonly JsonSerializerOptions Options = new() { WriteIndented = true };

    public string HotkeyName => Desktop.Talk(Hotkey).Name;

    public static Settings Load()
    {
        try
        {
            if (System.IO.File.Exists(File) && JsonSerializer.Deserialize<Settings>(System.IO.File.ReadAllText(File), Options) is { } s)
            {
                if (!Desktop.TalkKeys.Any(k => k.Id == s.Hotkey)) s.Hotkey = Desktop.DefaultTalkKey;
                if (!Desktop.TypeCombos.Any(c => c.Id == s.TypeHotkey)) s.TypeHotkey = Desktop.TypeCombos[0].Id;
                s.Engine = SpeechModels.Word(SpeechModels.Engine(s.Engine));
                if (!Languages.All.Any(l => l.Id == s.Language)) s.Language = Languages.Default;
                if (s.Also is null || s.Also.Length > 0 && !Languages.All.Any(l => l.Id == s.Also)) s.Also = "";
                if (!Tongue.Choices.Any(c => c.Id == s.Interface)) s.Interface = "";
                if (s.Speech is not ("base.en" or "small.en")) s.Speech = "base.en";
                // ChatGPT is not ported, so a saved choice of it falls back to the Claude plan.
                if (s.Model is null || s.Model.Kind == ModelKind.ChatGpt) s.Model = new ModelChoice(ModelKind.Claude);
                return s;
            }
        }
        catch (Exception e) { Native.Log("settings", e); }
        return new Settings();
    }

    public void Save()
    {
        try
        {
            Directory.CreateDirectory(Folder);
            var temp = File + ".tmp";
            System.IO.File.WriteAllText(temp, JsonSerializer.Serialize(this, Options));
            System.IO.File.Move(temp, File, true);
        }
        catch (Exception e) { Native.Log("save settings", e); }
    }
}
