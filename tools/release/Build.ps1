# Packs one commit of the game for other people, and checks what it packed. See README.md beside this file.
# What ships is what is committed: nothing is taken from the working folder.
param(
    [Parameter(Mandatory = $true)][string]$GodotPath,
    [string]$Commit = 'HEAD',
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$engine = (Resolve-Path -LiteralPath $GodotPath).Path -replace '_console\.exe$', '.exe'
$console = $engine -replace '\.exe$', '_console.exe'
foreach ($binary in @($engine, $console)) {
    if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw "Godot is missing: $binary" }
}
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $project 'builds' }

$hash = & git -C $project rev-parse --short "$Commit^{commit}"
if ($LASTEXITCODE -ne 0) { throw "No such commit: $Commit" }
$config = (& git -C $project show "${hash}:project.godot") -join "`n"
if ($config -notmatch '(?m)^config/version="([0-9][0-9A-Za-z.-]*)"') { throw 'project.godot has no config/version.' }
$version = $Matches[1]
$name = "The-Tenth-Chair-$version"
$bundle = Join-Path $OutputDirectory $name
$archive = "$bundle.zip"
foreach ($path in @($bundle, $archive)) {
    if (Test-Path -LiteralPath $path) { throw "Already exists. Give the game a new config/version, or move the old one away: $path" }
}

$work = Join-Path ([IO.Path]::GetTempPath()) "banners-release-$hash-$PID"
$source = Join-Path $work 'source'
New-Item -ItemType Directory -Path $source, $bundle, (Join-Path $bundle 'Licences') -Force | Out-Null

function Invoke-Engine([string[]]$Arguments, [string]$Step) {
    $log = Join-Path $work "$($Step -replace '\W', '-').log"
    & $console --headless --path $source --log-file $log @Arguments | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "$Step failed. See $log" }
    if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet) { throw "$Step found broken scripts. See $log" }
}

# The commit, by itself in a folder
$parcel = Join-Path $work 'source.zip'
& git -C $project archive --format=zip -o $parcel $hash src assets content main.tscn project.godot
if ($LASTEXITCODE -ne 0) { throw 'git could not pack the commit.' }
Expand-Archive -LiteralPath $parcel -DestinationPath $source

# Saves in a folder of their own, the version with its commit, and F9 for notes. Written without a byte order mark, which Godot cannot read.
$settings = @('config/use_custom_user_dir=true', 'config/custom_user_dir_name="The Tenth Chair"', 'config/release=true') -join "`n"
$config = $config.Replace("config/version=`"$version`"", "config/version=`"$version ($hash)`"`n$settings")
[IO.File]::WriteAllText((Join-Path $source 'project.godot'), $config)
[IO.File]::WriteAllText((Join-Path $source 'export_presets.cfg'), @'
[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter=""

[preset.0.options]
binary_format/architecture="x86_64"
'@)

# Twice: the first pass finds the scripts, the second loads the ones that use them. Only the second has to be clean.
& $console --headless --path $source --log-file (Join-Path $work 'First-pass.log') --import | Out-Null
Invoke-Engine @('--import') 'Import'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'notices.gd') -Destination (Join-Path $source '.notices.gd')
Invoke-Engine @('--script', '.notices.gd', '--', (Join-Path $bundle 'Licences\Godot engine.txt')) 'Licences'
Remove-Item -LiteralPath (Join-Path $source '.notices.gd')
$pack = Join-Path $bundle 'The Tenth Chair.pck'
Invoke-Engine @('--export-pack', 'Windows', $pack) 'Export'
if (-not (Test-Path -LiteralPath $pack)) { throw 'The export made no pack.' }

# The engine looks for a pack with its own name beside it. It is shipped as it came, so its signature still holds.
$game = Join-Path $bundle 'The Tenth Chair.exe'
Copy-Item -LiteralPath $engine -Destination $game
Copy-Item -LiteralPath (Join-Path $source 'assets/audio/CREDITS.md') -Destination (Join-Path $bundle 'Licences\Recordings.txt')
$readme = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'READ ME FIRST.txt')).Replace('{VERSION}', $version) -replace "`r?`n", "`r`n"
[IO.File]::WriteAllText((Join-Path $bundle 'READ ME FIRST.txt'), $readme)

# --- and now look at it as somebody would who has never seen this computer
$problems = @()
if ((Get-AuthenticodeSignature -LiteralPath $game).Status -ne 'Valid') { $problems += 'The signature of the engine does not hold.' }
$latin = [Text.Encoding]::GetEncoding(28591)
foreach ($file in Get-ChildItem -LiteralPath $bundle -Recurse -File | Where-Object { $_.FullName -ne $game }) {
    $bytes = $latin.GetString([IO.File]::ReadAllBytes($file.FullName))
    foreach ($word in @($env:USERNAME, $env:USERPROFILE, (& git -C $project config user.email), (& git -C $project config user.name))) {
        if ($word -and $bytes.IndexOf($word, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $problems += "$($file.Name) contains '$word'." }
    }
}
# Run from another folder, with no arguments that name the pack, and with saves that go nowhere near yours.
$home_ = Join-Path $work 'appdata'
New-Item -ItemType Directory -Path $home_ -Force | Out-Null
$kept = $env:APPDATA
$env:APPDATA = $home_
try {
    foreach ($test in @('compile', 'loop')) {
        $said = Join-Path $work "check-$test.txt"
        $run = Start-Process -FilePath $game -ArgumentList '--headless', '--', "--test=$test" -WorkingDirectory $work -RedirectStandardOutput $said -RedirectStandardError "$said.errors" -PassThru -WindowStyle Hidden
        if (-not $run.WaitForExit(120000)) { $run.Kill(); $problems += "The check '$test' did not end." }
        $words = [IO.File]::ReadAllText($said) + [IO.File]::ReadAllText("$said.errors")
        $wanted = @{ compile = 'compiled \d+'; loop = 'loop ok' }[$test]
        if ($words -notmatch $wanted -or $words -match 'SCRIPT ERROR|BAD ') { $problems += "The check '$test' failed. See $said" }
    }
} finally { $env:APPDATA = $kept }
if (-not (Test-Path -LiteralPath (Join-Path $home_ 'The Tenth Chair'))) { $problems += 'The game did not keep its saves in a folder of its own.' }
if ($problems) { throw "Do not send this one out:`n  " + ($problems -join "`n  ") }

Compress-Archive -LiteralPath $bundle -DestinationPath $archive -CompressionLevel Optimal
Remove-Item -LiteralPath $work -Recurse -Force
[pscustomobject]@{
    Version = $version
    Commit  = $hash
    File    = $archive
    MB      = [math]::Round((Get-Item -LiteralPath $archive).Length / 1MB, 1)
    SHA256  = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
} | Format-List
