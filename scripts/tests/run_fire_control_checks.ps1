param(
    [string]$GodotExe = $env:GODOT_EXE,
    [switch]$SkipImport,
    [string]$OutputDirectory = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($GodotExe) -or -not (Test-Path -LiteralPath $GodotExe)) {
    throw 'Set GODOT_EXE to the Godot console executable or pass -GodotExe.'
}
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $SkipImport) {
    & $GodotExe --headless --path $repoRoot --import --quit
    if ($LASTEXITCODE -ne 0) { throw 'Godot import failed.' }
}

# All phases use the same unique save, never the player's profile.
$id = [guid]::NewGuid().ToString('N')
$root = Join-Path ([System.IO.Path]::GetTempPath()) "fluxbreak-fire-control-$id"
New-Item -ItemType Directory -Path $root | Out-Null
$config = Get-Content -LiteralPath (Join-Path $repoRoot 'project.godot') -Raw
$config = [regex]::Replace($config, '(?m)^config/name=.*$', 'config/name="Fluxbreak Fire Control Validation"')
$config = [regex]::Replace($config, '(?m)^config/(use_custom_user_dir|custom_user_dir_name)=.*\r?\n', '')
$options = "[application]$([Environment]::NewLine)config/use_custom_user_dir=true$([Environment]::NewLine)config/custom_user_dir_name=""Fluxbreak Validation/$id"""
[System.IO.File]::WriteAllText((Join-Path $root 'project.godot'), $config.Replace('[application]', $options))
foreach ($folder in @('assets', 'content', 'scenes', 'scripts', 'systems', '.godot')) {
    New-Item -ItemType Junction -Path (Join-Path $root $folder) -Target (Join-Path $repoRoot $folder) | Out-Null
}
Write-Output "Isolated validation project: $root"
foreach ($phase in @('purchase', 'reload', 'combat', 'editor')) {
    $scene = if ($phase -in @('combat', 'editor')) { "fire_control_${phase}_checks" } else { 'fire_control_checks' }
    $log = Join-Path $root "$phase.log"
    $errors = Join-Path $root "$phase.stderr.log"
    $arguments = @('--path', ('"' + $root + '"'), '--fixed-fps', '60', '--quit-after', '1200',
        '--scene', "res://scripts/tests/$scene.tscn", '--', $phase)
    if ($phase -eq 'editor' -and $OutputDirectory) {
        $OutputDirectory = [System.IO.Path]::GetFullPath($OutputDirectory)
        New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
        $arguments = @('--resolution', '1280x720', '--position', '-32000,-32000', '--disable-vsync') + $arguments + @(('"--output=' + $OutputDirectory + '"'))
    } else {
        $arguments = @('--headless') + $arguments
    }
    $process = Start-Process -FilePath $GodotExe -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $log -RedirectStandardError $errors
    $handle = $process.Handle
    if (-not $process.WaitForExit(120000)) {
        Stop-Process -Id $process.Id -Force
        throw "Fire Control $phase timed out."
    }
    $process.WaitForExit()
    Get-Content -LiteralPath $log, $errors
    if ($process.ExitCode -ne 0 -or (Select-String -LiteralPath $log, $errors -Pattern 'ERROR:|WARNING:|leaked' -Quiet) -or
        -not (Select-String -LiteralPath $log -Pattern "FIRE_CONTROL_CHECKS $phase PASS" -Quiet)) {
        throw "Fire Control $phase failed."
    }
}
