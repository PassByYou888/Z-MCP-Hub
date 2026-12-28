# 把 Z-MCP Hub 安装到 Z 系套件目录并登记到 Z-UpdateCenter 的 installed.json。
# 用法：
#   powershell -File installer\install.ps1 -SuiteRoot <套件根目录> [-PackageDir <解压后的发布包目录>]
param(
  [Parameter(Mandatory)][string]$SuiteRoot,
  [string]$PackageDir = '',
  [string]$McpServerId = 'z-mcphub'
)
$ErrorActionPreference = 'Stop'
if ($PackageDir -eq '') { $PackageDir = Split-Path -Parent $PSScriptRoot }
$id = 'z-mcphub'
$name = 'Z-MCP Hub'
$version = '1.0.1'
$target = Join-Path $SuiteRoot ('tools\' + $id)
New-Item -ItemType Directory -Force -Path $target | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $target 'bin') | Out-Null
foreach ($f in @('zmcphub-cli.exe', 'zmcphub-mcp.exe', 'zmcphub-ui.exe')) {
  $src = Join-Path $PackageDir ('bin\' + $f)
  if (-not (Test-Path -LiteralPath $src)) { throw "发布包缺少可执行文件: $src" }
  Copy-Item -LiteralPath $src -Destination (Join-Path $target ('bin\' + $f)) -Force
}
foreach ($doc in @('README.md', 'README_en.md', 'LICENSE', 'CHANGELOG.md', 'PLATFORM_COMPATIBILITY.md', 'THIRD_PARTY_NOTICES.md', 'llms.txt')) {
  $src = Join-Path $PackageDir $doc
  if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $target $doc) -Force }
}
foreach ($dir in @('docs', 'installer')) {
  $src = Join-Path $PackageDir $dir
  if (Test-Path -LiteralPath $src) {
    $dst = Join-Path $target $dir
    if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
    Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
  }
}
& (Join-Path $PSScriptRoot 'register_tool.ps1') -SuiteRoot $SuiteRoot -Id $id -Name $name -Version $version -InstallDir ('tools\' + $id)
Write-Host ("Installed {0} {1} to {2}" -f $name, $version, $target)
Write-Host ("提示：可执行文件在 {0}\bin\；接入 Z-AgentHub 请在工作台点「接入选中服务」或执行 zmcphub-cli config apply --server={1} --confirm。" -f $target, $McpServerId)