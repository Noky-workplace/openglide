# Installs the real Claude Code on the test machine and gives it the flags ClaudeSession.cs uses. Nobody is signed in there, so it must answer with a login problem.
$ErrorActionPreference = "Stop"
irm https://claude.ai/install.ps1 | iex
$exe = "$env:USERPROFILE\.local\bin\claude.exe"
if (-not (Test-Path $exe)) { throw "No claude.exe at $exe" }
& $exe --version
"auth status: " + (& $exe auth status 2>&1 | Out-String)
$prompt = Join-Path $env:RUNNER_TEMP "prompt.txt"; "Answer done" | Set-Content $prompt
foreach ($more in @(@("claude-haiku-5-5"), @("claude-opus-5-6", "--effort", "low"))) {
  $info = [Diagnostics.ProcessStartInfo]::new($exe)
  foreach ($a in @("-p", "--model", $more[0], "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages", "--tools", "", "--strict-mcp-config", "--setting-sources", "",
                   "--disable-slash-commands", "--no-session-persistence", "--system-prompt-file", $prompt) + ($more | Select-Object -Skip 1)) { $info.ArgumentList.Add($a) }
  $info.RedirectStandardInput = $info.RedirectStandardOutput = $info.RedirectStandardError = $true
  $p = [Diagnostics.Process]::Start($info)
  $p.StandardInput.WriteLine('{"type":"user","message":{"role":"user","content":"hello"}}'); $p.StandardInput.Close()
  $out = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit(60000)) { $p.Kill(); throw "No answer in 60 s" }
  $said = $out.Result + $err.Result
  $said.Substring(0, [Math]::Min(1500, $said.Length))
  if ($said -match "unknown option|invalid") { throw "It does not take the flags" }
  if ($said -notmatch "(?i)log ?in") { throw "Expected a login problem" }
}
"The real Claude Code takes the flags"
exit 0
