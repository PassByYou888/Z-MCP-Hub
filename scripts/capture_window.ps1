# Z-MCP Hub 单窗口截图脚本（仅截取工具自身窗口，不做全桌面截图）
param(
  [string]$Exe = '',
  [string]$Arguments = '',
  [string]$Out = '',
  [int]$WaitMs = 10000,
  [switch]$KeepOpen
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Exe) { $Exe = Join-Path $root 'demos\lazarus\Binary\zmcphub-ui.exe' }
if (-not $Out) { $Out = Join-Path $root 'docs\screenshots\zmcphub-ui-main.png' }
$outDir = Split-Path -Parent $Out
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Force -Path $outDir | Out-Null }

Add-Type -AssemblyName System.Drawing.Common -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class WinCapNative {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  public static IntPtr FindVisible(uint pid, string title) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) {
        var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
        if (title.Length == 0 || sb.ToString().Contains(title)) { found = h; return false; }
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
'@

function Save-WindowShot([IntPtr]$h, [string]$path, [uint32]$flags) {
  $r = New-Object WinCapNative+RECT
  if (-not [WinCapNative]::GetWindowRect($h, [ref]$r)) { return $null }
  $w = $r.R - $r.L; $ht = $r.B - $r.T
  if ($w -le 0 -or $ht -le 0) { return $null }
  $bmp = New-Object System.Drawing.Bitmap($w, $ht)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $g.GetHdc()
  try { [void][WinCapNative]::PrintWindow($h, $hdc, $flags) } finally { $g.ReleaseHdc($hdc); $g.Dispose() }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $size = "{0}x{1}" -f $bmp.Width, $bmp.Height
  $bmp.Dispose()
  return $size
}

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Exe
$psi.Arguments = $Arguments
$psi.WorkingDirectory = Split-Path -Parent $Exe
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$proc = [System.Diagnostics.Process]::Start($psi)
try {
  $h = [IntPtr]::Zero
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt $WaitMs) {
    Start-Sleep -Milliseconds 300
    if ($proc.HasExited) { throw "UI 进程提前退出，退出码 $($proc.ExitCode)" }
    $h = [WinCapNative]::FindVisible([uint32]$proc.Id, 'Z-MCP Hub')
    if ($h -ne [IntPtr]::Zero) { break }
  }
  if ($h -eq [IntPtr]::Zero) { throw '未检测到可见主窗口（超时）' }
  Start-Sleep -Milliseconds 1500
  $size = Save-WindowShot $h $Out 2   # PW_RENDERFULLCONTENT
  if (-not $size) { throw '窗口截图失败' }
  Write-Output ("OK saved {0} {1} pid={2} hwnd={3}" -f $Out, $size, $proc.Id, $h)
}
finally {
  if (-not $KeepOpen -and $proc -and -not $proc.HasExited) {
    try { $proc.Kill() } catch {}
  }
}