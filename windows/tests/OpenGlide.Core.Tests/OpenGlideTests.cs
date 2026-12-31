using System.Collections.Concurrent;
using System.Net;
using System.Net.WebSockets;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Json.Nodes;

namespace OpenGlide.Core.Tests;

/// <summary>What OpenGlide adds to OsmoDive's Windows app. Most twins are in Tests/DiveCoreTests.</summary>
public class OpenGlideTests
{
    /// <summary>Runs an async test on one thread that also gets every callback, like the app's own thread.</summary>
    private sealed class Pump : SynchronizationContext
    {
        private readonly BlockingCollection<(SendOrPostCallback Do, object? State)> queue = new();
        public override void Post(SendOrPostCallback d, object? state) => queue.Add((d, state));
        public static void Run(Func<Task> test)
        {
            var before = Current; var pump = new Pump();
            SetSynchronizationContext(pump);
            try
            {
                var t = test();
                t.ContinueWith(_ => pump.queue.Add((_ => { }, null)), TaskScheduler.Default);
                var limit = DateTime.UtcNow.AddSeconds(20);
                while (!t.IsCompleted)
                {
                    if (DateTime.UtcNow > limit) throw new TimeoutException();
                    if (pump.queue.TryTake(out var next, 100)) next.Do(next.State);
                }
                t.GetAwaiter().GetResult();
            }
            finally { SetSynchronizationContext(before); }
        }
    }

    // ---- words -------------------------------------------------------------------------------------------------

    [Fact]
    public void ChineseStopsAndNoise()
    {
        foreach (var t in new[] { "停", "停啦！", "停停停", "唔該停", "算了吧" }) Assert.True(OpenTalk.Kind(t) == OpenTalkKind.Stop, t);
        foreach (var t in new[] { "嗯", "好呀", "多謝", "唔該" }) Assert.True(OpenTalk.Kind(t) == OpenTalkKind.Ignore, t);
        foreach (var t in new[] { "打開計算機", "幫我搵周杰倫", "停車場喺邊" }) Assert.True(OpenTalk.Kind(t) == OpenTalkKind.Request, t);
        Assert.Equal(OpenTalkKind.Off, OpenTalk.Kind("唔好聽喇"));
        Assert.True(OpenTalk.Approves("好呀") && OpenTalk.Approves("Yes please") && !OpenTalk.Approves("yes and also open Mail") && !OpenTalk.Approves("唔好"));
        Assert.True(OpenTalk.Refuses("唔好") && OpenTalk.Refuses("No.") && !OpenTalk.Refuses("好"));
        Assert.True(OpenTalk.TakesOver("open Edge") && OpenTalk.TakesOver("停") && !OpenTalk.TakesOver("thank you") && !OpenTalk.TakesOver("嗯"));
        Assert.Equal(2.2, OpenTalk.Pause("打開日曆然後"));
    }

    [Fact]
    public void HanJoinsAndCounts()
    {
        Assert.Equal("打開計算機", Han.Join("打開", "計算機"));
        Assert.Equal("打開 Edge", Han.Join("打開", "Edge"));
        Assert.Equal("open the page", Han.Join("open", "the page"));
        Assert.True(Han.Count("打開計算機") == 3 && Han.Count("open the page") == 3);
        Assert.Equal(new[] { "打", "開", "edge" }, Han.Words("打開 Edge"));
    }

    [Fact]
    public void SeveralThingsAreNoticed()
    {
        foreach (var s in new[] { "Delete them forever.", "remove both", "close these tabs", "delete all my alarms", "close the two windows", "archive every mail from the shop", "刪除佢哋", "将这些全部删除", "click 3 buttons" }) Assert.True(Several.Meant(s), s);
        foreach (var s in new[] { "scroll all the way down", "delete the meeting that repeats every week", "that's all", "go to next month", "press seven", "wait two minutes", "open Calendar", "打開計數機" }) Assert.False(Several.Meant(s), s);
        const string q = "Both Yoga and Lunch are on screen. Delete the whole series for good?";
        Assert.True(Several.Meant("yes please", q) && Several.Removes("yes please", q));
        Assert.True(!Several.Meant("yes please", "Deleted both.") && !Several.Meant("yes please") && !Several.Removes("yes please"));
        Assert.False(Several.Meant("open Spotify and play the song that I liked most in the last year", q));
        foreach (var s in new[] { "Delete them forever", "can you remove that event", "get rid of this", "刪除呢個", "删掉它" }) Assert.True(Several.Removes(s), s);
        foreach (var s in new[] { "open Calendar", "go to next month", "clear the calculator" }) Assert.False(Several.Removes(s), s);
    }

    [Fact]
    public void SitesOfTheirOwn()
    {
        Assert.Equal(new Step.Web("google calendar", ""), Sites.Match("go to Google Calendar"));
        Assert.True(Sites.Url("google docs", "") is not null && Sites.Url("google docs", "x") is null && Sites.Match("open calendar") is null);
        Assert.Equal(new Verdict.Allow(), Safety.CheckWeb("google calendar", "", "go to Google Calendar and remove it"));
        Assert.NotEqual(new Verdict.Allow(), Safety.CheckWeb("google drive", "", "go to Google Calendar"));
        Assert.Equal(new Step.Web("bilibili", "cat videos"), Sites.Match("search Bilibili for cat videos"));
        Assert.Equal(new Step.Web("bilibili", "cats"), Sites.Match("search cats on B站"));
        Assert.Equal("https://search.bilibili.com/all?keyword=%E8%B2%93", Sites.Url("bilibili", "貓")!.AbsoluteUri);
        Assert.Equal(new Verdict.Allow(), Safety.CheckWeb("bilibili", "周杰倫", "幫我喺B站搵周杰倫"));
        Assert.NotEqual(new Verdict.Allow(), Safety.CheckWeb("bilibili", "周杰倫", "幫我搵歌"));
        // Another name of Google must not approve a site nobody named.
        Assert.NotEqual(new Verdict.Allow(), Safety.CheckWeb("youtube", "", "search the web"));
    }

    // ---- the AI ------------------------------------------------------------------------------------------------

    [Fact]
    public void HaikuIsTheQuickClaude()
    {
        Assert.False(ClaudeSession.ThinksFirst(ModelChoice.ClaudeQuick));
        Assert.True(ClaudeSession.ThinksFirst(ModelChoice.ClaudeStrong));
        Assert.StartsWith("claude-haiku", ModelChoice.ClaudeModels[0].Id);
        foreach (var p in ModelChoice.Presets.Where(p => p.Kind == ModelKind.Api)) Assert.NotNull(new ModelChoice(p.Kind, p.Address).KeyName);
        Assert.Equal("deepseek-flash", ModelChoice.Known("https://api.deepseek.com").Quick);
        Assert.Equal("", ModelChoice.Known("https://dashscope.example.com").Quick);
        var (fast, _, strong) = new ModelChoice(ModelKind.Api, GeminiSession.Address, GeminiSession.QuickModel, GeminiSession.StrongModel).Brains("", Array.Empty<string>(), "k");
        Assert.True(fast is GeminiSession && strong is GeminiSession && fast != strong);
    }

    private sealed class Server(Func<HttpRequestMessage, string, (int, string)> answer) : HttpMessageHandler
    {
        public readonly List<(HttpRequestMessage Request, string Body)> Seen = new();
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            var body = request.Content is null ? "" : await request.Content.ReadAsStringAsync(token);
            Seen.Add((request, body));
            var (code, text) = answer(request, body);
            return new HttpResponseMessage((HttpStatusCode)code) { Content = new StringContent(text, Encoding.UTF8) };
        }
    }

    private static async Task<List<string>> All(IAsyncEnumerable<string> lines) { var l = new List<string>(); await foreach (var x in lines) l.Add(x); return l; }

    [Fact]
    public async Task GeminiReadsStepsAndFallsBack()
    {
        string Row(string text, string? end) => "data: " + new JsonObject { ["candidates"] = new JsonArray(new JsonObject { ["content"] = new JsonObject { ["parts"] = new JsonArray(new JsonObject { ["thought"] = true, ["text"] = "open Bad\n" }, new JsonObject { ["text"] = text }) }, ["finishReason"] = end }) }.ToJsonString() + "\n\n";
        var good = Row("open Ed", null) + Row("ge\ndone", "STOP");
        var fake = new Server((r, _) => r.RequestUri!.AbsolutePath.Contains("first") ? (429, "") : (200, good));
        using var s = new GeminiSession("models/first", "AIzaKEY", fallback: "second", handler: fake);
        Assert.Equal(new[] { "open Edge", "done" }, await All(s.Lines("t")));
        Assert.True(fake.Seen.Count == 2 && fake.Seen.All(x => x.Request.Headers.GetValues("x-goog-api-key").Single() == "AIzaKEY" && !x.Request.RequestUri!.Query.Contains("AIza")));
        using var cut = new GeminiSession("m", "k", handler: new Server((_, _) => (200, Row("open Edge\ndelete eve", null))));
        await Assert.ThrowsAsync<BrainError>(async () => await All(cut.Lines("t")));
        using var refused = new GeminiSession("m", "k", handler: new Server((_, _) => (403, "bad key k")));
        Assert.False((await Assert.ThrowsAsync<BrainError>(async () => await All(refused.Lines("t")))).CanRetry);
        Assert.Equal(new[] { "gemini-a" }, await ServerSession.Models(new Uri(GeminiSession.Address), "k", new Server((_, _) => (200, """{"models":[{"name":"models/gemini-a","supportedGenerationMethods":["generateContent"]},{"name":"models/embed","supportedGenerationMethods":["embedContent"]}]}"""))));
        Assert.True(GeminiSession.LooksLikeKey(" AQ.abcdefghijklmnopqrstuvw \n") && !GeminiSession.LooksLikeKey("sk-abcdefghijklmnopqrstuvw") && !GeminiSession.LooksLikeKey("AIza two words here now"));
    }

    [Fact]
    public async Task ThinkingIsOffWhereItCanBe()
    {
        async Task<JsonObject> Asked(string address, string model = "m")
        {
            var fake = new Server((_, _) => (200, "data: {\"choices\":[{\"delta\":{\"content\":\"done\"},\"finish_reason\":\"stop\"}]}\n\ndata: [DONE]\n\n"));
            using var s = new ServerSession(new Uri(address), model, "k", false, handler: fake);
            Assert.Equal(new[] { "done" }, await All(s.Lines("t")));
            return (JsonObject)JsonNode.Parse(fake.Seen.Single().Body)!;
        }
        Assert.Equal("disabled", (string?)(await Asked("https://api.deepseek.com"))["thinking"]!["type"]);
        Assert.False((bool)(await Asked("https://dashscope-intl.aliyuncs.com/compatible-mode/v1"))["enable_thinking"]!);
        foreach (var p in ModelChoice.Presets.Where(p => p.Address.Contains(".cn") || p.Address.Contains("volces")))
        {
            var (quick, strong) = ModelChoice.Known(p.Address);
            Assert.True(quick.Length > 0 && strong.Length == 0 && ModelChoice.KeyPage(p.Address) is not null, p.Name);
            var b = await Asked(p.Address, quick);
            Assert.Equal(p.Name == "Kimi", b.ContainsKey("reasoning_effort"));
            Assert.Equal(p.Name != "Kimi", b.ContainsKey("thinking"));
            Assert.Equal(p.Name == "MiniMax", b.ContainsKey("reasoning_split"));
        }
        Assert.True((await Asked("https://open.bigmodel.cn/api/paas/v4", "glm-5.4")).ContainsKey("reasoning_effort"));
        // A model that does not know the field is asked once more without it, and then always without it.
        var picky = new Server((_, body) => body.Contains("thinking") ? (400, "") : (200, "data: {\"choices\":[{\"delta\":{\"content\":\"done\"},\"finish_reason\":\"stop\"}]}\n\ndata: [DONE]\n\n"));
        using var again = new ServerSession(new Uri("https://api.deepseek.com"), "m", "k", false, handler: picky);
        Assert.Equal(new[] { "done" }, await All(again.Lines("t")));
        Assert.Equal(new[] { "done" }, await All(again.Lines("t")));
        Assert.Equal(3, picky.Seen.Count);
        var other = await Asked("https://api.openai.com/v1");
        Assert.True(!other.ContainsKey("thinking") && !other.ContainsKey("enable_thinking"));
    }

    private static async IAsyncEnumerable<string> Say(int wait, string[] lines, Exception? end = null, [EnumeratorCancellation] CancellationToken token = default)
    {
        await Task.Delay(wait, token);
        foreach (var l in lines) yield return l;
        if (end is not null) throw end;
    }

    [Fact]
    public async Task TheFirstAnswerLeads()
    {
        var soon = TimeSpan.FromMilliseconds(80);
        var who = new List<bool>();
        Assert.Equal(new[] { "a", "done" }, await All(Hedge.Race(t => Say(0, new[] { "a", "done" }, null, t), _ => throw new InvalidOperationException(), TimeSpan.FromSeconds(5), who.Add)));
        Assert.Equal(new[] { "b" }, await All(Hedge.Race(t => Say(5000, new[] { "a" }, null, t), t => Say(0, new[] { "b" }, null, t), soon, who.Add)));
        // The first one failed at once: the second is asked without waiting.
        Assert.Equal(new[] { "b" }, await All(Hedge.Race(t => Say(0, Array.Empty<string>(), new BrainError("no"), t), t => Say(0, new[] { "b" }, null, t), TimeSpan.FromSeconds(15), who.Add)));
        Assert.Equal(new[] { false, true, true }, who);
        // A failure after the first line is a failure: two answers are never mixed.
        await Assert.ThrowsAsync<BrainError>(async () => await All(Hedge.Race(t => Say(0, new[] { "a" }, new BrainError("no"), t), t => Say(0, new[] { "b" }, null, t), soon)));
        await Assert.ThrowsAsync<BrainError>(async () => await All(Hedge.Race(t => Say(0, Array.Empty<string>(), new BrainError("no"), t), _ => null, soon)));
        using var stop = new CancellationTokenSource(50);
        await Assert.ThrowsAnyAsync<OperationCanceledException>(async () => await All(Hedge.Race(t => Say(5000, new[] { "a" }, null, t), _ => null, TimeSpan.FromSeconds(9), token: stop.Token)));
    }

    // ---- listening ---------------------------------------------------------------------------------------------

    private static string Heard(string name, string text) => new JsonObject { ["serverContent"] = new JsonObject { [name] = new JsonObject { ["text"] = text } } }.ToJsonString();

    [Fact]
    public void WordsOfATalk()
    {
        var w = new LiveWords();
        Assert.Equal(new[] { LiveWords.Event.Ready }, w.Read("""{"setupComplete":{}}"""));
        w.Read(Heard("interimInputTranscription", "open Ed")); w.Read(Heard("interimInputTranscription", "open Edge"));
        Assert.Equal("open Edge", w.Text);
        // The owner goes on before the final words came: what was heard stays, once.
        w.More();
        w.Read(Heard("interimInputTranscription", "and search cats"));
        Assert.Equal("open Edge and search cats", w.Text);
        w.Read(Heard("inputTranscription", "Open Edge"));
        Assert.Equal("Open Edge and search cats", w.Text);
        w.Read(Heard("inputTranscription", "and search cats."));
        Assert.Equal("Open Edge and search cats.", w.Text);
        Assert.Equal(new[] { LiveWords.Event.Ended }, w.Read("""{"serverContent":{"generationComplete":true}}"""));
        Assert.Empty(w.Read("""{"serverContent":{"turnComplete":true}}"""));
        w.Fresh();
        w.Read(Heard("inputTranscription", "打開")); w.More(); w.Read(Heard("inputTranscription", "計算機"));
        Assert.Equal("打開計算機", w.Text);
        Assert.Empty(w.Read("not json"));
        Assert.True(!LiveWords.Settled(0.3, 0.3, false, true) && LiveWords.Settled(0.5, 0.5, false, true) && LiveWords.Settled(0.1, 0.1, true, true) && !LiveWords.Settled(1.9, 9, false, false) && LiveWords.Settled(0.8, 9, false, false, LiveWords.Nudge));
        Assert.Contains("\"languageCodes\":[\"yue-Hant-HK\",\"en-US\"]", LiveWords.Setup("yue-Hant-HK", "en-US", new[] { "Edge", "edge", "" }));
        Assert.Contains("\"customVocabulary\":[\"Edge\"]", LiveWords.Setup("yue-Hant-HK", "en-US", new[] { "Edge", "edge", "" }));
        Assert.Contains("\"data\":\"AAD/fwGA\"", LiveWords.Sound(new[] { 0f, 1f, -1f }));
    }

    /// <summary>A stand-in for Google's live transcription on this computer.</summary>
    private sealed class FakeGoogle : IDisposable
    {
        private readonly HttpListener http = new();
        public readonly List<string> Got = new();
        public int Connections, Port;
        /// <summary>Called after each end of a turn: what the server says. Null drops the connection.</summary>
        public Func<int, string[]?> Turn = _ => Array.Empty<string>();
        public FakeGoogle()
        {
            var probe = new System.Net.Sockets.TcpListener(IPAddress.Loopback, 0); probe.Start(); Port = ((IPEndPoint)probe.LocalEndpoint).Port; probe.Stop();
            http.Prefixes.Add($"http://127.0.0.1:{Port}/"); http.Start();
            _ = Task.Run(async () => { while (true) { HttpListenerContext c; try { c = await http.GetContextAsync(); } catch (Exception) { return; } _ = Serve(c); } });
        }
        public Uri Address(string key) => new($"ws://127.0.0.1:{Port}/live?key={key}");
        private int turns;
        private async Task Serve(HttpListenerContext c)
        {
            if (c.Request.QueryString["key"] == "bad") { c.Response.StatusCode = 403; c.Response.Close(); return; }
            var s = (await c.AcceptWebSocketAsync(null)).WebSocket; Interlocked.Increment(ref Connections);
            async Task Tell(string t) => await s.SendAsync(Encoding.UTF8.GetBytes(t), WebSocketMessageType.Text, true, default);
            var buffer = new byte[1 << 20];
            try
            {
                while (true)
                {
                    var n = 0; WebSocketReceiveResult r;
                    do { r = await s.ReceiveAsync(new ArraySegment<byte>(buffer, n, buffer.Length - n), default); n += r.Count; } while (!r.EndOfMessage);
                    if (r.MessageType == WebSocketMessageType.Close) return;
                    var text = Encoding.UTF8.GetString(buffer, 0, n);
                    lock (Got) Got.Add(text);
                    if (text.Contains("\"setup\"")) await Tell("""{"setupComplete":{}}""");
                    if (text != LiveWords.End) continue;
                    if (Turn(++turns) is not { } say) { s.Abort(); return; }
                    foreach (var t in say) await Tell(t);
                }
            }
            catch (Exception) { }
        }
        public void Dispose() => http.Close();
    }

    private const string Over = """{"serverContent":{"generationComplete":true}}""";

    [Fact]
    public void GeminiHearsAndReconnects() => Pump.Run(async () =>
    {
        using var google = new FakeGoogle();
        using var ear = new LiveEar(google.Address) { Key = "good" };
        google.Turn = _ => new[] { Heard("inputTranscription", "open Edge"), Over };
        var sound = new float[16000];
        await ear.Hear(sound[..8000], false);
        Assert.Equal("open Edge", await ear.Hear(sound, true));
        // All sound went out once, and only between the start and the end of the turn.
        lock (google.Got) Assert.True(google.Got[1] == LiveWords.Start && google.Got[^1] == LiveWords.End && google.Got.Count(g => g.Contains("audio/pcm")) == 10);
        ear.Clear();
        Assert.Equal(1, ear.Opened);
        // The connection drops in the middle: the whole talk goes again.
        google.Turn = n => n == 2 ? null : new[] { Heard("inputTranscription", "close it"), Over };
        Assert.Equal("close it", await ear.Hear(sound, true));
        Assert.Equal(2, google.Connections);
        ear.Clear();
        // Words without an end of turn are taken when they stand still.
        google.Turn = _ => new[] { Heard("interimInputTranscription", "scroll down") };
        Assert.Equal("scroll down", await ear.Hear(sound, true));
        ear.Clear();
        // No word at all.
        google.Turn = _ => Array.Empty<string>(); ear.Patience = 0.3;
        Assert.Null(await ear.Hear(sound, true));
        Assert.True(ear.Ready);
    });

    [Fact]
    public void ARefusedKeyIsToldOnce() => Pump.Run(async () =>
    {
        using var google = new FakeGoogle();
        using var ear = new LiveEar(google.Address) { Key = "bad" };
        var told = new List<string>(); ear.Problem += told.Add;
        Assert.Null(await ear.Hear(new float[16000], true));
        Assert.True(!ear.Ready && told.Count == 1 && !told[0].Contains("bad"));
        // A new key is tried at once.
        ear.Key = "good"; google.Turn = _ => new[] { Heard("inputTranscription", "hello there"), Over };
        Assert.Equal("hello there", await ear.Hear(new float[16000], true));
    });

    [Theory]
    [InlineData(48000)]
    [InlineData(44100)]
    [InlineData(16000)]
    [InlineData(8000)]
    public void SoundInPiecesIsTheSameSound(int rate)
    {
        var all = Enumerable.Range(0, rate / 2).Select(i => (float)(0.4 * Math.Sin(i * 2 * Math.PI * 440 / rate) + 0.1 * Math.Sin(i * 2 * Math.PI * 3000 / rate))).ToArray();
        var r = new Resampler(rate); var got = new List<float>();
        for (var i = 0; i < all.Length; i += 977) got.AddRange(r.Add(all.AsSpan(i, Math.Min(977, all.Length - i))));
        got.AddRange(r.Flush());
        var whole = AudioMath.Resample(all, rate);
        Assert.InRange(got.Count - whole.Length, -1, 1);
        for (var i = 0; i < Math.Min(got.Count, whole.Length); i++) Assert.Equal(whole[i], got[i], 5);
    }

    private sealed class FakeEar : IEar
    {
        public Queue<string?> Finals = new(); public string? Partly; public int Reads;
        public bool Cloud => false; public bool Ready => true;
        public void Wake() { } public void Clear() { }
        public Task<string?> Hear(IReadOnlyList<float> sound, bool last) { if (last) Reads++; return Task.FromResult(last ? Finals.Count > 0 ? Finals.Dequeue() : null : Partly); }
    }

    /// <summary>Sound pieces of 20 ms: a level per stretch of seconds.</summary>
    private static void Talk(HandsFree h, ref double at, params (double Seconds, float Level)[] parts)
    {
        foreach (var (seconds, level) in parts)
            for (var i = 0; i < seconds * 50; i++) { at += 0.02; h.Feed(Enumerable.Range(0, 320).Select(n => n % 2 == 0 ? level : -level).ToArray(), at); }
    }

    [Fact]
    public void HandsFreeEndsATalkAtAPause()
    {
        var ear = new FakeEar(); var h = new HandsFree(() => ear); double at = 0;
        var said = new List<string>(); var partial = new List<string>(); int cleared = 0, missed = 0;
        h.Words += (w, _) => said.Add(w); h.Partial += (w, _) => partial.Add(w); h.Cleared += () => cleared++; h.Missed += () => missed++;
        ear.Finals.Enqueue("open Edge and"); ear.Finals.Enqueue("open Edge and search cats"); ear.Partly = "open";
        // A breath after "and" does not end it.
        Talk(h, ref at, (1, 0.001f), (1, 0.1f), (1, 0.001f), (1, 0.1f), (1.2, 0.001f));
        Assert.Equal(new[] { "open Edge and search cats" }, said);
        Assert.Contains("open", partial);
        // A click is not a talk.
        Talk(h, ref at, (0.06, 0.1f), (1, 0.001f));
        Assert.True(said.Count == 1 && cleared == 1 && !h.Talking);
        // Stop does not wait for the full pause.
        ear.Finals.Enqueue("stop"); var before = at;
        Talk(h, ref at, (0.4, 0.1f), (0.3, 0.001f));
        Assert.Equal("stop", said[^1]);
        // Two reads without an answer.
        Talk(h, ref at, (1, 0.001f), (0.6, 0.1f), (1, 0.001f));
        Assert.Equal(1, missed);
    }

    [Theory]
    [InlineData("幫我稳下附近嘅餐廳", "幫我搵下附近嘅餐廳")]
    [InlineData("删咗，呢個檔案", "删咗呢個檔案")]
    [InlineData("打开sa three浏览器", "打开Safari浏览器")]
    [InlineData("企穩啲", "企穩啲")]
    [InlineData("sa three", "sa three")]
    public void SenseVoiceSlipsAreMended(string heard, string meant) => Assert.Equal(meant, Han.Mend(heard));

    [Theory]
    [InlineData("zh-HK", "zh-Hant")] [InlineData("zh-MO", "zh-Hant")] [InlineData("zh-TW", "zh-Hant")] [InlineData("zh-Hant-HK", "zh-Hant")]
    [InlineData("zh-CN", "zh-Hans")] [InlineData("zh-SG", "zh-Hans")] [InlineData("zh-Hans-HK", "zh-Hans")] [InlineData("en-HK", "en")] [InlineData("ja-JP", "en")]
    public void TheInterfaceFollowsWindows(string windows, string tongue) => Assert.Equal(tongue, Tongue.From(windows));

    [Fact]
    public void EveryTextHasBothScripts()
    {
        static string Slots(string s) => string.Concat(System.Text.RegularExpressions.Regex.Matches(s, @"\{~?(\d)}").Select(m => m.Groups[1].Value).Order().Distinct());
        foreach (var r in TongueWords.All)
        {
            // A translation may leave out what the owner does not need, but never asks for more than there is.
            Assert.True(Slots(r.Traditional).All(Slots(r.English).Contains) && Slots(r.Traditional) == Slots(r.Simplified), r.English);
            Assert.DoesNotContain("“", r.Traditional);
            Assert.DoesNotContain("「", r.Simplified);
            // Common characters that differ, to catch a text in the wrong script.
            Assert.DoesNotContain(r.Traditional, c => "这个们说话语键网络设开关闭输显错误请选择项应击页听时无还没为与对户连".Contains(c) && !"個話語鍵說網設開關閉輸顯錯請選擇項應擊頁聽時無還為與對戶連沒".Contains(c));
            Assert.DoesNotContain(r.Simplified, c => "這個們說話語鍵網絡設開關閉輸顯錯誤請選擇項應擊頁聽時無還沒為與對戶連麥".Contains(c));
        }
    }

    [Theory]
    [InlineData("Click “Delete all”?", "要點按「Delete all」嗎？")]
    [InlineData("Open cmd? You did not name it.", "要開啟 cmd 嗎？你沒有提到它。")]
    [InlineData("In use now: Ready to use qwen3:8b on localhost.", "目前使用：可以使用 localhost 上的 qwen3:8b。")]
    [InlineData("Claude Code for Windows is not installed. Open PowerShell and run: irm https://claude.ai/install.ps1 | iex. Then run claude and sign in.", null)]
    [InlineData("Paused, because another app uses the microphone.", "已暫停，因為另一個應用程式正在使用麥克風。")]
    [InlineData("Hold right Ctrl and speak", "按住右 Ctrl 鍵說話")]
    [InlineData("Gemini could not listen: quota. Using this PC's speech for now.", "Gemini 無法聆聽：quota。暫時改用這部電腦的語音模型。")]
    public void TextsWithNamesInside(string english, string? chinese)
    {
        var got = Tongue.In(english, Tongue.Traditional);
        Assert.NotNull(got);
        if (chinese is not null) Assert.Equal(chinese, got);
    }

    /// <summary>Reads the source: every text that a person can see is in the list.</summary>
    [Fact]
    public void NoTextIsForgotten()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (root is not null && !File.Exists(Path.Combine(root.FullName, "OpenGlide.Windows.slnx"))) root = root.Parent;
        var missing = new List<string>();
        var call = new System.Text.RegularExpressions.Regex(@"(?:DiveError|BrainError|Miss|Verdict\.Confirm|Verdict\.Deny|Finish|EndListening|SetAi|Note|Card|Head|Label|Plain|Say|Switch|\bT)\((\$?)""((?:[^""\\]|\\.)*)""(?=[,)])");
        foreach (var file in Directory.EnumerateFiles(Path.Combine(root!.FullName, "src"), "*.cs", SearchOption.AllDirectories).Where(f => !f.Contains("obj")))
            foreach (System.Text.RegularExpressions.Match m in call.Matches(string.Join("\n", File.ReadLines(file).Where(l => !l.TrimStart().StartsWith("//")))))
            {
                // A name inside becomes a word that nothing else has.
                var text = m.Groups[2].Value.Replace("\\\"", "\"");
                if (m.Groups[1].Length > 0) text = System.Text.RegularExpressions.Regex.Replace(text, @"\{(?:[^{}""]|\{[^}]*})*}", "7");
                if (text.Length > 1 && text != "OpenGlide" && Tongue.In(text, Tongue.Simplified) is null) missing.Add(Path.GetFileName(file) + ": " + text);
            }
        Assert.True(missing.Count == 0, string.Join("\n", missing.Distinct()));
    }

    [Fact]
    public void AMacReleaseIsNoUpdate()
    {
        Release R(string file) => new("v9.0.0", "https://github.com/" + Updates.Repository + "/releases/tag/v9.0.0", new[] { new ReleaseAsset(file, 5, Updates.Downloads + "v9.0.0/" + file) });
        Assert.Null(Updates.For(R("OpenGlide.dmg"), "0.4.3", System.Runtime.InteropServices.Architecture.X64));
        Assert.NotNull(Updates.For(R("OpenGlide-win-x64.zip"), "0.4.3", System.Runtime.InteropServices.Architecture.X64));
        Assert.Null(Updates.For(R("OpenGlide-win-x64.zip"), "9.0.0", System.Runtime.InteropServices.Architecture.X64));
    }

    [Fact]
    public void TheOtherEarStepsIn() => Pump.Run(async () =>
    {
        FakeEar local = new(); local.Finals.Enqueue("from this PC");
        using var google = new FakeGoogle();
        using var gemini = new LiveEar(google.Address) { Key = "bad" };
        var best = new BestEar(gemini, local);
        Assert.True(best.Cloud);
        Assert.Equal("from this PC", await best.Hear(new float[16000], true));
        Assert.Equal("local", best.Heard);
        best.Clear();
        // Google rests for a while after a failure.
        Assert.False(best.Cloud);
    });

    [Fact]
    public void AnotherSpeechModelStepsIn()
    {
        Assert.Equal(SpeechEngine.SenseVoice, SpeechModels.Pick(SpeechEngine.Parakeet, e => e == SpeechEngine.SenseVoice));
        Assert.Equal(SpeechEngine.Whisper, SpeechModels.Pick(SpeechEngine.Whisper, _ => true));
        Assert.Null(SpeechModels.Pick(SpeechEngine.Whisper, _ => false));
        foreach (var e in Enum.GetValues<SpeechEngine>()) { Assert.Equal(e, SpeechModels.Engine(SpeechModels.Word(e))); Assert.Equal(e, SpeechModels.For(e).Engine); }
        Assert.Equal("tokens.txt", SpeechModels.Entry(SpeechModels.SenseVoice, SpeechModels.SenseVoice.Folder + "/tokens.txt"));
        Assert.Null(SpeechModels.Entry(SpeechModels.SenseVoice, SpeechModels.SenseVoice.Folder + "/test_wavs/en.wav"));
    }
}
