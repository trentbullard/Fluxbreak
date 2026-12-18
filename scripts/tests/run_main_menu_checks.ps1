param(
    [string]$GodotExe = $env:GODOT_EXE
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($GodotExe) -or -not (Test-Path -LiteralPath $GodotExe)) {
    throw 'Set GODOT_EXE to the Godot console executable or pass -GodotExe.'
}

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
& $GodotExe --headless --path $repoRoot --import --quit
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed.' }

# Picker changes and real run launches write only to this isolated save namespace.
$validationRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('fluxbreak-menu-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $validationRoot | Out-Null
$configText = Get-Content -LiteralPath (Join-Path $repoRoot 'project.godot') -Raw
$configText = [regex]::Replace($configText, '(?m)^config/name=.*$', 'config/name="Fluxbreak Menu Validation"')
[System.IO.File]::WriteAllText((Join-Path $validationRoot 'project.godot'), $configText)
foreach ($folder in @('assets', 'content', 'scenes', 'scripts', 'systems', '.godot')) {
    New-Item -ItemType Junction -Path (Join-Path $validationRoot $folder) -Target (Join-Path $repoRoot $folder) | Out-Null
}
Write-Output "Isolated validation project: $validationRoot"

$logPath = Join-Path $validationRoot 'main_menu_checks.log'
& $GodotExe --headless --path $validationRoot --fixed-fps 60 --scene 'res://scripts/tests/main_menu_checks.tscn' *> $logPath
$checkExit = $LASTEXITCODE
Get-Content -LiteralPath $logPath
if ($checkExit -ne 0) { throw 'Main menu checks failed.' }
if (Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|ERROR:|WARNING:|leaked' -Quiet) {
    throw 'Main menu checks emitted an engine error, warning, or leak.'
}
if (-not (Select-String -LiteralPath $logPath -Pattern 'MAIN_MENU_CHECKS: PASS' -Quiet)) {
    throw 'Main menu checks did not reach their success marker.'
}

# These checks quit the engine themselves. The frame limit is a watchdog,
# not the mechanism under test. Don't accelerate the audio mixer's clock.
foreach ($mode in @('exit', 'window', 'pause', 'timeout')) {
    $logPath = Join-Path $validationRoot "menu_shutdown_$mode.log"
    & $GodotExe --headless --path $validationRoot --max-fps 120 --quit-after 600 --scene 'res://scripts/tests/menu_shutdown_checks.tscn' -- $mode *> $logPath
    $checkExit = $LASTEXITCODE
    Get-Content -LiteralPath $logPath
    if ($checkExit -ne 0 -or (Select-String -LiteralPath $logPath -Pattern 'ERROR:|WARNING:|leaked' -Quiet) -or
        -not (Select-String -LiteralPath $logPath -Pattern 'MENU_SHUTDOWN: PASS' -Quiet)) {
        throw "Menu shutdown check failed: $mode."
    }
}

# Exercise the same graceful quit during flight with engine and port voices.
$logPath = Join-Path $validationRoot 'ship_audio_checks.log'
& $GodotExe --headless --path $validationRoot --max-fps 60 --quit-after 1800 --scene 'res://scripts/tests/ship_audio_checks.tscn' *> $logPath
$checkExit = $LASTEXITCODE
Get-Content -LiteralPath $logPath
if ($checkExit -ne 0 -or (Select-String -LiteralPath $logPath -Pattern 'ERROR:|WARNING:|leaked' -Quiet) -or
    -not (Select-String -LiteralPath $logPath -Pattern 'SHIP_AUDIO_CHECKS: PASS' -Quiet)) {
    throw 'Ship audio checks failed.'
}
