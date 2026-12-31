using OpenGlide.Core;
using Xunit;

namespace OpenGlide.Core.Tests;

public class StartAtLoginTests
{
    private const string Temp = @"C:\Users\me\AppData\Local\Temp\";

    [Fact]
    public void CommandQuotesThePath() => Assert.Equal("\"C:\\My Apps\\OpenGlide.exe\"", StartAtLogin.Command(@"C:\My Apps\OpenGlide.exe"));

    [Theory]
    [InlineData(null, false)]
    [InlineData(new byte[] { 2, 0, 0 }, false)]
    [InlineData(new byte[] { 3, 0, 0 }, true)]
    public void TaskManagerOffIsSeen(byte[]? value, bool off) => Assert.Equal(off, StartAtLogin.Disabled(value));

    [Theory]
    [InlineData(@"C:\Apps\OpenGlide\OpenGlide.exe", true)]
    [InlineData(@"C:\Users\me\AppData\Local\Temp\zip1\OpenGlide.exe", false)]
    [InlineData(@"C:\code\windows\src\OpenGlide.App\bin\Debug\net10.0\OpenGlide.exe", false)]
    [InlineData(@"C:\Program Files\dotnet\dotnet.exe", false)]
    public void OnlyAKeptCopyRegisters(string exe, bool yes) => Assert.Equal(yes, StartAtLogin.Registrable(exe, Temp));
}
