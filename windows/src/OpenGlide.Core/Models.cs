using System.Text.Json;
using System.Text.Json.Serialization;

namespace OpenGlide.Core;

public enum ModelKind { Claude, ChatGpt, Local, Api }

/// <summary>Saves the kind as "claude", "chatgpt", "local" or "api", the same words the Mac app writes.</summary>
public sealed class ModelKindConverter : JsonConverter<ModelKind>
{
    public override ModelKind Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) => reader.GetString() switch
    {
        "claude" => ModelKind.Claude,
        "chatgpt" => ModelKind.ChatGpt,
        "local" => ModelKind.Local,
        "api" => ModelKind.Api,
        _ => throw new JsonException("Unknown model kind."),
    };

    public override void Write(Utf8JsonWriter writer, ModelKind value, JsonSerializerOptions options) => writer.WriteStringValue(value switch
    {
        ModelKind.Claude => "claude",
        ModelKind.ChatGpt => "chatgpt",
        ModelKind.Local => "local",
        _ => "api",
    });
}

/// <summary>
/// Where the app layer keeps API keys, one per server. Core never touches credential storage.
/// On Windows the app implements this over Credential Manager or DPAPI.
/// </summary>
public interface ISecretStore
{
    string? Get(string server);
    void Set(string server, string secret);
    void Delete(string server);
}

/// <summary>Which AI plans the requests that simple commands cannot handle.</summary>
public sealed record ModelChoice
{
    [JsonPropertyName("kind"), JsonConverter(typeof(ModelKindConverter))] public ModelKind Kind { get; set; }
    [JsonPropertyName("address")] public string Address { get; set; } = "";
    [JsonPropertyName("model")] public string Model { get; set; } = "";
    /// <summary>Takes over for hard requests. Empty means the same model.</summary>
    [JsonPropertyName("strong")] public string Strong { get; set; } = "";

    /// <summary>The Claude models of the plan. Haiku answers fastest and is what OpenGlide is tuned for; Opus takes the hard requests.</summary>
    public const string ClaudeQuick = "claude-haiku-5-5", ClaudeStrong = "claude-opus-5-6";
    public static readonly IReadOnlyList<(string Name, string Id)> ClaudeModels = new[]
        { ("Haiku 5.5 (fastest)", ClaudeQuick), ("Sonnet 5.5", "claude-sonnet-5-5"), ("Opus 5.6 (slower)", ClaudeStrong) };

    public ModelChoice() { }

    public ModelChoice(ModelKind kind, string address = "", string model = "", string strong = "")
    {
        Kind = kind; Address = address; Model = model; Strong = strong;
    }

    /// <summary>Plans started while the owner is still talking. Each one costs usage, or slows a local model down.</summary>
    [JsonIgnore]
    public int EarlyPlans => Kind switch { ModelKind.Claude => 3, ModelKind.ChatGpt or ModelKind.Api => 1, _ => 0 };

    public static readonly IReadOnlyList<(string Name, ModelKind Kind, string Address)> Presets = new[]
    {
        ("Ollama", ModelKind.Local, "http://localhost:11434/v1"), ("LM Studio", ModelKind.Local, "http://localhost:1234/v1"),
        ("OpenAI", ModelKind.Api, "https://api.openai.com/v1"), ("OpenRouter", ModelKind.Api, "https://openrouter.ai/api/v1"),
        ("Gemini", ModelKind.Api, GeminiSession.Address),
        ("DeepSeek", ModelKind.Api, "https://api.deepseek.com"),
        ("Qwen (China)", ModelKind.Api, "https://dashscope.aliyuncs.com/compatible-mode/v1"),
        ("Qwen (Singapore)", ModelKind.Api, "https://dashscope-intl.aliyuncs.com/compatible-mode/v1"),
        ("Kimi", ModelKind.Api, "https://api.moonshot.cn/v1"),
        ("GLM (Zhipu)", ModelKind.Api, "https://open.bigmodel.cn/api/paas/v4"),
        ("Doubao", ModelKind.Api, "https://ark.cn-beijing.volces.com/api/v3"),
        ("MiniMax", ModelKind.Api, "https://api.minimax.cn/v1"),
    };

    /// <summary>The models OpenGlide fills in for a server it knows: a quick one and a stronger one. Empty when the owner has to choose.</summary>
    public static (string Quick, string Strong) Known(string address)
    {
        if (!Uri.TryCreate(address.Trim(), UriKind.Absolute, out var u)) return ("", "");
        var host = u.Host.ToLowerInvariant();
        if (host == "generativelanguage.googleapis.com") return (GeminiSession.QuickModel, GeminiSession.StrongModel);
        if (host == "api.deepseek.com") return ("deepseek-flash", "deepseek-v4-pro");
        if (host.StartsWith("dashscope", StringComparison.Ordinal) && host.EndsWith(".aliyuncs.com", StringComparison.Ordinal)) return ("qwen3.7-flash", "qwen3.7-plus");
        return host switch
        {
            // One model each: their stronger ones think for seconds before the first step.
            "api.moonshot.cn" => ("kimi-k3.2-flash", ""), "open.bigmodel.cn" => ("glm-5v-turbo", ""),
            "ark.cn-beijing.volces.com" => ("doubao-seed-2-2-turbo-261215", ""), "api.minimax.cn" => ("MiniMax-M3", ""),
            _ => ("", ""),
        };
    }

    /// <summary>The page where the owner of a known server makes a key, or null.</summary>
    public static string? KeyPage(string address) => !Uri.TryCreate(address.Trim(), UriKind.Absolute, out var u) ? null : u.Host.ToLowerInvariant() switch
    {
        "generativelanguage.googleapis.com" => GeminiSession.KeyPage,
        "api.openai.com" => "https://platform.openai.com/api-keys",
        "openrouter.ai" => "https://openrouter.ai/settings/keys",
        "dashscope.aliyuncs.com" => "https://bailian.console.aliyun.com/cn-beijing/model/settings/api-key",
        "dashscope-intl.aliyuncs.com" => "https://modelstudio.console.alibabacloud.com/ap-southeast-1/settings/api-key",
        "api.deepseek.com" => "https://platform.deepseek.com/api_keys",
        "api.moonshot.cn" => "https://platform.kimi.com/console/api-keys",
        "open.bigmodel.cn" => "https://bigmodel.cn/usercenter/proj-mgmt/apikeys",
        "ark.cn-beijing.volces.com" => "https://ark.volcengine.com/region:cn-beijing/apiKey",
        "api.minimax.cn" => "https://platform.minimax.cn/user-center/basic-information/interface-key",
        _ => null,
    };

    /// <summary>
    /// The server to call. "Local" must be this PC, and any other server must be encrypted,
    /// because the names on screen go there.
    /// </summary>
    public Uri Server()
    {
        if (!Uri.TryCreate(Address.Trim(), UriKind.Absolute, out var url) || url.Host.Length == 0 || url.UserInfo.Length > 0
            || url.Query.Length > 0 || url.Fragment.Length > 0)
            throw new BrainError("That server address is not valid.", code: "ai_bad_address", canRetry: false);
        var host = url.Host.ToLowerInvariant();
        var scheme = url.Scheme.ToLowerInvariant();
        var here = host is "localhost" or "127.0.0.1" or "::1" or "[::1]";
        if (Kind == ModelKind.Local && !here) throw new BrainError("A local model must run on this PC, at localhost.", code: "ai_local_not_here", canRetry: false);
        if (!(scheme == "https" || (scheme == "http" && here))) throw new BrainError("The server address must start with https.", code: "ai_needs_https", canRetry: false);
        return url;
    }

    /// <summary>Keys are saved per server, so a key never goes to another one.</summary>
    [JsonIgnore]
    public string? KeyName
    {
        get
        {
            try { var u = Server(); return u.Host.ToLowerInvariant() + (u.IsDefaultPort ? "" : ":" + u.Port); }
            catch (BrainError) { return null; }
        }
    }

    /// <summary>Three places: two quick ones and a strong one. Quick ones may be the same object when it can answer twice at once.</summary>
    public (IBrain Fast, IBrain Spare, IBrain Strong) Brains(string folder, IReadOnlyList<string> apps, string? key)
    {
        switch (Kind)
        {
            case ModelKind.Claude:
            {
                var model = ClaudeModels.Any(m => m.Id == Model) ? Model : ClaudeQuick;
                return (new ClaudeSession(model, true, folder, apps), new ClaudeSession(model, true, folder, apps), new ClaudeSession(ClaudeStrong, false, folder, apps));
            }
            case ModelKind.ChatGpt:
                // CodexSession is not ported to Windows.
                throw new BrainError("ChatGPT sign-in is not available in OpenGlide for Windows. Choose Claude or another AI model.", code: "codex_missing", canRetry: false);
            default:
            {
                var url = Server();
                if (string.IsNullOrWhiteSpace(Model)) throw new BrainError("Choose a model first.", code: "ai_no_model", canRetry: false);
                var local = Kind == ModelKind.Local;
                if (!local && GeminiSession.Serves(url))
                {
                    var quickly = new GeminiSession(Model, key ?? "", apps, GeminiSession.QuickModel);
                    return (quickly, quickly, Strong.Length == 0 ? quickly : new GeminiSession(Strong, key ?? "", apps, Model));
                }
                var quick = new ServerSession(url, Model, key, local, apps);
                return (quick, quick, new ServerSession(url, Strong.Length == 0 ? Model : Strong, key, local, apps));
            }
        }
    }
}

/// <summary>Turns pieces of a reply into whole lines and leaves out think blocks, whose words could look like steps.</summary>
internal sealed class Reply
{
    private string text = "";
    private bool thinking;

    public List<string> Add(string more)
    {
        text += more;
        var output = new List<string>();
        int cut;
        while ((cut = text.IndexOf('\n')) >= 0)
        {
            if (Keep(text[..cut]) is { } line) output.Add(line);
            text = text[(cut + 1)..];
        }
        return output;
    }

    public List<string> End()
    {
        var left = text; text = "";
        return left.Length == 0 ? new() : Keep(left) is { } l ? new() { l } : new();
    }

    private string? Keep(string line)
    {
        var rest = line; var said = ""; var hid = false;
        while (true)
        {
            if (thinking)
            {
                hid = true;
                var end = rest.IndexOf("</think>", StringComparison.Ordinal);
                if (end < 0) break;
                thinking = false; rest = rest[(end + 8)..];
            }
            else if (rest.IndexOf("<think>", StringComparison.Ordinal) is var start and >= 0)
            {
                said += rest[..start]; thinking = true; rest = rest[(start + 7)..];
            }
            else if (rest.IndexOf("</think>", StringComparison.Ordinal) is var close and >= 0)
            {
                // Some models leave out the opening mark.
                hid = true; said = ""; rest = rest[(close + 8)..];
            }
            else { said += rest; break; }
        }
        return hid && Text.TrimSpaces(said).Length == 0 ? null : said;
    }
}
