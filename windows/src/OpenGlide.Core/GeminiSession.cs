using System.Net;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading.Channels;

namespace OpenGlide.Core;

/// <summary>
/// Google Gemini in Google's own format, with a key from Google AI Studio. Google's OpenAI-style address does not take the newer keys that start
/// with "AQ.", so requests go to its own one. Each request stands alone, so one object can answer several at once. The twin of GeminiSession.swift.
/// </summary>
public sealed class GeminiSession : IBrain, IDisposable
{
    /// <summary>Kept in the form the settings use. Only its host is read.</summary>
    public const string Address = "https://generativelanguage.googleapis.com/v1beta/openai";
    private const string Root = "https://generativelanguage.googleapis.com/v1beta/";
    /// <summary>Flash-Lite has by far the largest free allowance.</summary>
    public const string QuickModel = "gemini-3.5-flash-lite", StrongModel = "gemini-3.8-flash";
    /// <summary>The page where the owner makes a key.</summary>
    public const string KeyPage = "https://aistudio.google.com/apikey";

    private static readonly JsonSerializerOptions Json = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
    private readonly string model, key, system;
    private readonly string? fallback;
    private readonly HttpClient net;
    private readonly object gate = new();
    private readonly HashSet<CancellationTokenSource> work = new();

    public static bool Serves(Uri server) => server.Host.Equals("generativelanguage.googleapis.com", StringComparison.OrdinalIgnoreCase);

    /// <param name="fallback">Answers when the free allowance of <paramref name="model"/> is used up.</param>
    public GeminiSession(string model, string key, IEnumerable<string>? apps = null, string? fallback = null, HttpMessageHandler? handler = null)
    {
        this.model = PlainName(model); this.key = key.Trim();
        this.fallback = fallback is null || PlainName(fallback) == this.model ? null : PlainName(fallback);
        system = Prompt.Instructions(apps ?? Array.Empty<string>());
        net = Client(handler, Timeout.InfiniteTimeSpan);
    }

    // The default never follows redirects, since a redirect could carry the key and the names on screen to another server.
    private static HttpClient Client(HttpMessageHandler? handler, TimeSpan timeout) =>
        new(handler ?? new SocketsHttpHandler { AllowAutoRedirect = false, UseCookies = false }, handler is null) { Timeout = timeout };

    public void Dispose() { Stop(); net.Dispose(); }

    /// <summary>Google lists names as "models/gemini-...".</summary>
    private static string PlainName(string s) { var n = s.Trim(); return n.StartsWith("models/", StringComparison.Ordinal) ? n[7..] : n; }

    /// <summary>Nothing to load, and a request would count toward the daily limit.</summary>
    public void Warm() { }

    public void Stop()
    {
        List<CancellationTokenSource> all;
        lock (gate) { all = work.ToList(); work.Clear(); }
        foreach (var c in all) { try { c.Cancel(); } catch (ObjectDisposedException) { } }
    }

    public async IAsyncEnumerable<string> Lines(string turn, Glimpse? picture = null, [EnumeratorCancellation] CancellationToken cancellationToken = default)
    {
        var cts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        lock (gate) work.Add(cts);
        var channel = Channel.CreateUnbounded<string>();
        _ = Task.Run(async () =>
        {
            try
            {
                if (!await Once(model, turn, picture, l => channel.Writer.TryWrite(l), cts.Token).ConfigureAwait(false)
                    && (fallback is null || !await Once(fallback, turn, picture, l => channel.Writer.TryWrite(l), cts.Token).ConfigureAwait(false)))
                    throw new BrainError("Gemini's free limit is used up. Wait a minute and try again. If it still fails, the daily limit is reached and starts again at midnight Pacific time.", "api_limit", false);
                channel.Writer.TryComplete();
            }
            catch (Exception e) { channel.Writer.TryComplete(ServerSession.Plain(e, cts.Token)); }
            finally { lock (gate) work.Remove(cts); }
        });
        try { await foreach (var line in channel.Reader.ReadAllAsync(CancellationToken.None)) yield return line; }
        finally { try { cts.Cancel(); } catch (ObjectDisposedException) { } }
    }

    /// <summary>False when the free allowance of this model is used up, before any step ran.</summary>
    private async Task<bool> Once(string model, string turn, Glimpse? picture, Action<string> say, CancellationToken ct)
    {
        using var all = CancellationTokenSource.CreateLinkedTokenSource(ct);
        all.CancelAfter(TimeSpan.FromSeconds(90));
        using var request = new HttpRequestMessage(HttpMethod.Post, $"{Root}models/{Uri.EscapeDataString(model)}:streamGenerateContent?alt=sse")
            { Content = new StringContent(Body(model, system, turn, picture).ToJsonString(Json), new UTF8Encoding(false), "application/json") };
        request.Headers.TryAddWithoutValidation("x-goog-api-key", key);
        using var response = await net.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, all.Token).ConfigureAwait(false);
        // Google's own words are not shown: they can repeat part of a key.
        switch ((int)response.StatusCode)
        {
            case 200: break;
            case 400: throw new BrainError("Gemini did not take the request. Check the key and the model name.", "api_bad_request", false);
            case 401: case 403: throw new BrainError("Gemini did not accept the key. Paste a new key in AI Model.", "api_key_rejected", false);
            case 404: throw new BrainError($"Gemini does not have the model {model}. Pick another one in AI Model.", "api_no_model", false);
            case 429: return false;
            case 500: case 503: throw new BrainError("Gemini is busy. Try again in a moment.", "api_busy");
            default: throw new BrainError($"Gemini answered with error {(int)response.StatusCode}.", "api_http_error");
        }
        var reply = new Reply(); var ended = false;
        using var stream = await response.Content.ReadAsStreamAsync(all.Token).ConfigureAwait(false);
        using var reader = new StreamReader(stream, Encoding.UTF8);
        while (true)
        {
            using var wait = CancellationTokenSource.CreateLinkedTokenSource(all.Token);
            wait.CancelAfter(TimeSpan.FromSeconds(45));
            if (await reader.ReadLineAsync(wait.Token).ConfigureAwait(false) is not { } line) break;
            if (!line.StartsWith("data:", StringComparison.Ordinal)) continue;
            JsonObject? row;
            try { row = JsonNode.Parse(line[5..]) as JsonObject; } catch (JsonException) { continue; }
            if (row is null) continue;
            if (row["error"] is not null) throw new BrainError("Gemini stopped with an error.", "api_stream_error");
            if ((row["promptFeedback"] as JsonObject)?["blockReason"] is not null) throw new BrainError("Gemini refused this request.", "api_refused");
            if (row["candidates"] is not JsonArray { Count: > 0 } found || found[0] is not JsonObject first) continue;
            if ((first["content"] as JsonObject)?["parts"] is JsonArray parts)
                foreach (var part in parts.OfType<JsonObject>())
                    if (!(part["thought"] is JsonValue t && t.TryGetValue<bool>(out var thought) && thought) && part["text"] is JsonValue x && x.TryGetValue<string>(out var more))
                        foreach (var l in reply.Add(more)) say(l);
            if (first["finishReason"] is JsonValue f && f.TryGetValue<string>(out var why))
            {
                if (why != "STOP") throw new BrainError(why == "MAX_TOKENS" ? "The AI model's answer was cut off." : "Gemini refused this request.", why == "MAX_TOKENS" ? "api_cut_off" : "api_refused");
                ended = true;
            }
        }
        // Half a line must never run as a step.
        if (!ended) throw new BrainError("The AI model's answer broke off.", "api_broke_off");
        foreach (var l in reply.End()) say(l);
        return true;
    }

    internal static JsonObject Body(string model, string system, string turn, Glimpse? picture)
    {
        var parts = new JsonArray(new JsonObject { ["text"] = turn });
        if (picture is { } p) parts.Add(new JsonObject { ["inlineData"] = new JsonObject { ["mimeType"] = "image/jpeg", ["data"] = p.Base64 } });
        // Thinking counts toward the limit, so it is higher than a plan needs.
        var config = new JsonObject { ["maxOutputTokens"] = 8_192 };
        // The least thinking each known model takes. Others keep Google's default.
        var level = model switch { "gemini-3.5-flash-lite" or "gemini-3.6-flash" => "minimal", "gemini-3.8-flash" => "low", _ => null };
        if (level is not null) config["thinkingConfig"] = new JsonObject { ["thinkingLevel"] = level };
        return new JsonObject
        {
            ["systemInstruction"] = new JsonObject { ["parts"] = new JsonArray(new JsonObject { ["text"] = system }) },
            ["contents"] = new JsonArray(new JsonObject { ["role"] = "user", ["parts"] = parts }), ["generationConfig"] = config,
        };
    }

    /// <summary>The models Google offers. Reading the list is free and does not count toward the daily limit.</summary>
    public static async Task<List<string>> Models(string? key, HttpMessageHandler? handler = null, CancellationToken token = default)
    {
        using var net = Client(handler, TimeSpan.FromSeconds(8));
        using var request = new HttpRequestMessage(HttpMethod.Get, Root + "models?pageSize=1000");
        if (!string.IsNullOrWhiteSpace(key)) request.Headers.TryAddWithoutValidation("x-goog-api-key", key.Trim());
        try
        {
            using var response = await net.SendAsync(request, token).ConfigureAwait(false);
            // Google answers 400 to a key it does not know.
            if (response.StatusCode is HttpStatusCode.BadRequest or HttpStatusCode.Unauthorized or HttpStatusCode.Forbidden)
                throw new BrainError("Gemini did not accept the key. Paste a new key in AI Model.", "api_key_rejected", false);
            if (response.StatusCode != HttpStatusCode.OK) throw new BrainError("The server did not list its models.");
            var rows = (JsonNode.Parse(await response.Content.ReadAsStringAsync(token).ConfigureAwait(false)) as JsonObject)?["models"] as JsonArray ?? new JsonArray();
            return rows.OfType<JsonObject>()
                .Where(r => r["supportedGenerationMethods"] is not JsonArray m || m.Any(x => (string?)x == "generateContent"))
                .Select(r => (string?)r["name"]).Where(n => n is not null).Select(n => PlainName(n!)).OrderBy(n => n, StringComparer.Ordinal).ToList();
        }
        catch (Exception e) when (e is not BrainError && !token.IsCancellationRequested)
        {
            throw e is OperationCanceledException ? new BrainError("Gemini did not answer in time.", "api_timeout") : ServerSession.Plain(e, token);
        }
    }

    /// <summary>Whether copied text can be a Gemini key: one word of plain characters with a start Google uses.</summary>
    public static bool LooksLikeKey(string text)
    {
        var k = text.Trim();
        return k.Length is >= 20 and <= 512 && k.All(c => c > 32 && c < 127) && (k.StartsWith("AIza", StringComparison.Ordinal) || k.StartsWith("AQ.", StringComparison.Ordinal));
    }
}
