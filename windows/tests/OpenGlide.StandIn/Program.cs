using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace OpenGlide.StandIn;

/// <summary>
/// claude.exe for the order checks. "--window file" shows a small window with things to delete instead, and writes what is left to the file.
/// "delete both" does only the first one and says done, the way a quick AI did on a real Mac.
/// </summary>
internal static class Program
{
    [STAThread]
    private static int Main(string[] args)
    {
        if (args is ["--window", var file]) { Window(file); return 0; }
        if (args is ["auth", ..]) { Console.WriteLine("""{"loggedIn": true}"""); return 0; }
        var folder = AppContext.BaseDirectory;
        var at = Array.IndexOf(args, "--model");
        var model = at >= 0 ? args[at + 1] : "?";
        var input = new StreamReader(Console.OpenStandardInput(), new System.Text.UTF8Encoding(false));
        while (input.ReadLine() is { } line)
        {
            if (line.Trim().Length == 0) continue;
            var content = JsonNode.Parse(line)!["message"]!["content"]!;
            var text = content is JsonArray parts ? (string)parts[^1]!["text"]! : (string)content!;
            var steps = Plan(text, model, folder, out var wait);
            File.AppendAllText(Path.Combine(folder, "stand-in.jsonl"), new JsonObject { ["at"] = DateTime.Now.ToString("HH:mm:ss.fff"), ["model"] = model, ["request"] = Said(text), ["steps"] = string.Join(" | ", steps) }.ToJsonString() + "\n");
            Out("""{"type":"stream_event","event":{"type":"message_start"}}""");
            Thread.Sleep(wait);
            Out(new JsonObject { ["type"] = "stream_event", ["event"] = new JsonObject { ["type"] = "content_block_delta", ["delta"] = new JsonObject { ["type"] = "text_delta", ["text"] = string.Join("\n", steps) } } }.ToJsonString());
            Out("""{"type":"stream_event","event":{"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":9}}}""");
            Out("""{"type":"result","is_error":false}""");
        }
        return 0;
    }

    private static void Out(string s) { Console.Out.Write(s + "\n"); Console.Out.Flush(); }
    private static string Said(string text) => text[(text.LastIndexOf("\nRequest: ", StringComparison.Ordinal) + 10)..].Split('\n')[0];

    private static string[] Plan(string text, string model, string folder, out int wait)
    {
        wait = model.Contains("haiku") ? 700 : 1700;
        var said = Said(text).ToLowerInvariant();
        var begun = text.Contains("Steps already done");
        string? Find(string pattern) => Regex.Match(text, pattern, RegexOptions.Multiline) is { Success: true } m ? $"{m.Groups[1].Value} \"{m.Groups[2].Value.Trim()}\"" : null;
        if (said.Contains("never answers")) { wait = 60_000; return ["done"]; }
        if (said.Contains("hangs once"))
        {
            // Only the first process that is asked hangs.
            try { using var _ = new FileStream(Path.Combine(folder, "hung"), FileMode.CreateNew); wait = 20_000; } catch (IOException) { }
            return ["say \"Here is the answer\"", "done"];
        }
        if (said.Contains("write hello"))
        {
            var m = Regex.Match(text, @"^(\d+) (?:textarea|field) ", RegexOptions.Multiline);
            return begun ? ["done"] : m.Success ? [$"type {m.Groups[1].Value} \"hello from the check\"", "done"] : ["look"];
        }
        if (said.Contains("delete both"))
        {
            var next = Find(@"^(\d+) button (Delete \w+)");
            var asked = text.LastIndexOf("check: the owner meant", StringComparison.Ordinal);
            return next is not null && (!begun || asked >= 0) ? ["click " + next, "done"] : ["done"];
        }
        return ["done"];
    }

    private static void Window(string file)
    {
        var form = new Form { Text = "Check list", Width = 460, Height = 260, StartPosition = FormStartPosition.CenterScreen, TopMost = false };
        var row = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown };
        form.Controls.Add(row);
        void Save() => File.WriteAllText(file, string.Join(",", row.Controls.OfType<Button>().Select(b => b.Text)));
        foreach (var name in new[] { "Yoga", "Lunch" })
        {
            var b = new Button { Text = "Delete " + name, Width = 200, Height = 40 };
            b.Click += (_, _) => { row.Controls.Remove(b); Save(); };
            row.Controls.Add(b);
        }
        form.Shown += (_, _) => { form.Activate(); Save(); };
        Application.Run(form);
    }
}
