# Z-MCP Hub UI 冒烟与截图：真实点击「健康检查全部服务」「读取工具列表」「主题」，逐张截取工具单窗口
param(
  [string]$Exe = '',
  [string]$Suite = $env:ZTOOLBOX_ROOT,
  [string]$AgentHubConfig = $env:Z_AGENTHUB_CONFIG,
  [string]$OutDir = '',
  [int]$HealthSeconds = 120,
  [int]$ToolsSeconds = 30
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Exe) { $Exe = Join-Path $root 'demos\lazarus\Binary\zmcphub-ui.exe' }
if (-not $OutDir) { $OutDir = Join-Path $root 'docs\screenshots' }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }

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
  [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr h);
  public static IntPtr FindMain(uint pid, string title) {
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
  public static List<string> Children(IntPtr parent) {
    var list = new List<string>();
    EnumChildWindows(parent, (h, l) => {
      var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
      var cls = new StringBuilder(128); GetClassName(h, cls, 128);
      list.Add(h + "|" + cls + "|" + sb + "|" + IsWindowEnabled(h));
      return true;
    }, IntPtr.Zero);
    return list;
  }
  public static IntPtr FindChild(IntPtr parent, string textPrefix) {
    IntPtr found = IntPtr.Zero;
    EnumChildWindows(parent, (h, l) => {
      var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
      if (sb.ToString().StartsWith(textPrefix)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static bool ChildEnabled(IntPtr parent, string textPrefix) {
    var b = FindChild(parent, textPrefix);
    return b != IntPtr.Zero && IsWindowEnabled(b);
  }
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

function Click-Button([IntPtr]$h, [string]$textPrefix) {
  $b = [UiDrive]::FindChild($h, $textPrefix)
  if ($b -eq [IntPtr]::Zero) { throw "未找到按钮：$textPrefix" }
  [void][UiDrive]::SendMessage($b, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)   # BM_CLICK
  Write-Output ("clicked {0}" -f $textPrefix)
}

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Exe
$argsList = @()
if ($Suite) { $argsList += "--suite=$Suite" }
if ($AgentHubConfig) { $argsList += "--agenthub-config=$AgentHubConfig" }
$psi.Arguments = ($argsList -join ' ')
$psi.WorkingDirectory = Split-Path -Parent $Exe
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$proc = [System.Diagnostics.Process]::Start($psi)
try {
  $h = [IntPtr]::Zero
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt 15000) {
    Start-Sleep -Milliseconds 300
    if ($proc.HasExited) { throw "UI 进程提前退出，退出码 $($proc.ExitCode)" }
    $h = [UiDrive]::FindMain([uint32]$proc.Id, 'Z-MCP Hub')
    if ($h -ne [IntPtr]::Zero) { break }
  }
  if ($h -eq [IntPtr]::Zero) { throw '未检测到主窗口' }
  Start-Sleep -Milliseconds 1500
  Save-Shot $h 'zmcphub-ui-main.png'

  Click-Button $h '健康检查全部服务'
  $sw2 = [Diagnostics.Stopwatch]::StartNew()
  while ($sw2.ElapsedMilliseconds -lt ($HealthSeconds * 1000) -and -not [UiDrive]::ChildEnabled($h, '健康检查全部服务')) { Start-Sleep -Milliseconds 500 }
  Start-Sleep -Milliseconds 1200
  Write-Output ("health wait {0:N1}s" -f ($sw2.ElapsedMilliseconds / 1000.0))
  Save-Shot $h 'zmcphub-ui-health.png'

  Click-Button $h '读取工具列表'
  $sw3 = [Diagnostics.Stopwatch]::StartNew()
  while ($sw3.ElapsedMilliseconds -lt ($ToolsSeconds * 1000) -and -not [UiDrive]::ChildEnabled($h, '健康检查全部服务')) { Start-Sleep -Milliseconds 300 }
  Start-Sleep -Milliseconds 800
  Save-Shot $h 'zmcphub-ui-tools.png'

  Click-Button $h '主题'
  Start-Sleep -Milliseconds 800
  Save-Shot $h 'zmcphub-ui-dark.png'
}
finally {
  if ($proc -and -not $proc.HasExited) { try { $proc.Kill() } catch {} }
}