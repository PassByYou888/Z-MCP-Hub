# 打包 Z-MCP Hub 便携发布包：release\dist\Z-MCP-Hub-1.1.0-win64.zip（附 SHA-256 与字节数）
# 用法：.\scripts\package.ps1 [-Version 1.1.0]
param(
  [string]$Version = '1.1.0'
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$stageRoot = Join-Path $env:TEMP ('Z-MCP-Hub-stage-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$stage = Join-Path $stageRoot ('Z-MCP-Hub-' + $Version + '-win64')
$dist = Join-Path $repo 'release\dist'
$zip = Join-Path $dist ('Z-MCP-Hub-' + $Version + '-win64.zip')
New-Item -ItemType Directory -Force -Path $stage, $dist | Out-Null

$requiredBin = @('zmcphub-cli.exe', 'zmcphub-mcp.exe', 'zmcphub-ui.exe')
New-Item -ItemType Directory -Force -Path (Join-Path $stage 'bin') | Out-Null
foreach ($name in $requiredBin) {
  $src = Join-Path $repo ('demos\lazarus\Binary\' + $name)
  if (-not (Test-Path -LiteralPath $src)) { throw "缺少构建产物: $name（先运行 scripts\build.ps1）" }
  Copy-Item -LiteralPath $src -Destination (Join-Path $stage ('bin\' + $name)) -Force
}
# 同时保留仓库内约定路径 demos\lazarus\Binary\（README 快速开始按此路径书写），默认数据目录随之落在其下 data\
$demoBin = Join-Path $stage 'demos\lazarus\Binary'
New-Item -ItemType Directory -Force -Path $demoBin | Out-Null
foreach ($name in $requiredBin) { Copy-Item -LiteralPath (Join-Path $repo ('demos\lazarus\Binary\' + $name)) -Destination (Join-Path $demoBin $name) -Force }
foreach ($dir in @('src', 'app', 'cli', 'mcp', 'dep', 'docs', 'scripts', 'installer', 'tests', 'LICENSES')) {
  $src = Join-Path $repo $dir
  if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $stage $dir) -Recurse -Force }
}
foreach ($f in @('pmmake.pms', 'README.md', 'README_en.md', 'LICENSE', 'CHANGELOG.md', 'PLATFORM_COMPATIBILITY.md', 'THIRD_PARTY_NOTICES.md', 'llms.txt', '.gitignore')) {
  $src = Join-Path $repo $f
  if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $stage $f) -Force }
}
# 清理构建残留、临时目录、运行时数据与测试缓存
Get-ChildItem -LiteralPath $stage -Recurse -Directory -Force | Where-Object { $_.Name -in @('Temp', '__pycache__', 'data', 'dist') } | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object { Remove-Item -Recurse -Force -LiteralPath $_.FullName }
Get-ChildItem -LiteralPath $stage -Recurse -File -Force | Where-Object { $_.Extension -in @('.log', '.o', '.ppu', '.compiled', '.lps', '.dcu', '.bak', '.pyc') -or $_.Name -eq '.gitignore' } | ForEach-Object { Remove-Item -Force -LiteralPath $_.FullName }
# 校验关键文件
foreach ($rel in @(
  'bin\zmcphub-cli.exe', 'bin\zmcphub-mcp.exe', 'bin\zmcphub-ui.exe',
  'app\Z.McpHub.DashboardForm.lfm', 'app\Z.McpHub.DashboardForm.pas', 'app\Z.McpHub.Board.pas',
  'app\Z.McpHub.SettingsForm.lfm', 'app\Z.McpHub.SettingsForm.pas',
  'app\Z.McpHub.Form.lfm', 'app\Z.McpHub.Form.pas', 'app\zmcphub-ui.lpi', 'app\zmcphub-ui.lpr',
  'docs\screenshots\zmcphub-ui-main.png', 'docs\screenshots\zmcphub-ui-monitoring.png',
  'docs\screenshots\zmcphub-ui-dark.png', 'docs\screenshots\zmcphub-ui-settings.png',
  'docs\images\07-runtime-presentation-center.png',
  'docs\CLI.md', 'docs\MCP_API.md', 'installer\install.ps1', 'LICENSE', 'THIRD_PARTY_NOTICES.md'
)) {
  if (-not (Test-Path -LiteralPath (Join-Path $stage $rel))) { throw "打包缺少文件: $rel" }
}
$files = @(Get-ChildItem -LiteralPath $stage -Recurse -File -Force)
if ($files.Count -lt 350) { throw ("打包文件数异常偏少: {0}" -f $files.Count) }
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
Remove-Item -LiteralPath $stageRoot -Recurse -Force -ErrorAction SilentlyContinue
$item = Get-Item -LiteralPath $zip
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
Write-Host ("ZIP: {0}" -f $zip)
Write-Host ("SIZE: {0}" -f $item.Length)
Write-Host ("SHA256: {0}" -f $hash)
Write-Host ("FILES: {0}" -f $files.Count)