using System.Text;
using System.Text.RegularExpressions;

namespace OpenGlide.Core;

/// <summary>Chinese, Cantonese and Mandarin, in Traditional and Simplified characters. It has no spaces, so whole-word rules do not work on it.</summary>
public static class Han
{
    private static bool Is(int c) => c is >= 0x3400 and <= 0x9FFF or >= 0xF900 and <= 0xFAFF or >= 0x20000 and <= 0x323AF;
    public static bool Has(string s) => s.EnumerateRunes().Any(r => Is(r.Value));

    /// <summary>Two halves of a sentence, joined as they are written: no space between two Chinese characters.</summary>
    public static string Join(string a, string b)
    {
        if (a.Length == 0 || b.Length == 0) return a + b;
        Rune.DecodeLastFromUtf16(a, out var x, out _);
        Rune.DecodeFromUtf16(b, out var y, out _);
        return a + (Is(x.Value) && Is(y.Value) || "，。！？、；：".Contains(a[^1]) ? "" : " ") + b;
    }

    /// <summary>The words of a text, with every Chinese character on its own, to compare two readings.</summary>
    public static List<string> Words(string s)
    {
        var list = new List<string>();
        foreach (var w in OpenTalk.Key(s).Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            if (!Has(w)) { list.Add(w); continue; }
            foreach (var r in w.EnumerateRunes()) list.Add(r.ToString());
        }
        return list;
    }

    /// <summary>How many words a text has. Two Chinese characters are about one word.</summary>
    public static int Count(string s)
    {
        var words = Words(s);
        var han = words.Count(Has);
        return words.Count - han + (han + 1) / 2;
    }

    /// <summary>Slips of SenseVoice in short orders: 搵 (find) written as 穩, a comma after 咗, and Safari between Chinese words. The same as Han.mend on the Mac.</summary>
    public static string Mend(string s)
    {
        if (!Has(s)) return s;
        s = Regex.Replace(s, "(^|[，。,]|幫我|帮我|然後|然后)(?:穩|稳|揾)(?=下)", "$1搵");
        s = Regex.Replace(s, "咗，(?=呢|這|这|個|个|佢)", "咗");
        // Chinese characters count as letters here, so \b would not see the edge of "sa three".
        return Regex.Replace(s, "(?<![A-Za-z])sa ?(?:three|free|fari|far)(?![A-Za-z])", "Safari", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
    }

    private static readonly string[] Polite = { "唔該晒", "唔該", "麻煩你", "麻烦你", "請你", "请你", "麻煩", "麻烦", "請", "请" };

    /// <summary>Without the endings and the politeness that only colour a sentence: "唔該停啦" is "停", and so is "停停停".</summary>
    public static string Bare(string key)
    {
        if (!Has(key)) return key;
        var s = key;
        foreach (var p in Polite) if (s.StartsWith(p, StringComparison.Ordinal) && s.Length > p.Length) { s = s[p.Length..].TrimStart(); break; }
        while (s.Length > 1 && "啦喇呀啊吧嘞咯嘛呢嘅啫添先了 ".Contains(s[^1])) s = s[..^1];
        for (var n = 1; n <= 3; n++)
            if (s.Length > n && s.Length % n == 0 && string.Concat(Enumerable.Repeat(s[..n], s.Length / n)) == s) return s[..n];
        return s;
    }
}
