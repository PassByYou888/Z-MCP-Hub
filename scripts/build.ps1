# Z-MCP Hub 构建脚本：调用 PascalMake 编译三工程（CLI / 自举 MCP / LCL 工作台）
# 用法：
#   .\scripts\build.ps1 [-Pmmake <pmmake.exe 路径>] [-DpiFixScript <apply_lcl_dpi_fix.py 路径>]
# 说明：不硬编码机器盘符；pmmake 依次取 -Pmmake、环境变量 PMMAKE_EXE、PATH 中的 pmmake。
param(
  [string]$Pmmake = '',
  [string]$DpiFixScript = '',
  [switch]$SkipDpiFix
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Push-Location $repo
try {
  if (-not $Pmmake) { $Pmmake = $env:PMMMAKE_EXE }
  if (-not $Pmmake) {
    $cmd = Get-Command pmmake.exe -ErrorAction SilentlyContinue
    if ($cmd) { $Pmmake = $cmd.Source }
  }
  if (-not $Pmmake -or -not (Test-Path -LiteralPath $Pmmake)) {
    throw '未找到 pmmake.exe：请用 -Pmmake 指定，或设置环境变量 PMMAKE_EXE，或把 pmmake 加入 PATH。'
  }
  Write-Host ("pmmake: {0}" -f $Pmmake)
  & $Pmmake 'pmmake.pms' '--build'
  if ($LASTEXITCODE -ne 0) { throw ("pmmake 构建失败，退出码 {0}" -f $LASTEXITCODE) }
  $bin = Join-Path $repo 'demos\lazarus\Binary'
  foreach ($name in @('zmcphub-cli.exe', 'zmcphub-mcp.exe', 'zmcphub-ui.exe')) {
    $p = Join-Path $bin $name
    if (-not (Test-Path -LiteralPath $p)) { throw "缺少构建产物: $name" }
    Write-Host ("built: {0} ({1} bytes)" -f $name, (Get-Item -LiteralPath $p).Length)
  }
  if (-not $SkipDpiFix -and $DpiFixScript -and (Test-Path -LiteralPath $DpiFixScript)) {
    & python $DpiFixScript --root $repo --fix
  }
}
finally {
  Pop-Location
}