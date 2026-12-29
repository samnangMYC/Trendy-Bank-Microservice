# Starts run-next.ps1 every day. Run this yourself; to stop: Unregister-ScheduledTask "FLEXCUBE refactor"
param([string]$At = "20:00")
$run = Join-Path $PSScriptRoot "run-next.ps1"
$action = New-ScheduledTaskAction -Execute "powershell.exe" -WorkingDirectory (Resolve-Path "$PSScriptRoot\..\..") `
    -Argument "-NoProfile -ExecutionPolicy RemoteSigned -File `"$run`""
$trigger = New-ScheduledTaskTrigger -Daily -At $At
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Hours 6) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName "FLEXCUBE refactor" -Action $action -Trigger $trigger -Settings $settings `
    -Description "Runs the next approved step of tools/flexcube-refactor" -ErrorAction Stop | Out-Null
Write-Host "Scheduled every day at $At, while you are logged in."
