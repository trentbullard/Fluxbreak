# Return only Godot's exit code. Each check owns its log and success criteria.
param(
    [Parameter(Mandatory)][string]$GodotExe,
    [Parameter(Mandatory)][string[]]$Arguments,
    [Parameter(Mandatory)][string]$LogPath,
    [Parameter(Mandatory)][string]$ErrorPath,
    [Parameter(Mandatory)][int]$TimeoutSeconds
)

$ErrorActionPreference = 'Stop'
$runCheck = {
    $process = Start-Process -FilePath $GodotExe -ArgumentList $Arguments -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $LogPath -RedirectStandardError $ErrorPath
    try {
        # Windows PowerShell needs the handle retained to read short-lived processes' exit codes.
        $null = $process.Handle
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            # The console launcher can have a separate rendering child. Stop only our own tree.
            taskkill.exe /PID $process.Id /T /F | Out-Null
            throw "Godot check exceeded $TimeoutSeconds seconds. Logs: $LogPath, $ErrorPath"
        }
        $process.WaitForExit()
        $process.ExitCode
    } finally {
        $process.Dispose()
    }
}

# Queue before launching so time spent waiting never consumes the check's timeout.
if ($Arguments -contains '--headless') {
    & $runCheck
} else {
    & "$PSScriptRoot\..\tools\invoke_gpu_capture.ps1" $runCheck
}
