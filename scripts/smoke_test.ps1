# Z-MCP Hub CLI 冒烟测试：status / discover / selftest（不修改真实客户端配置）
# 用法：
#   .\scripts\smoke_test.ps1 [-Suite <ZToolBox 目录>] [-AgentHubConfig <z_agenthub.json>] [-SkipSelftest]
param(
  [string]$Suite = '',
  [string]$AgentHubConfig = '',
  [switch]$SkipSelftest
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$cli = Join-Path $repo 'demos\lazarus\Binary\zmcphub-cli.exe'
if (-not (Test-Path -LiteralPath $cli)) { throw "未找到 $cli，请先运行 scripts\build.ps1 或 pmmake pmmake.pms --build。" }
$globalArgs = @()
if ($Suite) { $globalArgs += "--suite=$Suite" }
if ($AgentHubConfig) { $globalArgs += "--agenthub-config=$AgentHubConfig" }

function Invoke-Step([string]$label, [string[]]$cliArgs, [int]$expectExit = 0) {
  Write-Host ("== {0}" -f $label)
  $out = & $cli @cliArgs 2>&1 | Out-String
  Write-Host ($out.Trim())
  if ($LASTEXITCODE -ne $expectExit) { throw ("{0} 失败：退出码 {1}" -f $label, $LASTEXITCODE) }
}

Invoke-Step 'status' (@('status', '--json') + $globalArgs)
Invoke-Step 'discover' (@('discover', '--json') + $globalArgs)
if (-not $SkipSelftest) {
  Invoke-Step 'selftest' (@('selftest', '--json') + $globalArgs)
}
Write-Host 'SMOKE OK'