# Starts the published OpenGlide.exe on a real Windows runner and checks it stays up.
# Proves: the app launches, survives 20 s of idle, keeps one instance, writes no crash log,
# and a second launch exits on its own. Saves a desktop screenshot for review.
param([string]$Exe = "out/win-x64/OpenGlide.exe", [string]$Shots = "out/smoke")
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $Shots | Out-Null
$logDir = Join-Path $env:LOCALAPPDATA "OpenGlide\logs"

function Save-Shot($name) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
  $bmp.Save((Join-Path $Shots "$name.png"))
  $g.Dispose(); $bmp.Dispose()
}

$p = Start-Process -FilePath $Exe -PassThru
Start-Sleep -Seconds 20
Save-Shot "after-start"
if ($p.HasExited) { throw "OpenGlide exited during start (code $($p.ExitCode))" }

$runKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$entry = (Get-ItemProperty -Path $runKey -Name OpenGlide -ErrorAction SilentlyContinue).OpenGlide
if ($entry -notlike '"*OpenGlide.exe"') { throw "Start at login is on by default, but the Run entry is '$entry'" }
Remove-ItemProperty -Path $runKey -Name OpenGlide

$second = Start-Process -FilePath $Exe -PassThru
if (-not $second.WaitForExit(15000)) { throw "A second launch did not hand over to the first and exit" }
if ($p.HasExited) { throw "The first instance died when a second launch started" }
Start-Sleep -Seconds 3
Save-Shot "after-second-launch"
# The rest of the window, page by page.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Name Wheel -Namespace Smoke -MemberDefinition '[DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint x, uint y, int data, nuint extra);'
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
[System.Windows.Forms.Cursor]::Position = [System.Drawing.Point]::new($screen.Width / 2, $screen.Height / 2)
1..3 | ForEach-Object { $page = $_; 1..28 | ForEach-Object { [Smoke.Wheel]::mouse_event(0x800, 0, 0, -120, 0) }; Start-Sleep -Milliseconds 700; Save-Shot "settings-$page" }

$crash = $false
if (Test-Path $logDir) {
  Copy-Item -Recurse $logDir (Join-Path $Shots "logs")
  $crash = Select-String -Path (Join-Path $logDir "*") -Pattern "Unhandled|FATAL|crash" -Quiet
}
Stop-Process -Id $p.Id -Force
# The same window in Chinese, once as the welcome and once as the settings.
$settings = Join-Path $env:APPDATA "OpenGlide\settings.json"
foreach ($look in @("zh-Hant", $false), @("zh-Hant", $true), @("zh-Hans", $true), @("zh-Hans", $true, "server")) {
  Start-Sleep 2
  New-Item -ItemType Directory -Force (Split-Path $settings) | Out-Null
  @{ interface = $look[0]; welcomed = $look[1]; engine = "sensevoice"; language = "yue-Hant-HK"; model = $look[2] ? @{ kind = "api"; address = "https://api.moonshot.cn/v1"; model = "kimi-k3.2-flash"; strong = "" } : @{ kind = "claude"; address = ""; model = ""; strong = "" } } | ConvertTo-Json | Set-Content $settings -Encoding utf8NoBOM
  $q = Start-Process -FilePath $Exe -PassThru
  Start-Sleep 8
  if ($look[1]) { Start-Process -FilePath $Exe -Wait; Start-Sleep 3 }
  if ($q.HasExited) { throw "OpenGlide exited in $($look[0])" }
  $name = "$($look[0])-$(if ($look[1]) { "settings" } else { "welcome" })$($look[2])"
  Save-Shot "$name-0"
  1..4 | ForEach-Object { $page = $_; 1..28 | ForEach-Object { [Smoke.Wheel]::mouse_event(0x800, 0, 0, -120, 0) }; Start-Sleep -Milliseconds 700; Save-Shot "$name-$page" }
  Stop-Process -Id $q.Id -Force
}
Remove-Item $settings
if ($crash) { throw "The log records an unhandled error. See the logs artifact." }
"Smoke test passed"
