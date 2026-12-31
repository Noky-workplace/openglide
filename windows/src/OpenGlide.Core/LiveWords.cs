using System.Buffers.Binary;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace OpenGlide.Core;

/// <summary>
/// The messages between OpenGlide and Gemini's live transcription, and the words so far. No sound or network here, so tests can feed it.
/// The microphone sound goes there while the owner talks, so the words are almost ready when they stop. The twin of LiveWords.swift.
/// </summary>
public sealed class LiveWords
{
    public const string Model = "gemini-3.5-transcribe-live";
    public const string Host = "generativelanguage.googleapis.com";
    private static readonly JsonSerializerOptions Json = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>Whole parts of this talk, the words still being heard, and words of a turn that ended without final words.</summary>
    private readonly List<string> parts = new();
    private string open = "", held = "";
    /// <summary>The last turn ended with generationComplete. A turnComplete right after it belongs to the same turn.</summary>
    private bool trailing;

    public enum Event
    {
        /// <summary>The server takes sound now.</summary>
        Ready,
        /// <summary>The words changed.</summary>
        Words,
        /// <summary>The final words of a turn. Its end may still follow, or never come.</summary>
        Final,
        /// <summary>A turn is over, with or without words.</summary>
        Ended,
        /// <summary>The server will close the connection soon.</summary>
        Leaving,
    }

    public static Uri Address(string key) =>
        new($"wss://{Host}/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key={Uri.EscapeDataString(key.Trim())}");

    /// <param name="also">A second language the owner mixes in, or empty.</param>
    /// <param name="names">Words it should expect, such as the apps on this PC. Google says about 100 give the best results.</param>
    public static string Setup(string language, string also, IEnumerable<string> names)
    {
        var hear = new JsonObject { ["languageCodes"] = also.Length == 0 || also == language ? new JsonArray(language) : new JsonArray(language, also), ["mode"] = "VERBATIM" };
        var list = names.Select(n => n.Trim()).Where(n => n.Length is > 0 and <= 40).Distinct(StringComparer.OrdinalIgnoreCase).Take(100).ToList();
        if (list.Count > 0) hear["customVocabulary"] = new JsonArray(list.Select(n => (JsonNode?)JsonValue.Create(n)).ToArray());
        return new JsonObject
        {
            ["setup"] = new JsonObject
            {
                ["model"] = "models/" + Model, ["generationConfig"] = new JsonObject { ["responseModalities"] = new JsonArray("TEXT") }, ["inputAudioTranscription"] = hear,
                ["realtimeInputConfig"] = new JsonObject { ["automaticActivityDetection"] = new JsonObject { ["disabled"] = true } },
            },
        }.ToJsonString(Json);
    }

    public const string Start = """{"realtimeInput":{"activityStart":{}}}""", End = """{"realtimeInput":{"activityEnd":{}}}""";

    /// <summary>16 kHz mono sound as 16-bit numbers.</summary>
    public static string Sound(ReadOnlySpan<float> samples)
    {
        var data = new byte[samples.Length * 2];
        for (var i = 0; i < samples.Length; i++)
            BinaryPrimitives.WriteInt16LittleEndian(data.AsSpan(i * 2), (short)(Math.Clamp(float.IsFinite(samples[i]) ? samples[i] : 0, -1, 1) * 32767));
        return "{\"realtimeInput\":{\"audio\":{\"mimeType\":\"audio/pcm;rate=16000\",\"data\":\"" + Convert.ToBase64String(data) + "\"}}}";
    }

    /// <summary>A new talk. What the server says about the last one is over by then.</summary>
    public void Fresh() { parts.Clear(); open = held = ""; }

    /// <summary>The owner goes on after a pause, in a new turn. The server may never give final words for the last one, so what it heard stays.</summary>
    public void More()
    {
        if (held.Length > 0 && open.Length > 0) parts.Add(held);
        if (open.Length > 0) { held = open; open = ""; }
    }

    public string Text => parts.Append(held).Append(open).Where(s => s.Length > 0).Aggregate("", (a, b) => a.Length == 0 ? b : Han.Join(a, b));

    /// <summary>Seconds to wait when no word came at all, such as on a slow connection.</summary>
    public const double Longest = 2.0;
    /// <summary>The same for the first read of a hands-free talk. The next turn often brings the words at once.</summary>
    public const double Nudge = 0.8;

    /// <summary>The words are good enough to act on. Google does not always say that a turn is over, and waiting for it cost two seconds a request.</summary>
    /// <param name="sinceEnd">Seconds since the server was told that the owner is done.</param>
    /// <param name="still">Seconds since the words last changed.</param>
    public static bool Settled(double sinceEnd, double still, bool final, bool words, double patience = Longest)
    {
        if (!words) return sinceEnd >= patience;
        if (final) return sinceEnd >= 0.1 && still >= 0.1;
        return (sinceEnd >= 0.4 && still >= 0.4) || sinceEnd >= 1.2;
    }

    public List<Event> Read(string message)
    {
        var result = new List<Event>();
        JsonObject? row;
        try { row = JsonNode.Parse(message) as JsonObject; } catch (JsonException) { return result; }
        if (row is null) return result;
        if (row.ContainsKey("setupComplete")) result.Add(Event.Ready);
        if (row.ContainsKey("goAway")) result.Add(Event.Leaving);
        if (row["serverContent"] is not JsonObject content) return result;
        string Said(string name) => (content[name] as JsonObject)?["text"] is JsonValue v && v.TryGetValue<string>(out var t) ? t.Trim() : "";
        bool Flag(string name) => content[name] is JsonValue v && v.TryGetValue<bool>(out var b) && b;
        // Each one replaces the last, since the server changes its mind about earlier words.
        string guess = Said("interimInputTranscription"), sure = Said("inputTranscription");
        // A server that repeats the last turn in this one must not double it.
        bool Repeats(string now) { var h = Han.Words(held); return held.Length > 0 && Han.Words(now).Take(h.Count).SequenceEqual(h); }
        if (guess.Length > 0) { if (Repeats(guess)) held = ""; open = guess; trailing = false; result.Add(Event.Words); }
        if (sure.Length > 0)
        {
            // Late final words of the turn before this one.
            if (held.Length > 0 && (open.Length == 0 || Alike(sure, held) > Alike(sure, open))) { parts.Add(sure); held = ""; }
            else
            {
                if (Repeats(sure)) held = "";
                if (held.Length > 0) { parts.Add(held); held = ""; }
                parts.Add(sure); open = "";
            }
            trailing = false; result.Add(Event.Final);
        }
        bool made = Flag("generationComplete"), over = Flag("turnComplete");
        if (made) { trailing = !over; result.Add(Event.Ended); }
        else if (over) { if (trailing) trailing = false; else result.Add(Event.Ended); }
        return result;
    }

    /// <summary>How many different words two texts share.</summary>
    private static int Alike(string a, string b) => Han.Words(a).Distinct().Intersect(Han.Words(b)).Count();
}
