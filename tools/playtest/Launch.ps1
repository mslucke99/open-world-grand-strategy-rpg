param([switch]$Smoke, [string]$Open, [switch]$Reopen)

$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
if ($Reopen -and -not $Open) {
    $newest = Get-ChildItem -Path (Join-Path $PSScriptRoot 'Reports') -Filter '*.save.dat' -Recurse -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime | Select-Object -Last 1
    if (-not $newest) { Write-Host 'No kept moments yet. F9 makes one while you play.'; exit 1 }
    $Open = $newest.FullName
}
if ($Open) { $Open = (Resolve-Path -LiteralPath $Open).ProviderPath }
$report = Join-Path $PSScriptRoot "Reports/$stamp-$PID"
New-Item -ItemType Directory -Path $report -Force | Out-Null
$env:BANNERS_PLAYTEST_DIR = $report
$env:BANNERS_PLAYTEST_BUILD = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'BUILD.txt') -First 1)
$env:BANNERS_PLAYTEST_OPEN = $Open

$gameArguments = @('--diagnostics')
if ($Smoke) { $gameArguments += '--play=diagnostics' }
$runtime = Join-Path $PSScriptRoot 'Godot_console.exe'
$pack = Join-Path $PSScriptRoot 'BannersAndBoons.pck'
$engineLog = Join-Path $report 'engine.log'
Write-Host "Playtest reports: $report"
if ($Open) { Write-Host "Opening the moment: $Open" }
Push-Location -LiteralPath $PSScriptRoot
try {
    & $runtime --main-pack $pack --log-file $engineLog -- @gameArguments
    $gameExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $gameExitCode
