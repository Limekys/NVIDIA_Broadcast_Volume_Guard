
$ErrorActionPreference = 'Stop'

$TaskName = 'NVIDIA Broadcast Volume Guard'
$ScriptPath = Join-Path $PSScriptRoot 'VolumeGuard.ps1'
$PowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

if (-not (Test-Path $ScriptPath)) {
    throw "VolumeGuard.ps1 not found: $ScriptPath"
}

$TaskRun = "`"$PowerShell`" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`""

# Use single quotes inside XPath and escape the argument for schtasks.
$XPath = "*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]"

& schtasks.exe /Create `
    /TN $TaskName `
    /SC ONEVENT `
    /EC System `
    /MO $XPath `
    /TR $TaskRun `
    /F

if ($LASTEXITCODE -ne 0) {
    throw "Could not register resume event task. Exit code: $LASTEXITCODE"
}

Write-Host ''
Write-Host 'Successfully installed!' -ForegroundColor Green
Write-Host 'The microphone will be checked after resume from sleep.'
Write-Host "Log: $(Join-Path $PSScriptRoot 'VolumeGuard.log')"
