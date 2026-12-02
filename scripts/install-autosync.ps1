# ===========================================================================
# Register a Windows scheduled task that runs scripts/sync.ps1 every ten
# minutes while you are logged in, so a script pushed to GitHub reaches the
# Code Editor without you doing anything.
#
#   .\scripts\install-autosync.ps1              install, ten minute interval
#   .\scripts\install-autosync.ps1 -Minutes 5   install, five minute interval
#   .\scripts\install-autosync.ps1 -Remove      remove it
#
# No administrator rights needed. The task runs as you, only while you are
# logged on, and writes to logs\autosync.log so you can see what it did.
# ===========================================================================

[CmdletBinding()]
param(
  [int]$Minutes = 10,
  [switch]$Remove
)

$ErrorActionPreference = 'Stop'

$TASK = 'myresearch GEE sync'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$sync = Join-Path $root 'scripts\sync.ps1'
$logs = Join-Path $root 'logs'
$log  = Join-Path $logs 'autosync.log'

if ($Remove) {
  if (Get-ScheduledTask -TaskName $TASK -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TASK -Confirm:$false
    Write-Host "Removed '$TASK'." -ForegroundColor Green
  }
  else {
    Write-Host "'$TASK' is not registered." -ForegroundColor Gray
  }
  exit 0
}

if (-not (Test-Path $sync)) {
  Write-Host "Cannot find $sync" -ForegroundColor Red
  exit 1
}
if ($Minutes -lt 1) {
  Write-Host 'Interval must be at least one minute.' -ForegroundColor Red
  exit 1
}

New-Item -ItemType Directory -Force -Path $logs | Out-Null

# A wrapper, so output is captured and a failure never raises a dialog.
$wrapper = Join-Path $root 'scripts\autosync-run.ps1'
@"
# Written by install-autosync.ps1. Runs the sync and appends to the log.
`$stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
try {
  `$out = & '$sync' 2>&1 | Out-String
  "[`$stamp]`n`$out" | Add-Content -Path '$log' -Encoding utf8
}
catch {
  "[`$stamp] FAILED: `$(`$_.Exception.Message)" | Add-Content -Path '$log' -Encoding utf8
}
# Keep the log to its last 2000 lines.
if (Test-Path '$log') {
  `$lines = Get-Content '$log'
  if (`$lines.Count -gt 2000) {
    `$lines[-2000..-1] | Set-Content '$log' -Encoding utf8
  }
}
"@ | Set-Content -Path $wrapper -Encoding utf8

$action = New-ScheduledTaskAction `
  -Execute 'powershell.exe' `
  -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$wrapper`"" `
  -WorkingDirectory $root

$trigger = New-ScheduledTaskTrigger -AtLogOn
$trigger.Repetition = (New-ScheduledTaskTrigger `
  -Once -At (Get-Date).AddMinutes(1) `
  -RepetitionInterval (New-TimeSpan -Minutes $Minutes) `
  -RepetitionDuration (New-TimeSpan -Days 3650)).Repetition

$settings = New-ScheduledTaskSettingsSet `
  -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries `
  -StartWhenAvailable `
  -MultipleInstances IgnoreNew `
  -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

if (Get-ScheduledTask -TaskName $TASK -ErrorAction SilentlyContinue) {
  Unregister-ScheduledTask -TaskName $TASK -Confirm:$false
}

Register-ScheduledTask `
  -TaskName $TASK `
  -Action $action `
  -Trigger $trigger `
  -Settings $settings `
  -Description 'Sync myresearch between GitHub and the Earth Engine Code Editor.' `
  | Out-Null

Write-Host ''
Write-Host "Registered '$TASK', every $Minutes minutes while you are logged in." -ForegroundColor Green
Write-Host "  log:    $log" -ForegroundColor Gray
Write-Host "  check:  Get-Content '$log' -Tail 30" -ForegroundColor Gray
Write-Host "  run now: Start-ScheduledTask -TaskName '$TASK'" -ForegroundColor Gray
Write-Host "  remove: .\scripts\install-autosync.ps1 -Remove" -ForegroundColor Gray
Write-Host ''
Write-Host 'Running it once now to confirm it works.' -ForegroundColor Cyan
Start-ScheduledTask -TaskName $TASK
Start-Sleep -Seconds 20
if (Test-Path $log) { Get-Content $log -Tail 25 }
else { Write-Host '  no log yet; check again in a minute.' -ForegroundColor Yellow }
