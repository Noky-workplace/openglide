using System.Net;
using System.Text;

namespace OpenGlide.Core.Tests;

// The twin of Tests/DiveCoreTests/ErrorCodeTests.swift.
public class ErrorCodeTests
{
    private sealed class Answer(int status) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken) =>
            Task.FromResult(new HttpResponseMessage((HttpStatusCode)status) { Content = new StringContent("", Encoding.UTF8, "text/event-stream") });
    }

    [Fact]
    public void ClaudeFailuresSayWhatToDo()
    {
        foreach (var signedOut in new[] { "Please run /login to sign in again.", "Invalid API key · Please run /login", "OAuth token has been revoked" })
        {
            var e = ClaudeSession.Failure(signedOut);
            Assert.Equal("claude_signed_out", e.Code); Assert.False(e.CanRetry); Assert.Contains("/login", e.Message);
        }
        foreach (var used in new[] { "You've hit your session limit · resets 5pm", "Credit balance is too low" })
        {
            var e = ClaudeSession.Failure(used);
            Assert.Equal("claude_limit", e.Code); Assert.False(e.CanRetry);
        }
        Assert.Equal("claude_server", ClaudeSession.Failure("API Error: 529 overloaded_error").Code);
        var other = ClaudeSession.Failure("Something new");
        Assert.Equal("claude_error", other.Code); Assert.True(other.CanRetry); Assert.Equal("Claude: Something new", other.Message);
    }

    [Fact]
    public void AnExitThatSpeaksOfSigningInIsNotRetried()
    {
        var t = new Tail();
        Assert.False(t.SignedOut);
        t.Add("Error: Invalid API key. Please run /login");
        Assert.True(t.SignedOut);
    }

    [Fact]
    public async Task ServerRefusalsAreNotRetried()
    {
        foreach (var (status, code) in new[] { (401, "api_key_rejected"), (402, "api_no_credit"), (404, "api_no_model"), (429, "api_limit") })
        {
            var s = new ServerSession(new Uri("https://refuse.test/v1"), "m", "k", false, handler: new Answer(status));
            var e = await Assert.ThrowsAsync<BrainError>(async () => { await foreach (var _ in s.Lines("hi")) { } });
            Assert.Equal(code, e.Code); Assert.False(e.CanRetry);
        }
        var busy = new ServerSession(new Uri("https://refuse.test/v1"), "m", "k", false, handler: new Answer(500));
        var b = await Assert.ThrowsAsync<BrainError>(async () => { await foreach (var _ in busy.Lines("hi")) { } });
        Assert.Equal("api_http_error", b.Code); Assert.True(b.CanRetry);
    }
}
