
# NVIDIA Broadcast Volume Guard
# Restores selected NVIDIA Broadcast devices to 100% after resume.

$ErrorActionPreference = 'Stop'

$BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $BaseDir 'config.ini'
$ToolPath = Join-Path $BaseDir 'svcl.exe'
$LogPath = Join-Path $BaseDir 'VolumeGuard.log'

function Write-Log([string]$Message) {
    try {
        Add-Content -LiteralPath $LogPath `
            -Value ("{0:yyyy-MM-dd HH:mm:ss} {1}" -f (Get-Date), $Message) `
            -Encoding UTF8
    } catch {}
}

function Get-ConfigValue([string]$Name, [string]$Default) {
    if (Test-Path -LiteralPath $ConfigPath) {
        foreach ($Line in Get-Content -LiteralPath $ConfigPath) {
            if ($Line -match "^\s*$([regex]::Escape($Name))\s*=\s*(.*?)\s*$") {
                return $Matches[1]
            }
        }
    }

    return $Default
}

if (-not (Test-Path -LiteralPath $ToolPath)) {
    Write-Log 'ERROR: svcl.exe is missing.'
    exit 2
}

$SearchText = Get-ConfigValue 'SearchText' 'NVIDIA Broadcast'
$ProcessMicrophone = (Get-ConfigValue 'ProcessMicrophone' 'true') -match '^(?i:true|1|yes)$'
$ProcessSpeakers = (Get-ConfigValue 'ProcessSpeakers' 'true') -match '^(?i:true|1|yes)$'

if (-not $ProcessMicrophone -and -not $ProcessSpeakers) {
    Write-Log 'Both device types are disabled. Nothing to do.'
    exit 0
}

# Wait for Windows and NVIDIA Broadcast to restore audio devices.
Start-Sleep -Seconds 5

for ($Attempt = 1; $Attempt -le 12; $Attempt++) {
    try {
        $Output = & $ToolPath /scomma "" 2>$null | Out-String

        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($Output)) {
            throw 'Could not retrieve sound devices.'
        }

        $Devices = $Output | ConvertFrom-Csv

        # Find NVIDIA Broadcast endpoints.
        $MatchedDevices = @(
            $Devices | Where-Object {
                $_.Type -eq 'Device' -and (
                    $_.Name -like "*$SearchText*" -or
                    $_.'Device Name' -like "*$SearchText*" -or
                    $_.'Command-Line Friendly ID' -like "*$SearchText*" -or
                    $_.'Item ID' -like "*$SearchText*"
                )
            }
        )

        $Targets = @()

        if ($ProcessMicrophone) {
            $Targets += @(
                $MatchedDevices | Where-Object {
                    $_.Direction -eq 'Capture'
                }
            )
        }

        if ($ProcessSpeakers) {
            $Targets += @(
                $MatchedDevices | Where-Object {
                    $_.Direction -eq 'Render'
                }
            )
        }

        if ($Targets.Count -eq 0) {
            throw "No matching NVIDIA Broadcast devices found. Search: $SearchText"
        }

        $Failed = $false

        foreach ($Device in $Targets) {
            $TargetId = $Device.'Command-Line Friendly ID'

            if ([string]::IsNullOrWhiteSpace($TargetId)) {
                $TargetId = $Device.'Item ID'
            }

            if ([string]::IsNullOrWhiteSpace($TargetId)) {
                Write-Log "ERROR: Missing device ID for '$($Device.Name)'."
                $Failed = $true
                continue
            }

            $DeviceType = switch ($Device.Direction) {
                'Capture' { 'Microphone' }
                'Render'  { 'Speakers' }
                default   { $Device.Direction }
            }

            $VolumeOutput = & $ToolPath /Stdout /GetPercent $TargetId 2>$null |
                Out-String

            if ($LASTEXITCODE -ne 0) {
                Write-Log "ERROR: Cannot read $DeviceType volume: $($Device.Name)."
                $Failed = $true
                continue
            }

            $VolumeMatch = [regex]::Match(
                $VolumeOutput,
                '(?<!\d)(\d{1,3}(?:[.,]\d+)?)'
            )

            if (-not $VolumeMatch.Success) {
                Write-Log "ERROR: Invalid volume response for $DeviceType."
                $Failed = $true
                continue
            }

            $Current = [double]::Parse(
                $VolumeMatch.Groups[1].Value.Replace(',', '.'),
                [Globalization.CultureInfo]::InvariantCulture
            )

            if ($Current -lt 100) {
                & $ToolPath /SetVolume $TargetId 100 2>$null | Out-Null

                if ($LASTEXITCODE -eq 0) {
                    Write-Log "Corrected $DeviceType '$($Device.Name)': $Current% -> 100%."
                }
                else {
                    Write-Log "ERROR: Failed to set $DeviceType volume."
                    $Failed = $true
                }
            }
            else {
                Write-Log "$DeviceType '$($Device.Name)' already at $Current%. No change."
            }
        }

        if (-not $Failed) {
            Write-Log 'Resume check completed successfully.'
            exit 0
        }

    }
    catch {
        Write-Log "Attempt $Attempt failed: $($_.Exception.Message)"
    }

    Start-Sleep -Seconds 5
}

Write-Log 'ERROR: Resume check failed.'
exit 1
