# Exercise the real machine-wide lock in separate processes without rendering.
param([string]$GodotExe = $env:GODOT_EXE)

$ErrorActionPreference = 'Stop'
$wrapper = Join-Path $PSScriptRoot '..\tools\invoke_gpu_capture.ps1'
$launcher = Join-Path $PSScriptRoot 'invoke_godot_check.ps1'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw 'Missing shared Godot check launcher.' }
if (-not $GodotExe -or -not (Test-Path -LiteralPath $GodotExe)) {
    throw 'Set GODOT_EXE to the Godot console executable or pass -GodotExe.'
}

$id = [guid]::NewGuid().ToString('N')
$log = Join-Path ([System.IO.Path]::GetTempPath()) "fluxbreak-gpu-$id.log"
$ready = [System.Threading.EventWaitHandle]::new($false, 'ManualReset', "Local\Fluxbreak.Ready.$id")
$headlessDone = [System.Threading.EventWaitHandle]::new($false, 'ManualReset', "Local\Fluxbreak.Headless.$id")
$job = $null
try {
    # Keep the owner alive after a failed capture: process exit must not be
    # what frees the lock for the waiting job.
    $job = Start-Job -ArgumentList $launcher, $id, $GodotExe, $log -ScriptBlock {
        param($launcher, $id, $GodotExe, $log)
        $ErrorActionPreference = 'Stop'
        $ready = [System.Threading.EventWaitHandle]::OpenExisting("Local\Fluxbreak.Ready.$id")
        $headlessDone = [System.Threading.EventWaitHandle]::OpenExisting("Local\Fluxbreak.Headless.$id")
        [void]$ready.WaitOne()
        $gate = [System.Threading.Mutex]::OpenExisting('Global\Fluxbreak.GpuCapture')
        try {
            if ($gate.WaitOne(0)) {
                $gate.ReleaseMutex()
                throw 'First capture did not hold the shared mutex.'
            }
        } finally { $gate.Dispose() }
        # --version takes both launch paths without creating a graphics device.
        $options = @{ GodotExe = $GodotExe; LogPath = $log; ErrorPath = "$log.err"; TimeoutSeconds = 10 }
        $code = & $launcher @options -Arguments @('--headless', '--version')
        if ($code -ne 0 -or -not (Get-Content -LiteralPath $log)) { throw 'Headless command failed.' }
        [void]$headlessDone.Set()
        & $launcher @options -Arguments @('--version')
    }
    try {
        & $wrapper {
            [void]$ready.Set()
            if (-not $headlessDone.WaitOne(15000)) {
                Receive-Job -Job $job
                throw 'Headless command blocked behind a capture.'
            }
            if (Wait-Job -Job $job -Timeout 1) { throw 'Second capture did not wait.' }
            throw 'Test capture failure'
        }
        throw 'Capture error was swallowed.'
    } catch {
        if ($_.Exception.Message -ne 'Test capture failure') { throw }
    }
    if (-not (Wait-Job -Job $job -Timeout 10)) { throw 'Lock not released after failure.' }
    $result = Receive-Job -Job $job
    if ($result -isnot [int] -or $result -ne 0) { throw 'Expected only the exit code of the queued check.' }
    Write-Output 'GPU_CAPTURE_CHECKS: PASS'
} finally {
    if ($job) { Remove-Job -Job $job -Force }
    $ready.Dispose()
    $headlessDone.Dispose()
    Remove-Item -LiteralPath $log, "$log.err" -ErrorAction SilentlyContinue
}
