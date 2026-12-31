namespace OpenGlide.Core;

/// <summary>
/// The hands-free microphone: a pause ends each request, and it keeps listening while OpenGlide works. Sound stays in memory and is dropped after each pause.
/// It takes sound in pieces with their time, so tests can feed it. Used from one thread. The twin of OpenMic.swift, without its sound card part.
/// </summary>
public sealed class HandsFree(Func<IEar> pick)
{
    private const int Rate = AudioMath.SpeechRate, Window = Rate / 100;

    /// <summary>Somebody speaks. It may still be noise.</summary>
    public event Action? Speech;
    /// <summary>The words, and the seconds of quiet since the last one.</summary>
    public event Action<string, double>? Words;
    /// <summary>The words so far, and whether the owner has paused.</summary>
    public event Action<string, bool>? Partial;
    /// <summary>A talk that could not be read.</summary>
    public event Action? Missed;
    /// <summary>Talk ended with no words: noise, a click or silence.</summary>
    public event Action? Cleared;

    private RoomEar room = new();
    private IEar ear = pick();
    private readonly List<float> samples = new(), rest = new();
    private bool open, asked, peeking;
    private int tries, turn, talk;
    private double voicedFrom, woken, peeked, latestAt, now;
    private string latest = "";
    private string? words;

    public bool Talking => open;

    /// <summary>16 kHz mono sound that ended at <paramref name="time"/>, in seconds.</summary>
    public void Feed(IReadOnlyList<float> sound, double time)
    {
        now = time;
        if (!open) { var cloud = pick().Cloud; room.Least = cloud ? 0.0035f : 0.006f; room.Times = cloud ? 2.2f : 3; }
        rest.AddRange(sound); samples.AddRange(sound);
        var windows = rest.Count / Window; var began = false;
        for (var i = 0; i < windows; i++)
        {
            double sum = 0;
            for (var k = i * Window; k < (i + 1) * Window; k++) sum += rest[k] * rest[k];
            if (room.Hear((float)Math.Sqrt(sum / Window), 0.01, time - (double)(rest.Count - (i + 1) * Window) / Rate) == RoomEar.Edge.Began) began = true;
        }
        rest.RemoveRange(0, windows * Window);
        if (began)
        {
            if (!open) { open = true; voicedFrom = room.Onset ?? time; peeked = voicedFrom + 0.2; ear = pick(); ear.Wake(); woken = time; Speech?.Invoke(); }
            // More speech: what was heard so far is only the first part.
            turn++; words = null; asked = false; tries = 0;
        }
        // Half a second before the first word is kept.
        if (!open) { if (samples.Count > Rate / 2) samples.RemoveRange(0, samples.Count - Rate / 2); return; }
        if (room.Voiced && time - woken > 1) { woken = time; ear.Wake(); }
        if (!asked && !peeking && time - peeked > (ear.Cloud ? 0.1 : 0.5) && samples.Count < (ear.Cloud ? 40 : 15) * Rate) { peeked = time; Peek(); }
        // Steady sound this long is music or a crowd, not a request.
        if (samples.Count > 40 * Rate) { Clear(); room = new RoomEar(); Cleared?.Invoke(); return; }
        // Noise that goes on hides the pause after the last word. The words themselves show it.
        var noisy = room.Voiced && latest.Length > 0 && time - latestAt > 1.2;
        var quiet = noisy ? time - latestAt : room.Quiet;
        if (room.Voiced && !noisy) return;
        // Clicks and key taps are shorter than any word.
        if ((room.LastVoice ?? 0) - voicedFrom < 0.12) { if (quiet >= 0.35) { Clear(); Cleared?.Invoke(); } return; }
        if (quiet >= 0.25 && !asked) Read();
        if (words is { } said && quiet >= OpenTalk.Pause(said))
        {
            Clear();
            // Learn the noise as the new quiet, or the next talk would never begin.
            if (noisy) room = new RoomEar();
            if (said.Length > 0) Words?.Invoke(said, quiet); else Cleared?.Invoke();
        }
    }

    private static async Task<string?> Try(IEar ear, IReadOnlyList<float> sound, bool last)
    {
        try { return await ear.Hear(sound, last); } catch (Exception) { return null; }
    }

    /// <summary>Reads the words so far, so work that is no longer wanted stops before the sentence ends.</summary>
    private async void Peek()
    {
        peeking = true;
        var id = talk;
        var text = await Try(ear, Sound(), false);
        peeking = false;
        if (string.IsNullOrEmpty(text) || id != talk || !open) return;
        if (text != latest) { latest = text; latestAt = now; }
        Partial?.Invoke(text, false);
    }

    /// <summary>Reads during the pause, so the words are ready when the pause is long enough.</summary>
    private async void Read()
    {
        asked = true; tries++;
        var id = turn;
        ear.Hurry(tries == 1);
        var text = await Try(ear, Sound(), true);
        if (id != turn || !open) return;
        if (text is null)
        {
            if (tries < 2) { asked = false; return; }
            Clear(); Missed?.Invoke();
            return;
        }
        // Stop must not wait for the full pause.
        if (OpenTalk.Kind(OpenTalk.Direct(text) ?? text) == OpenTalkKind.Stop) { Clear(); Words?.Invoke(text, room.Quiet); return; }
        words = text;
        if (text.Length > 0) Partial?.Invoke(text, true);
    }

    /// <summary>A copy: a model on another thread reads it while more sound arrives.</summary>
    private float[] Sound() => samples.ToArray();

    private void Clear()
    {
        talk++; turn++; latest = ""; open = asked = false; words = null; tries = 0;
        samples.Clear(); ear.Clear();
    }

    /// <summary>Forgets the talk and the room, such as when it is turned off or on.</summary>
    public void Reset() { Clear(); rest.Clear(); room = new RoomEar(); }
}
