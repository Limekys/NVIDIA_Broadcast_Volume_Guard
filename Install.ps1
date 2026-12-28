
$ErrorActionPreference = 'Stop'

$TaskName = 'NVIDIA Broadcast Volume Guard'
$LauncherPath = Join-Path $PSScriptRoot 'RunVolumeGuard.vbs'
$ScriptHost = Join-Path $env:SystemRoot 'System32\wscript.exe'

foreach ($Path in @($LauncherPath, $ScriptHost, (Join-Path $PSScriptRoot 'VolumeGuard.ps1'))) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Required file not found: $Path"
    }
}

$Action = New-ScheduledTaskAction -Execute $ScriptHost -Argument "//B //NoLogo `"$LauncherPath`""
$UserId = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$Principal = New-ScheduledTaskPrincipal -UserId $UserId -LogonType Interactive -RunLevel Limited

# Some resumes only emit the Kernel-Power event.
$XPath = "*[System[(Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1) or (Provider[@Name='Microsoft-Windows-Kernel-Power'] and EventID=107)]]"

$TriggerClass = Get-CimClass -Namespace 'Root/Microsoft/Windows/TaskScheduler' -ClassName 'MSFT_TaskEventTrigger'
$Trigger = New-CimInstance -CimClass $TriggerClass -ClientOnly -Property @{
        Enabled = $true
        Subscription = "<QueryList><Query><Select Path='System'>$XPath</Select></Query></QueryList>"
    }

Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger `
    -Principal $Principal -Force | Out-Null

Write-Host ''
Write-Host 'Successfully installed!' -ForegroundColor Green
Write-Host 'The microphone will be checked after resume from sleep.'
Write-Host "Log: $(Join-Path $PSScriptRoot 'VolumeGuard.log')"
