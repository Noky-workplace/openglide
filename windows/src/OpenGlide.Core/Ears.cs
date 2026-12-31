using System.Diagnostics;
using System.Net.WebSockets;
using System.Text;

namespace OpenGlide.Core;

/// <summary>Something that turns the owner's voice into words: a model on this PC, or Gemini. Used from one thread.</summary>
public interface IEar
{
    /// <summary>It tells words from noise by itself, so a quiet voice may start a talk.</summary>
    bool Cloud { get; }
    bool Ready { get; }
    /// <summary>A talk may begin soon.</summary>
    void Wake();
    /// <summary>All sound of this talk so far, 16 kHz mono. <paramref name="last"/>: the owner paused or let go, so the words should be final.
    /// Null means it failed or has nothing new.</summary>
    Task<string?> Hear(IReadOnlyList<float> sound, bool last);
    /// <summary>The talk is over.</summary>
    void Clear();
    /// <summary>Whether the next final read may give up early, because another one can follow.</summary>
    void Hurry(bool on) { }
}

/// <summary>Gemini while it works, and the model on this PC when it does not. A talk stays with the one it began with, unless that one fails.</summary>
public sealed class BestEar(IEar cloud, IEar local) : IEar
{
    private bool? talk;
    private int misses;
    private bool Cloudy => talk ?? cloud.Ready;
    public bool Cloud => Cloudy;
    public bool Ready => cloud.Ready || local.Ready;
    /// <summary>What heard the last words: "gemini" or "local".</summary>
    public string Heard { get; private set; } = "";
    public void Wake() { talk ??= cloud.Ready; if (cloud.Ready) cloud.Wake(); }

    public async Task<string?> Hear(IReadOnlyList<float> sound, bool last)
    {
        talk ??= cloud.Ready;
        if (talk == true)
        {
            Heard = "gemini";
            var text = await cloud.Hear(sound, last);
            if (text is not null || !last) return text;
            // It may only be slow. The second time, or when it failed, the words come from this PC.
            if (cloud.Ready && ++misses < 2 && hurried) return null;
        }
        if (!local.Ready) return null;
        Heard = "local";
        return await local.Hear(sound, last);
    }

    private bool hurried;
    public void Hurry(bool on) { hurried = on; cloud.Hurry(on); }
    public void Clear() { talk = null; misses = 0; hurried = false; cloud.Clear(); local.Clear(); }
}

/// <summary>
/// Gemini listens. The sound goes to Google while the owner talks and over one connection, so the words are almost ready at the end.
/// Used only when the owner saved a Gemini key and AI listening is on. Sound goes out only during a talk, never between talks.
/// Every call and every answer runs on the thread that made it (its synchronization context). The twin of LiveEar.swift.
/// </summary>
public sealed class LiveEar : IEar, IDisposable
{
    private readonly SynchronizationContext home;
    private readonly Stopwatch clock = Stopwatch.StartNew();
    private readonly Func<string, Uri> address;
    private string? key;
    private string language = "en-US", also = "";
    private double rest;
    private bool told;

    /// <param name="address">For tests: a stand-in for Google.</param>
    public LiveEar(Func<string, Uri>? address = null)
    {
        home = SynchronizationContext.Current ?? throw new InvalidOperationException("LiveEar needs a thread with a synchronization context.");
        this.address = address ?? LiveWords.Address;
    }

    public string? Key { get => key; set { var v = string.IsNullOrWhiteSpace(value) ? null : value.Trim(); if (v == key) return; key = v; Close(); rest = 0; told = false; } }
    public string Language { get => language; set { if (value == language) return; language = value; Renew(); } }
    public string Also { get => also; set { if (value == also) return; also = value; Renew(); } }
    /// <summary>Words it should expect, such as the installed apps.</summary>
    public Func<IEnumerable<string>> Names { get; set; } = () => Array.Empty<string>();
    /// <summary>Why it cannot hear, told once until it works again.</summary>
    public event Action<string>? Problem;
    /// <summary>New words after the owner paused, a moment before they are certain.</summary>
    public event Action<string>? Settling;
    public bool Cloud => true;
    /// <summary>After a failure the speech on this PC takes over for a while.</summary>
    public bool Ready => key is not null && Now > rest;
    /// <summary>Seconds without any word before a read gives up.</summary>
    public double Patience { get; set; } = LiveWords.Longest;
    public void Hurry(bool on) => Patience = on ? LiveWords.Nudge : LiveWords.Longest;
    /// <summary>What ended the wait for the last words, as one word for the timing log.</summary>
    public string Ending { get; private set; } = "";
    /// <summary>How many connections were opened, for tests.</summary>
    public int Opened { get; private set; }

    private double Now => clock.Elapsed.TotalSeconds;

    /// <summary>One connection. Its messages go out one after another.</summary>
    private sealed class Line(ClientWebSocket socket)
    {
        public readonly ClientWebSocket Socket = socket;
        public readonly CancellationTokenSource Cts = new();
        public Task Sending = Task.CompletedTask;
    }

    private Line? line;
    private bool isOpen, leaving, turning, last, retried, active, sure;
    private int waiting, sent, count;
    private double openedAt, usedAt, changedAt, endedAt;
    private string seen = "";
    private readonly LiveWords words = new();
    private IReadOnlyList<float> sound = Array.Empty<float>();
    private (int Id, TaskCompletionSource<string?> Reply)? answer;

    // ---- the talk ----------------------------------------------------------------------------------------------

    public async Task<string?> Hear(IReadOnlyList<float> samples, bool last)
    {
        if (samples.Count < sent) Clear();
        sound = samples; active = true;
        if (last) return await Settle();
        this.last = false;
        if (line is null) Wake();
        Push();
        return Latest();
    }

    /// <summary>New words at once. The same words only when they stood still for a moment, since the server is a little behind the owner.</summary>
    private string? Latest()
    {
        var text = words.Text;
        if (text != seen) seen = text;
        else if (Now - changedAt < 0.2) return null;
        return text.Length == 0 ? null : text;
    }

    /// <summary>Everything is said. Waits for the final words, and takes the words so far when they are late.</summary>
    private async Task<string?> Settle()
    {
        if (!Ready || sound.Count <= 3200) return null;
        DropAnswer();
        active = true; last = true; sure = false; endedAt = Now; Ending = "";
        var id = ++count; var from = Now;
        Wake(); Push();
        if (count != id) return null;
        var reply = new TaskCompletionSource<string?>(TaskCreationOptions.RunContinuationsAsynchronously);
        // The turn may be over already, when nothing new was left to send.
        if (last && !turning && waiting == 0 && isOpen) { active = false; Ending = "ended"; return words.Text; }
        answer = (id, reply);
        var heard = "";
        while (answer?.Id == id)
        {
            if (words.Text != heard && Now - changedAt > 0.12) { heard = words.Text; Settling?.Invoke(heard); }
            var end = turning || !isOpen ? 0 : Now - endedAt;
            if (LiveWords.Settled(end, Now - changedAt, sure, words.Text.Length > 0, Patience)) { Resolve(id, true, sure ? "final" : "still"); break; }
            if (Now - from > LiveWords.Longest) { Resolve(id, true, "late"); break; }
            await Task.WhenAny(reply.Task, Task.Delay(30));
        }
        return await reply.Task;
    }

    private void Resolve(int id, bool late, string how)
    {
        if (answer is not { } a || a.Id != id) return;
        answer = null; active = false; Ending = how;
        a.Reply.TrySetResult(late && words.Text.Length == 0 ? null : words.Text);
    }

    private void DropAnswer() { var a = answer; answer = null; a?.Reply.TrySetResult(null); }

    public void Clear()
    {
        active = false; DropAnswer();
        // An open turn on the server would mix into the next talk.
        var used = turning || waiting > 0;
        if (used) Close();
        sound = Array.Empty<float>(); sent = 0; last = false; retried = false; seen = ""; changedAt = Now;
        words.Fresh();
        // A new connection right away, so the next talk does not wait for one.
        if (used) Wake();
    }

    /// <summary>Sends what is new, about a tenth of a second at a time.</summary>
    private void Push()
    {
        if (!isOpen || line is null) return;
        if (sent < sound.Count)
        {
            if (!turning) { Send(LiveWords.Start); turning = true; words.More(); }
            while (sent < sound.Count)
            {
                var to = Math.Min(sound.Count, sent + 1600);
                var part = new float[to - sent];
                for (var i = 0; i < part.Length; i++) part[i] = sound[sent + i];
                Send(LiveWords.Sound(part)); sent = to;
            }
        }
        if (last && turning) { Send(LiveWords.End); turning = false; waiting++; endedAt = Now; }
        else if (last && waiting == 0 && answer is { } a) Resolve(a.Id, false, "ended");
        usedAt = Now;
    }

    // ---- the connection ----------------------------------------------------------------------------------------

    /// <summary>Google ends a connection after 2 minutes without sound and after 10 minutes in all, so an old one is replaced before a talk.</summary>
    public void Wake()
    {
        if (key is null || !Ready) return;
        if (line is not null && (turning || waiting > 0 || (!leaving && Now - usedAt < 90 && Now - openedAt < 480))) return;
        Close();
        var mine = line = new Line(new ClientWebSocket());
        openedAt = usedAt = Now; Opened++;
        var setup = LiveWords.Setup(language, also, Names().Prepend("OpenGlide"));
        Uri where;
        try { where = address(key); } catch (UriFormatException) { Lost(mine, ""); return; }
        _ = Task.Run(() => Run(mine, where, setup));
    }

    private void Post(Line from, Action action) => home.Post(_ => { if (line == from) action(); }, null);

    private async Task Run(Line mine, Uri where, string setup)
    {
        var why = "";
        try
        {
            using (var wait = CancellationTokenSource.CreateLinkedTokenSource(mine.Cts.Token))
            {
                wait.CancelAfter(TimeSpan.FromSeconds(8));
                await mine.Socket.ConnectAsync(where, wait.Token).ConfigureAwait(false);
            }
            await mine.Socket.SendAsync(Encoding.UTF8.GetBytes(setup), WebSocketMessageType.Text, true, mine.Cts.Token).ConfigureAwait(false);
            var buffer = new byte[16 * 1024];
            using var message = new MemoryStream();
            while (true)
            {
                var got = await mine.Socket.ReceiveAsync(buffer, mine.Cts.Token).ConfigureAwait(false);
                if (got.MessageType == WebSocketMessageType.Close) { why = mine.Socket.CloseStatusDescription ?? ""; break; }
                message.Write(buffer, 0, got.Count);
                if (message.Length > 4_000_000) break;
                if (!got.EndOfMessage) continue;
                var text = Encoding.UTF8.GetString(message.GetBuffer(), 0, (int)message.Length);
                message.SetLength(0);
                Post(mine, () => Received(text));
            }
        }
        catch (Exception) { }
        Post(mine, () => Lost(mine, why));
    }

    private void Send(string text)
    {
        if (line is not { } l) return;
        var bytes = Encoding.UTF8.GetBytes(text);
        l.Sending = Next(l.Sending);
        async Task Next(Task before)
        {
            await before.ConfigureAwait(false);
            // A failed send ends the connection, and the reader tells.
            try { await l.Socket.SendAsync(bytes, WebSocketMessageType.Text, true, l.Cts.Token).ConfigureAwait(false); } catch (Exception) { }
        }
    }

    private void Received(string text)
    {
        var before = words.Text;
        var events = words.Read(text);
        if (words.Text != before) changedAt = Now;
        foreach (var e in events)
            switch (e)
            {
                case LiveWords.Event.Ready: isOpen = true; told = false; Push(); break;
                case LiveWords.Event.Final: if (waiting == 1 && last && !turning) sure = true; break;
                case LiveWords.Event.Ended:
                    waiting = Math.Max(0, waiting - 1);
                    if (waiting == 0 && last && !turning && answer is { } a) Resolve(a.Id, false, "ended");
                    break;
                case LiveWords.Event.Leaving: leaving = true; break;
            }
    }

    /// <summary>The connection ended. In the middle of a talk it starts again once and sends the whole talk.</summary>
    private void Lost(Line which, string why)
    {
        if (line != which) return;
        bool worked = isOpen, busy = active;
        Close();
        // Nobody is talking. The next talk opens it again, and tells the owner if that fails.
        if (!busy) return;
        if (worked && !retried) { retried = true; sent = 0; words.Fresh(); Wake(); return; }
        // Not accepted, or no internet. The speech on this PC takes over.
        rest = Now + 60;
        active = false; DropAnswer();
        if (told) return;
        told = true;
        // Google's words may repeat the key.
        var reason = key is { } k && why.Contains(k, StringComparison.Ordinal) ? "" : Core.Text.Prefix(why, 120);
        Problem?.Invoke("Gemini could not listen" + (reason.Length == 0 ? "." : ": " + reason.TrimEnd('.', ' ') + "."));
    }

    private void Close()
    {
        var old = line;
        line = null; isOpen = leaving = turning = false; waiting = 0;
        if (old is null) return;
        _ = Task.Run(async () =>
        {
            try
            {
                using var wait = new CancellationTokenSource(1000);
                if (old.Socket.State == WebSocketState.Open) await old.Socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, null, wait.Token).ConfigureAwait(false);
            }
            catch (Exception) { }
            finally { old.Cts.Cancel(); old.Socket.Dispose(); }
        });
    }

    /// <summary>The next talk opens a connection with the new settings.</summary>
    private void Renew() { if (active) leaving = true; else Close(); }

    public void Dispose() { active = false; DropAnswer(); Close(); }
}
