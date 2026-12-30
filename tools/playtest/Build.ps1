param(
    [Parameter(Mandatory = $true)][string]$GodotPath,
    [string]$OutputDirectory,
    [string]$BuildId
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$godot = (Resolve-Path -LiteralPath $GodotPath).Path
$editor = $godot -replace '_console\.exe$', '.exe'
$console = $editor -replace '\.exe$', '_console.exe'
foreach ($binary in @($editor, $console)) {
    if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw "Godot runtime is missing: $binary" }
}
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $project 'builds' }
if (-not $BuildId) { $BuildId = 'The-Tenth-Chair-Playtest-' + (Get-Date -Format 'yyyyMMdd-HHmmss') }
if ($BuildId -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') { throw 'BuildId must be a simple filename.' }
$bundle = Join-Path $OutputDirectory $BuildId
$staging = Join-Path $project ".godot/playtest-staging/$BuildId"
$archive = "$bundle.zip"
foreach ($path in @($staging, $bundle, $archive)) {
    if (Test-Path -LiteralPath $path) { throw "Already exists. Choose a new BuildId: $path" }
}
New-Item -ItemType Directory -Path $staging, $bundle -Force | Out-Null
foreach ($entry in @('src', 'assets', 'content', 'main.tscn', 'project.godot')) {
    Copy-Item -LiteralPath (Join-Path $project $entry) -Destination $staging -Recurse
}
$stagedConfig = Join-Path $staging 'project.godot'
$config = [IO.File]::ReadAllText($stagedConfig)
$customSaves = '[application]' + [Environment]::NewLine + 'config/use_custom_user_dir=true' + [Environment]::NewLine + 'config/custom_user_dir_name="The Tenth Chair Playtest"'
[IO.File]::WriteAllText($stagedConfig, $config.Replace('[application]', $customSaves))
# Written without a byte order mark: Windows PowerShell 5.1 adds one with -Encoding utf8, and Godot then finds no presets.
[IO.File]::WriteAllText((Join-Path $staging 'export_presets.cfg'), @'
[preset.0]
name="Windows Playtest"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter=""

[preset.0.options]
binary_format/architecture="x86_64"
'@)

Copy-Item -LiteralPath (Join-Path $project 'tools/release/notices.gd') -Destination (Join-Path $staging '.godot-notices.gd')

$buildLog = Join-Path $staging 'build.log'
& $console --headless --path $staging --import --log-file $buildLog
if ($LASTEXITCODE -ne 0) { throw "Godot import failed. See $buildLog" }
& $console --headless --path $staging --script .godot-notices.gd -- (Join-Path $bundle 'GODOT-LICENSES.txt')
if ($LASTEXITCODE -ne 0) { throw 'Godot license export failed.' }
$pack = Join-Path $bundle 'TheTenthChair.pck'
& $console --headless --path $staging --export-pack 'Windows Playtest' $pack
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $pack)) { throw 'Godot pack export failed.' }

Copy-Item -LiteralPath $editor -Destination (Join-Path $bundle 'Godot.exe')
Copy-Item -LiteralPath $console -Destination (Join-Path $bundle 'Godot_console.exe')
foreach ($file in @('Playtest.cmd', 'Reopen.cmd', 'Launch.ps1', 'README.md')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $bundle
}
Copy-Item -LiteralPath (Join-Path $project 'assets/audio/CREDITS.md') -Destination (Join-Path $bundle 'AUDIO-CREDITS.md')
$revision = $BuildId
if (Get-Command git -ErrorAction SilentlyContinue) {
    $commit = & git -C $project rev-parse --short HEAD 2>$null
    if ($LASTEXITCODE -eq 0) { $revision = "$BuildId ($commit)" }
}
$revision | Set-Content -LiteralPath (Join-Path $bundle 'BUILD.txt') -Encoding utf8
Compress-Archive -LiteralPath $bundle -DestinationPath $archive -CompressionLevel Optimal
Get-Item -LiteralPath $archive | Select-Object FullName, Length
