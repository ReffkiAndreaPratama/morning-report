param(
    [string]$Time = '06:00',
    [string]$TaskName = 'Morning Report'
)

# Daftarkan laporan pagi sebagai Scheduled Task harian.
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$script = Join-Path $here 'morning_report.ps1'

$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $script) -WorkingDirectory $here
$trigger = New-ScheduledTaskTrigger -Daily -At $Time
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Description 'Laporan pagi: cuaca, disk, status rumah' -Force | Out-Null
Write-Host "Task '$TaskName' didaftarkan - jalan tiap hari jam $Time." -ForegroundColor Green
Write-Host 'Cek:  Get-ScheduledTask -TaskName "Morning Report"' -ForegroundColor DarkGray
