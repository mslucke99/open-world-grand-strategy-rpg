param([switch]$Smoke)

$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
$report = Join-Path $PSScriptRoot "Reports/$stamp-$PID"
New-Item -ItemType Directory -Path $report -Force | Out-Null
$env:BANNERS_PLAYTEST_DIR = $report
$env:BANNERS_PLAYTEST_BUILD = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'BUILD.txt') -First 1)

$gameArguments = @('--diagnostics')
if ($Smoke) { $gameArguments += '--play=diagnostics' }
$runtime = Join-Path $PSScriptRoot 'Godot_console.exe'
$pack = Join-Path $PSScriptRoot 'BannersAndBoons.pck'
$engineLog = Join-Path $report 'engine.log'
Write-Host "Playtest reports: $report"
Push-Location -LiteralPath $PSScriptRoot
try {
    & $runtime --main-pack $pack --log-file $engineLog -- @gameArguments
    $gameExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $gameExitCode
