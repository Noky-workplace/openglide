using System.Text.RegularExpressions;

namespace OpenGlide.Core;

/// <summary>
/// Orders about more than one thing: "delete them", after "Both A and B are on screen. Delete them?". A quick AI may do the first one and write done.
/// Its first done is not believed for these: it gets a fresh look at the screen, and again after every new step, until nothing is left to do.
/// The twin of Several.swift.
/// </summary>
public static class Several
{
    /// <summary>Looks after a done. A long list needs one more each time something was left.</summary>
    public const int Most = 12;
    /// <summary>A question is only half of an order when the answer comes soon, in seconds.</summary>
    public const double Recent = 180;

    public const string Note = "check: the owner meant more than one thing. Compare the owner's words, your question to them and the steps already done with the screen now. If any of the things is still not done, do it now, the same way as the first. Never repeat or undo one that is done, and add nothing else. Only when each is done, write done. If one cannot be done, say in one short sentence which one is left, then done";

    private const string Counts = "two|three|four|five|six|seven|eight|nine|ten|[2-9]|[1-9][0-9]";
    private static readonly Regex Things = new(@"\b(them|those|these|both|everything|each|all|every|(?:" + Counts + @") (?!times\b|minutes\b|seconds\b|hours\b|days\b|weeks\b|percent\b|o ?clock\b|pages\b)[a-z]+s)\b", RegexOptions.CultureInvariant);
    /// <summary>Not about several things: how often something happens, or a way of speaking.</summary>
    private static readonly Regex Ways = new(@"\b(all (?:the )?(?:way|right|good|day|night|time)|(?:at|after|first of|above|that ?s|that is|thats) all|every (?:single )?(?:time|day|days|week|weeks|month|months|year|years|hour|hours|minute|minutes|morning|night|evening|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|each time|all day)\b", RegexOptions.CultureInvariant);
    private static readonly string[] Chinese = { "全部", "所有", "佢哋", "他們", "他们", "她們", "她们", "它們", "它们", "呢啲", "嗰啲", "這些", "这些", "那些", "每個", "每个", "兩個", "两个", "三個", "三个", "晒" };

    /// <param name="question">What OpenGlide asked right before, when these words may be its answer.</param>
    public static bool Meant(string request, string? question = null) =>
        Says(request) || (question is not null && Asks(question) && Short(request) && Says(question));

    private static bool Says(string text) => Things.IsMatch(Ways.Replace(Router.Key(text), " ")) || Chinese.Any(text.Contains);
    private static bool Asks(string q) => q.Contains('?') || q.Contains('？');
    /// <summary>"Yes", "yes do it", "delete the whole series forever", but not a new long order.</summary>
    private static bool Short(string text) => text.Length <= 60 && text.Split(' ', StringSplitOptions.RemoveEmptyEntries).Length <= 8;

    private static readonly Regex Remove = new(@"\b(delete|deletes|deleting|remove|removes|removing|erase|trash|wipe|discard|get rid of|unsubscribe|clear out)\b", RegexOptions.CultureInvariant);
    private static readonly string[] RemoveChinese = { "刪", "删", "移除", "清除", "清空", "抹走", "剷走" };

    /// <summary>The order takes something away for good, or may. Then the stronger AI chooses, because a wrong choice cannot be undone.</summary>
    public static bool Removes(string request, string? question = null)
    {
        static bool Hit(string t) => Remove.IsMatch(Router.Key(t)) || RemoveChinese.Any(t.Contains);
        return Hit(request) || (question is not null && Asks(question) && Short(request) && Hit(question));
    }
}
