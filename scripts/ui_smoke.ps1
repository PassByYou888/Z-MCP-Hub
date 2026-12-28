# Z-MCP Hub UI smoke and screenshots (v1.1.0 runtime presentation center)
# Drives the real UI with keyboard shortcuts, runs a real health round against the
# suite, switches theme through the Settings dialog, tests fullscreen, and captures
# only the tool's own window via PrintWindow.
param(
  [string]$Exe = '',
  [string]$Suite = $env:ZTOOLBOX_ROOT,
  [string]$AgentHubConfig = $env:Z_AGENTHUB_CONFIG,
  [string]$OutDir = '',
  [string]$DataDir = '',
  [int]$RoundTimeoutSec = 200,
  [int]$IntervalSec = 6,
  [int]$RoundsWanted = 2
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Exe) { $Exe = Join-Path $root 'demos\lazarus\Binary\zmcphub-ui.exe' }
if (-not $OutDir) { $OutDir = Join-Path $root 'docs\screenshots' }
if (-not $DataDir) { $DataDir = Join-Path $env:TEMP ('zmcphub_ui_smoke_' + [Guid]::NewGuid().ToString('N').Substring(0,8)) }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }
if (Test-Path $DataDir) { Remove-Item $DataDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null

Add-Type -AssemblyName System.Drawing.Common -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class UiDrive {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  public static IntPtr FindMain(uint pid, string title) {
    IntPtr found = IntPtr.Zero; int bestArea = 0;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) {
        var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
        if (sb.ToString().Contains(title)) {
          RECT r; GetWindowRect(h, out r);
          int w = r.R - r.L, ht = r.B - r.T;
          if (w > 200 && ht > 150 && w * ht > bestArea) { bestArea = w * ht; found = h; }
        }
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static IntPtr FindTop(uint pid, string title) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) {
        var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
        if (sb.ToString().Contains(title)) { found = h; return false; }
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static IntPtr FindChildText(IntPtr parent, string textPrefix) {
    IntPtr found = IntPtr.Zero;
    EnumChildWindows(parent, (h, l) => {
      var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
      if (sb.ToString().StartsWith(textPrefix)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static void Key(IntPtr h, int vk) {
    PostMessage(h, 0x0100, (IntPtr)vk, IntPtr.Zero);
    System.Threading.Thread.Sleep(40);
    PostMessage(h, 0x0101, (IntPtr)vk, IntPtr.Zero);
  }
  public static void ClickChild(IntPtr parent, string prefix) {
    var b = FindChildText(parent, prefix);
    if (b == IntPtr.Zero) throw new Exception("child not found: " + prefix);
    SendMessage(b, 0x00F5, IntPtr.Zero, IntPtr.Zero);
  }
  public static int[] RectOf(IntPtr h) { RECT r; GetWindowRect(h, out r); return new int[] { r.L, r.T, r.R, r.B }; }
}
'@

function Save-Shot([IntPtr]$h, [string]$name) {
  $r = New-Object UiDrive+RECT
  [void][UiDrive]::GetWindowRect($h, [ref]$r)
  $w = $r.R - $r.L; $ht = $r.B - $r.T
  $bmp = New-Object System.Drawing.Bitmap($w, $ht)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $g.GetHdc()
  try { [void][UiDrive]::PrintWindow($h, $hdc, 2) } finally { $g.ReleaseHdc($hdc); $g.Dispose() }
  $path = Join-Path $OutDir $name
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $size = "{0}x{1}" -f $bmp.Width, $bmp.Height
  $bmp.Dispose()
  Write-Output ("saved {0} ({1})" -f $name, $size)
}

function Send-Key([IntPtr]$h, [int]$vk) {
  [UiDrive]::Key($h, $vk)
  Start-Sleep -Milliseconds 250
}

function Metrics-Rows([string]$path) {
  if (-not (Test-Path $path)) { return 0 }
  $lines = @(Get-Content $path -Encoding UTF8 | Where-Object { $_.Trim() -ne '' })
  return [Math]::Max(0, $lines.Count - 1)
}

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Exe
$argsList = @("--data-dir=$DataDir", "--no-autostart", "--light", "--interval=$IntervalSec")
if ($Suite) { $argsList += "--suite=$Suite" }
if ($AgentHubConfig) { $argsList += "--agenthub-config=$AgentHubConfig" }
$psi.Arguments = ($argsList -join ' ')
$psi.WorkingDirectory = Split-Path -Parent $Exe
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$proc = [System.Diagnostics.Process]::Start($psi)
$metricsPath = Join-Path $DataDir 'monitor\metrics.csv'
$eventsPath = Join-Path $DataDir 'monitor\events.log'
$iniPath = Join-Path $DataDir 'ui.ini'
try {
  $h = [IntPtr]::Zero
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt 15000) {
    Start-Sleep -Milliseconds 300
    if ($proc.HasExited) { throw "UI exited early with code $($proc.ExitCode)" }
    $h = [UiDrive]::FindMain([uint32]$proc.Id, 'Z-MCP Hub')
    if ($h -ne [IntPtr]::Zero) { break }
  }
  if ($h -eq [IntPtr]::Zero) { throw 'main window not found' }
  [void][UiDrive]::SetForegroundWindow($h)
  Start-Sleep -Milliseconds 1400
  Save-Shot $h 'zmcphub-ui-main.png'

  # Start monitoring with F5 and wait for one full real health round.
  Send-Key $h 0x74   # VK_F5
  $sw2 = [Diagnostics.Stopwatch]::StartNew()
  while ($sw2.ElapsedMilliseconds -lt ($RoundTimeoutSec * 1000)) {
    Start-Sleep -Milliseconds 500
    if ($proc.HasExited) { throw 'UI exited during health round' }
    if ((Metrics-Rows $metricsPath) -ge $RoundsWanted) { break }
  }
  $rows = Metrics-Rows $metricsPath
  if ($rows -lt $RoundsWanted) { throw "health rounds did not complete in ${RoundTimeoutSec}s (rows=$rows)" }
  Start-Sleep -Milliseconds 1600
  Send-Key $h 0x27   # VK_RIGHT: select the next service card
  Start-Sleep -Milliseconds 600
  Save-Shot $h 'zmcphub-ui-monitoring.png'
  Write-Output ("monitoring round complete: metrics rows={0}, elapsed={1:N1}s" -f $rows, ($sw2.ElapsedMilliseconds / 1000.0))

  # Settings dialog: open with F8, verify native controls, switch to dark theme, save.
  Send-Key $h 0x77   # VK_F8
  $dlg = [IntPtr]::Zero
  $sw3 = [Diagnostics.Stopwatch]::StartNew()
  while ($sw3.ElapsedMilliseconds -lt 5000) {
    Start-Sleep -Milliseconds 200
    $dlg = [UiDrive]::FindTop([uint32]$proc.Id, 'Z-MCP Hub · 设置')
    if ($dlg -ne [IntPtr]::Zero) { break }
  }
  if ($dlg -eq [IntPtr]::Zero) { throw 'settings dialog not found' }
  Start-Sleep -Milliseconds 600
  Save-Shot $dlg 'zmcphub-ui-settings.png'
  [UiDrive]::ClickChild($dlg, '深色监控大屏')
  Start-Sleep -Milliseconds 350
  [UiDrive]::ClickChild($dlg, '保存设置')
  $sw4 = [Diagnostics.Stopwatch]::StartNew()
  while ($sw4.ElapsedMilliseconds -lt 5000) {
    Start-Sleep -Milliseconds 200
    if ([UiDrive]::FindTop([uint32]$proc.Id, 'Z-MCP Hub · 设置') -eq [IntPtr]::Zero) { break }
  }
  Start-Sleep -Milliseconds 1300
  Send-Key $h 0x27   # select another service in dark theme
  Start-Sleep -Milliseconds 600
  Save-Shot $h 'zmcphub-ui-dark.png'
  if (-not (Test-Path $iniPath)) { throw 'ui.ini was not written by Save' }
  $iniText = Get-Content $iniPath -Encoding UTF8 -Raw
  if ($iniText -notmatch 'Dark=1') { throw "ui.ini did not persist dark theme: $iniText" }
  Write-Output 'settings dialog + dark theme persistence OK'

  # Fullscreen toggle (F11 / Esc) with geometry check.
  $before = [UiDrive]::RectOf($h)
  Send-Key $h 0x7A   # VK_F11
  Start-Sleep -Milliseconds 900
  $h = [UiDrive]::FindMain([uint32]$proc.Id, 'Z-MCP Hub')
  if ($h -eq [IntPtr]::Zero) { throw 'main window lost after F11' }
  $full = [UiDrive]::RectOf($h)
  $bw = $before[2] - $before[0]; $fw = $full[2] - $full[0]
  if ($fw -lt $bw) { throw "fullscreen did not grow window ($bw -> $fw)" }
  Send-Key $h 0x1B   # VK_ESCAPE
  Start-Sleep -Milliseconds 900
  $h = [UiDrive]::FindMain([uint32]$proc.Id, 'Z-MCP Hub')
  if ($h -eq [IntPtr]::Zero) { throw 'main window lost after Esc' }
  $after = [UiDrive]::RectOf($h)
  $aw = $after[2] - $after[0]
  if ([Math]::Abs($aw - $bw) -gt 40) { throw "fullscreen restore mismatch ($bw -> $fw -> $aw)" }
  Write-Output ("fullscreen toggle OK ({0}px -> {1}px -> {2}px)" -f $bw, $fw, $aw)

  # Stop monitoring (F6), verify events log, close window.
  Send-Key $h 0x75   # VK_F6
  Start-Sleep -Milliseconds 1200
  if (-not (Test-Path $eventsPath)) { throw 'events.log missing' }
  [void][UiDrive]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)  # WM_CLOSE
  if (-not $proc.WaitForExit(6000)) { try { $proc.Kill() } catch {} }
  Write-Output ("metrics.csv rows={0}; events={1} lines; data_dir={2}" -f (Metrics-Rows $metricsPath), @(Get-Content $eventsPath -Encoding UTF8).Count, $DataDir)
  Write-Output 'UI_SMOKE_OK'
}
finally {
  if ($proc -and -not $proc.HasExited) { try { $proc.Kill() } catch {} }
}