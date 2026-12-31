using System.Runtime.CompilerServices;
using System.Threading.Channels;

namespace OpenGlide.Core;

/// <summary>
/// The same question sometimes takes an AI 0.7 seconds and sometimes 4.7. When the first answer hangs, a second session is asked too, and the first
/// one that writes a line leads to the end. Two answers are never mixed. The twin of Hedge.swift.
/// </summary>
public static class Hedge
{
    /// <summary>Time without a line before the second one is asked.</summary>
    public static readonly TimeSpan After = TimeSpan.FromSeconds(1.8);
    /// <summary>The strong AI may think longer before the quick one steps in.</summary>
    public static readonly TimeSpan Careful = TimeSpan.FromSeconds(4);

    private readonly record struct Said(int From, string? Line, Exception? Error, bool Over, bool Late);

    /// <param name="second">Asked once when nothing came in time, or at once when the first one failed. Null when there is nobody else.</param>
    /// <param name="won">Tells which one leads: true for the second.</param>
    public static async IAsyncEnumerable<string> Race(Func<CancellationToken, IAsyncEnumerable<string>> first, Func<CancellationToken, IAsyncEnumerable<string>?> second,
        TimeSpan after, Action<bool>? won = null, [EnumeratorCancellation] CancellationToken token = default)
    {
        var said = Channel.CreateUnbounded<Said>();
        using var all = CancellationTokenSource.CreateLinkedTokenSource(token);
        CancellationTokenSource[] own = { CancellationTokenSource.CreateLinkedTokenSource(all.Token), CancellationTokenSource.CreateLinkedTokenSource(all.Token) };
        void Pump(int n, IAsyncEnumerable<string> lines) => _ = Task.Run(async () =>
        {
            try
            {
                await foreach (var l in lines.ConfigureAwait(false)) said.Writer.TryWrite(new(n, l, null, false, false));
                said.Writer.TryWrite(new(n, null, null, true, false));
            }
            catch (Exception e) { said.Writer.TryWrite(new(n, null, e, true, false)); }
        });
        try
        {
            Pump(0, first(own[0].Token));
            _ = Task.Delay(after, all.Token).ContinueWith(t => { if (!t.IsCanceled) said.Writer.TryWrite(new(0, null, null, false, true)); }, TaskScheduler.Default);
            int? leader = null;
            var open = 1; var asked = false;
            bool Ask()
            {
                if (asked) return false;
                asked = true;
                if (second(own[1].Token) is not { } more) return false;
                open++; Pump(1, more);
                return true;
            }
            while (true)
            {
                var next = await said.Reader.ReadAsync(token).ConfigureAwait(false);
                if (next.Late) { if (leader is null) Ask(); continue; }
                if (next.Over)
                {
                    open--;
                    if (leader is { } l && l != next.From) continue;
                    if (leader is null)
                    {
                        // A key or plan that is refused is refused for the second one too, but another model may still answer.
                        if (next.Error is not null and not OperationCanceledException && Ask()) continue;
                        if (open > 0) continue;
                    }
                    if (next.Error is not null) System.Runtime.ExceptionServices.ExceptionDispatchInfo.Throw(next.Error);
                    yield break;
                }
                // An empty line is not an answer yet.
                if (leader is null && !string.IsNullOrWhiteSpace(next.Line))
                {
                    leader = next.From;
                    own[1 - next.From].Cancel();
                    won?.Invoke(next.From == 1);
                }
                if (leader == next.From) yield return next.Line!;
            }
        }
        finally { all.Cancel(); }
    }
}
