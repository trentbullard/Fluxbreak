<#
.SYNOPSIS
    Run one synchronous GPU capture at a time across Fluxbreak worktrees.
.DESCRIPTION
    Put the full capture inside the block, including any waits for child
    processes or MCP calls. Do not return after launching a background job.
.EXAMPLE
    & .\scripts\tools\invoke_gpu_capture.ps1 {
        & $env:GODOT_EXE @captureArgs
        if ($LASTEXITCODE -ne 0) { throw "Godot capture failed ($LASTEXITCODE)." }
    }
#>
param(
    [Parameter(Mandatory, Position = 0)]
    [scriptblock]$CaptureAction
)

$ErrorActionPreference = 'Stop'
$gpuMutex = [System.Threading.Mutex]::new($false, 'Global\Fluxbreak.GpuCapture')
try {
    try {
        if (-not $gpuMutex.WaitOne(0)) {
            Write-Host 'Waiting for the Fluxbreak GPU capture slot...'
            # Short waits allow PowerShell to process Ctrl+C while queued.
            while (-not $gpuMutex.WaitOne(1000)) { }
        }
    } catch [System.Threading.AbandonedMutexException] {
        # WaitOne granted us ownership when the previous owner exited.
    }

    try {
        & $CaptureAction
    } finally {
        $gpuMutex.ReleaseMutex()
    }
} finally {
    $gpuMutex.Dispose()
}
