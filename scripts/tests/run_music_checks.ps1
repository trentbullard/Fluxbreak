param(
    [string]$GodotExe = $env:GODOT_EXE,
    [string]$MusicRoot = $env:FLUXBREAK_MUSIC_ROOT,
    [switch]$Rendered
)

$ErrorActionPreference = 'Stop'
$repo = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $MusicRoot) {
    $MusicRoot = Join-Path (Split-Path $repo) 'music\projects\fluxbreak\Run_Music\Godot_Practice'
}
if (-not (Test-Path -LiteralPath (Join-Path $MusicRoot 'Under_Load\Idle.wav'))) {
    throw 'Practice loops not found. Run Godot_Practice/export_under_load.py or pass -MusicRoot.'
}
& $GodotExe --headless --path $repo --import --quit
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed.' }

# Real menu navigation, deaths and restarts must not write to the player's save.
$id = [guid]::NewGuid().ToString('N')
$root = Join-Path ([System.IO.Path]::GetTempPath()) "fluxbreak-music-$id"
New-Item -ItemType Directory -Path $root | Out-Null
$config = Get-Content -LiteralPath (Join-Path $repo 'project.godot') -Raw
$config = [regex]::Replace($config, '(?m)^config/name=.*$', 'config/name="Fluxbreak Music Validation"')
$config = $config.Replace('[application]', "[application]`r`nconfig/use_custom_user_dir=true`r`nconfig/custom_user_dir_name=`"Fluxbreak Validation/$id`"")
[System.IO.File]::WriteAllText((Join-Path $root 'project.godot'), $config)
foreach ($folder in @('assets', 'content', 'scenes', 'scripts', 'systems', '.godot')) {
    New-Item -ItemType Junction -Path (Join-Path $root $folder) -Target (Join-Path $repo $folder) | Out-Null
}
Write-Output "Music validation: $root"
$log = Join-Path $root 'music.log'
$errors = Join-Path $root 'music.stderr.log'
$arguments = @('--path', ('"' + $root + '"'), '--max-fps', '60', '--scene', 'res://scripts/tests/run_music_checks.tscn')
if ($Rendered) {
    $arguments += @('--resolution', '1600x900', '--position', '-32000,-32000', '--audio-driver', 'Dummy')
} else {
    $arguments += '--headless'
}
$previous = $env:FLUXBREAK_MUSIC_ROOT
try {
    $env:FLUXBREAK_MUSIC_ROOT = [System.IO.Path]::GetFullPath($MusicRoot)
    $result = & "$PSScriptRoot\invoke_godot_check.ps1" -GodotExe $GodotExe -Arguments $arguments `
        -LogPath $log -ErrorPath $errors -TimeoutSeconds 120
} finally {
    $env:FLUXBREAK_MUSIC_ROOT = $previous
}
Get-Content -LiteralPath $log, $errors
if ($result -ne 0 -or (Select-String -LiteralPath @($log, $errors) -Pattern 'ERROR:|WARNING:|leaked' -Quiet) -or
    -not (Select-String -LiteralPath $log -Pattern 'RUN_MUSIC_CHECKS: PASS' -Quiet)) {
    throw 'Run music checks failed.'
}
