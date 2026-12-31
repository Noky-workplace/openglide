using System.Diagnostics;
using System.IO;
using System.Windows.Threading;
using OpenGlide.App;
using OpenGlide.Core;

namespace OpenGlide.WindowsCheck;

/// <summary>A thread like the app's own: STA, with a dispatcher that every await comes back to.</summary>
internal sealed class Ui : IDisposable
{
    public Dispatcher Dispatcher { get; }
    public Ui()
    {
        var ready = new TaskCompletionSource<Dispatcher>();
        var t = new Thread(() => { ready.SetResult(Dispatcher.CurrentDispatcher); Dispatcher.Run(); }) { IsBackground = true };
        t.SetApartmentState(ApartmentState.STA);
        t.Start();
        Dispatcher = ready.Task.Result;
    }
    public Task Run(Func<Task> work) => Dispatcher.InvokeAsync(work).Task.Unwrap();
    public void Dispose() => Dispatcher.InvokeShutdown();
}

/// <summary>
/// Whole orders through the app's own Engine: words in, plan from a stand-in claude.exe (tests/OpenGlide.StandIn at %USERPROFILE%\.local\bin), real clicks and
/// keys out. It proves the loop and its rules, not how well or how fast a real AI answers.
/// </summary>
internal static class Orders
{
    public static async Task Run(Report r, string outDir, string standIn)
    {
        using var ui = new Ui();
        await ui.Run(async () =>
        {
            // The defaults a new owner has: Haiku, asks before risky steps, a quiet bar, talking takes over.
            var settings = new Settings();
            var engine = new Engine(settings);
            var seen = new List<string>();
            engine.Changed += () => { if (engine.Visible && (seen.Count == 0 || seen[^1] != engine.Status)) seen.Add(engine.Status); };
            var clock = Stopwatch.StartNew();
            await engine.StartAsync();
            while (!engine.AiReady && clock.ElapsedMilliseconds < 60_000) await Task.Delay(100);
            if (!engine.AiReady) { r.Fail("orders.start", clock.ElapsedMilliseconds, "the AI never got ready: " + engine.AiStatus); return; }
            r.Pass("orders.start", clock.ElapsedMilliseconds, engine.AiStatus);

            // Runs an order to its end and answers questions with yes.
            async Task<long> Order(string text, From from, int limit = 30_000, bool yes = true)
            {
                seen.Clear();
                var c = Stopwatch.StartNew();
                engine.Heard(text, from, 0, 0, "test");
                while (engine.Running && c.ElapsedMilliseconds < limit)
                {
                    if (engine.Question is not null && yes) { await Task.Delay(300); engine.Reply(true); }
                    await Task.Delay(20);
                }
                return c.ElapsedMilliseconds;
            }
            string Shown() => seen.Count == 0 ? "nothing" : string.Join(" / ", seen);

            try
            {
                var ms = await Order("open notepad", From.Held);
                await Task.Delay(500);
                var front = Front.Current();
                Check(r, "orders.open", ms, front?.Exe.Equals("notepad.exe", StringComparison.OrdinalIgnoreCase) == true, $"in front: {front?.Exe ?? "none"}; the bar showed: {Shown()}");

                ms = await Order("write hello in this", From.Held);
                var text = front is null ? "" : Program.Editor(front.Hwnd);
                Check(r, "orders.type", ms, text.Contains("hello from the check"), $"Notepad holds \"{text}\"; the bar showed: {Shown()}");
                Program.Screenshot(r, Path.Combine(outDir, "orders-notepad.png"));

                // The first AI process hangs: the second one is asked after 1.8 s.
                ms = await Order("a question that hangs once", From.Held);
                Check(r, "orders.hedge", ms, ms < 6000 && seen.Contains("Here is the answer"), $"answered although the first AI hung for 20 s; the bar showed: {Shown()}");

                // An order for two things: the stand-in does one and says done.
                var state = Path.Combine(outDir, "left.txt");
                using (var window = Process.Start(new ProcessStartInfo(standIn, new[] { "--window", state }) { UseShellExecute = false, CreateNoWindow = true })!)
                {
                    await Task.Delay(2500);
                    Program.Screenshot(r, Path.Combine(outDir, "orders-before.png"));
                    // An open microphone cannot say yes.
                    engine.Heard("delete both", From.Open, 0, 0, "test");
                    var c = Stopwatch.StartNew();
                    while (engine.Question is null && engine.Running && c.ElapsedMilliseconds < 15_000) await Task.Delay(20);
                    var question = engine.Question;
                    engine.Heard("yes", From.Open, 0, 0, "test");
                    await Task.Delay(300);
                    Check(r, "orders.openmic.yes", c.ElapsedMilliseconds, question is not null && engine.Question == question, $"asked \"{question}\", and a spoken yes from the open microphone left it open");
                    engine.Heard("no", From.Open, 0, 0, "test");
                    while (engine.Running && c.ElapsedMilliseconds < 20_000) await Task.Delay(20);
                    Check(r, "orders.openmic.no", c.ElapsedMilliseconds, File.ReadAllText(state) == "Delete Yoga,Delete Lunch", "no was taken, left: " + File.ReadAllText(state));
                    ms = await Order("delete both", From.Held, 60_000);
                    await Task.Delay(300);
                    Check(r, "orders.several", ms, File.ReadAllText(state).Length == 0, $"left after the order: \"{File.ReadAllText(state)}\"; the bar showed: {Shown()}");
                    try { window.Kill(); } catch (Exception) { }
                }

                // New words end the work that runs, at once.
                engine.Heard("a question that never answers", From.Open, 0, 0, "test");
                await Task.Delay(1000);
                var running = engine.Running;
                engine.Overheard("um", false);
                var kept = engine.Running;
                engine.Overheard("open the calculator", false);
                Check(r, "orders.takeover", 0, running && kept && !engine.Running, $"running {running}, still running after \"um\" {kept}, after new words {engine.Running}");
                await Task.Delay(100);
                ms = await Order("no, open calculator", From.Open);
                await Task.Delay(1500);
                r.Note($"after the takeover, in front: {Front.Current()?.Name ?? "none"} \"{Front.Current()?.Title}\"; the bar showed: {Shown()}");
                Program.Screenshot(r, Path.Combine(outDir, "orders-after.png"));

                engine.Heard("a question that never answers", From.Held, 0, 0, "test");
                await Task.Delay(800);
                engine.Heard("停", From.Open, 0, 0, "test");
                Check(r, "orders.stop", 0, !engine.Running, "停 stopped the work; the bar showed: " + engine.Status);
                var off = false; engine.ListeningOff += () => off = true;
                engine.Heard("stop listening", From.Open, 0, 0, "test");
                Check(r, "orders.off", 0, off, "stop listening turns hands-free off");
            }
            finally { engine.Shutdown(); }
        });
        foreach (var (from, to) in new[] { (Path.Combine(Settings.LocalFolder, "logs", "timings.jsonl"), "timings.jsonl"), (Path.Combine(Path.GetDirectoryName(standIn)!, "stand-in.jsonl"), "stand-in.jsonl") })
            if (File.Exists(from)) File.Copy(from, Path.Combine(outDir, to), true);
    }

    /// <summary>A spoken sentence through the hands-free listener and the speech model on this PC, at the speed of real talk. Only the sound card is left out.</summary>
    public static async Task HandsFree(Report r, string name, Speech speech, float[] sentence, Func<string, bool> right)
    {
        using var ui = new Ui();
        await ui.Run(async () =>
        {
            var ear = new BestEar(new Nobody(), new LocalEar(speech, () => SpeechSetup.WhisperModel));
            var free = new HandsFree(() => ear);
            string? words = null; string? first = null; double at = 0, wordsAt = 0; var partials = 0;
            free.Partial += (w, _) => { first ??= w; partials++; };
            free.Words += (w, _) => { words = w; wordsAt = at; };
            var noise = new Random(1);
            var sound = new float[16000].Concat(sentence).Concat(new float[16000 * 3]).Select(v => v + (float)(noise.NextDouble() - 0.5) * 0.002f).ToArray();
            // The last loud sample is the end of the talk.
            var end = (16000 + Array.FindLastIndex(sentence, v => Math.Abs(v) > 0.02f)) / 16000.0;
            var clock = Stopwatch.StartNew();
            for (var i = 0; i + 320 <= sound.Length && words is null; i += 320)
            {
                at = (i + 320) / 16000.0;
                var wait = at - clock.Elapsed.TotalSeconds;
                if (wait > 0.002) await Task.Delay(TimeSpan.FromSeconds(wait));
                free.Feed(sound[i..(i + 320)], at);
            }
            Check(r, name, (long)((wordsAt - end) * 1000), words is not null && right(words), $"heard \"{words ?? "nothing"}\", {(wordsAt - end) * 1000:0} ms after the last sound; first words while talking \"{first}\", {partials} partial reads");
        });
    }

    private sealed class Nobody : IEar
    {
        public bool Cloud => true; public bool Ready => false;
        public void Wake() { } public void Clear() { }
        public Task<string?> Hear(IReadOnlyList<float> sound, bool last) => Task.FromResult<string?>(null);
    }

    public static void Check(Report r, string name, long ms, bool ok, string detail) { if (ok) r.Pass(name, ms, detail); else r.Fail(name, ms, detail); }
}
