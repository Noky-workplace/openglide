using System.Text.RegularExpressions;

namespace OpenGlide.Core;

/// <summary>
/// The language of OpenGlide's own texts: English, Traditional or Simplified Chinese. The code, the log and the AI keep the English text; only what the
/// owner sees goes through <see cref="T"/>, right before it shows. A text without a translation stays English.
/// </summary>
public static class Tongue
{
    public const string English = "en", Traditional = "zh-Hant", Simplified = "zh-Hans";
    /// <summary>The choices in settings. Empty: the same as Windows.</summary>
    public static readonly IReadOnlyList<(string Id, string Name)> Choices = new[] { ("", "Same as Windows"), (English, "English"), (Traditional, "繁體中文"), (Simplified, "简体中文") };

    public static string Now { get; private set; } = English;

    /// <summary>A choice from settings, or the display language of Windows, such as "zh-HK".</summary>
    public static void Use(string? choice, string windows) => Now = choice is English or Traditional or Simplified ? choice : From(windows);

    public static string From(string culture)
    {
        var c = culture.ToLowerInvariant();
        if (c != "zh" && !c.StartsWith("zh-", StringComparison.Ordinal)) return English;
        if (c.Contains("hans")) return Simplified;
        return c.Contains("hant") || c.EndsWith("-hk", StringComparison.Ordinal) || c.EndsWith("-mo", StringComparison.Ordinal) || c.EndsWith("-tw", StringComparison.Ordinal) ? Traditional : Simplified;
    }

    /// <summary>The text in the owner's language.</summary>
    public static string T(string english) => Now == English ? english : In(english, Now) ?? english;

    private static readonly Dictionary<string, TongueWords.Row> Whole = TongueWords.All.Where(r => !r.English.Contains('{')).ToDictionary(r => r.English);
    /// <summary>Texts with a name or a number inside: {0} stays as it is, {~0} is itself one of our texts.</summary>
    private static readonly List<(Regex Pattern, TongueWords.Row Row)> Shapes = TongueWords.All.Where(r => r.English.Contains('{'))
        .Select(r => (new Regex("^" + Regex.Replace(Regex.Escape(r.English), @"\\\{(~?)(\d)}", m => $"(?<{(m.Groups[1].Length > 0 ? "t" : "v")}{m.Groups[2].Value}>.+?)") + "$", RegexOptions.CultureInvariant | RegexOptions.Singleline), r)).ToList();

    /// <summary>The translation, or null when there is none.</summary>
    public static string? In(string english, string tongue)
    {
        if (Whole.TryGetValue(english, out var row)) return Pick(row, tongue);
        foreach (var (pattern, shape) in Shapes)
        {
            if (pattern.Match(english) is not { Success: true } m) continue;
            var text = Pick(shape, tongue);
            foreach (var name in pattern.GetGroupNames().Where(n => n.Length == 2 && n[0] is 't' or 'v'))
            {
                var part = m.Groups[name].Value;
                text = Put(text, "{" + name[1] + "}", name[0] == 't' ? In(part, tongue) ?? part : part);
            }
            return text;
        }
        return null;
    }

    /// <summary>The translations have a space around a name, as between Chinese and Latin letters. Between two Chinese characters there is none.</summary>
    private static string Put(string text, string slot, string part)
    {
        if (part.Length > 0 && Han.Has(part[..1])) text = text.Replace(" " + slot, slot, StringComparison.Ordinal);
        if (part.Length > 0 && Han.Has(part[^1..])) text = text.Replace(slot + " ", slot, StringComparison.Ordinal);
        return text.Replace(slot, part, StringComparison.Ordinal);
    }

    private static string Pick(TongueWords.Row r, string tongue) => tongue == Simplified ? r.Simplified : r.Traditional;
}
