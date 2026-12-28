param(
    [string]$ImLangCli = $env:ZIMLANG_CLI,
    [string]$FontStudioCli = $env:ZFONTSTUDIO_CLI
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$fontDir = Join-Path $root 'docs\diagrams\fonts'
$fontFile = Join-Path $fontDir 'Microsoft_YaHei_UI_28(CORE).zFont'
if (-not (Test-Path -LiteralPath $fontFile)) {
    if (-not $FontStudioCli -or -not (Test-Path -LiteralPath $FontStudioCli)) {
        throw 'Missing zfontstudio-cli.exe. Set ZFONTSTUDIO_CLI to build docs/diagrams/fonts/Microsoft_YaHei_UI_28(CORE).zFont.'
    }
    New-Item -ItemType Directory -Force -Path $fontDir | Out-Null
    & $FontStudioCli build 'Microsoft YaHei UI' --preset=core-sharp-28 --out=$fontDir --overwrite --json
    if ($LASTEXITCODE -ne 0) { throw 'zfontstudio-cli build failed.' }
}
if (-not $ImLangCli -or -not (Test-Path -LiteralPath $ImLangCli)) {
    throw 'Missing _337_ImLangCLI.exe. Set ZIMLANG_CLI to the Z.ImLang CLI path.'
}
$scripts = Get-ChildItem -LiteralPath (Join-Path $root 'docs\diagrams') -Filter '*.ims' | Sort-Object Name
foreach ($s in $scripts) {
    Write-Output "render $($s.Name)"
    & $ImLangCli -f $s.FullName -d (Join-Path $root 'docs\images')
    if ($LASTEXITCODE -ne 0) { throw "Z.ImLang render failed: $($s.Name)" }
}
Write-Output 'IMLANG_DIAGRAMS_OK'
