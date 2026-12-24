@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Stop-ScheduledTask -TaskName 'NVIDIA Broadcast Volume Guard' -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName 'NVIDIA Broadcast Volume Guard' -Confirm:$false -ErrorAction SilentlyContinue; Write-Host 'Removed scheduled task.'"
pause
