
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
    }
    catch {
        Write-Warning "Could not write to '$LogPath': $($_.Exception.Message)"
    }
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
$Directions = @(
    if ((Get-ConfigValue 'ProcessMicrophone' 'true') -match '^(?i:true|1|yes)$') { 'Capture' }
    if ((Get-ConfigValue 'ProcessSpeakers' 'true') -match '^(?i:true|1|yes)$') { 'Render' }
)

if ($Directions.Count -eq 0) {
    Write-Log 'Both device types are disabled. Nothing to do.'
    exit 0
}

$Timer = [Diagnostics.Stopwatch]::StartNew()
Write-Log 'Resume check started.'

# Schedule each attempt from launch so time spent in svcl does not add up.
for ($Attempt = 1; $Attempt -le 4; $Attempt++) {
    $DelayMs = $Attempt * 5000 - $Timer.ElapsedMilliseconds
    if ($DelayMs -gt 0) {
        Start-Sleep -Milliseconds $DelayMs
    }

    try {
        $Output = & $ToolPath /scomma "" 2>$null | Out-String

        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($Output)) {
            throw 'Could not retrieve sound devices.'
        }

        $Targets = @(
            $Output | ConvertFrom-Csv | Where-Object {
                $_.Type -eq 'Device' -and $_.'Device State' -eq 'Active' -and
                $_.Direction -in $Directions -and (
                    $_.Name -like "*$SearchText*" -or
                    $_.'Device Name' -like "*$SearchText*" -or
                    $_.'Command-Line Friendly ID' -like "*$SearchText*" -or
                    $_.'Item ID' -like "*$SearchText*"
                )
            }
        )

        $Failed = $false
        foreach ($Direction in $Directions) {
            if ($Direction -notin $Targets.Direction) {
                Write-Log "Attempt $Attempt could not find an active $Direction device matching '$SearchText'."
                $Failed = $true
            }
        }

        foreach ($Device in $Targets) {
            $TargetId = $Device.'Item ID'

            if ([string]::IsNullOrWhiteSpace($TargetId)) {
                $TargetId = $Device.'Command-Line Friendly ID'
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

            $Volume = $Device.'Volume Percent'
            if ($Volume -notmatch '^\s*(?<Percent>\d{1,3}(?:[.,]\d+)?)\s*%\s*$') {
                Write-Log "ERROR: Invalid volume for $DeviceType '$($Device.Name)': '$Volume'."
                $Failed = $true
                continue
            }

            $Current = [double]::Parse(
                $Matches['Percent'].Replace(',', '.'),
                [Globalization.CultureInfo]::InvariantCulture
            )

            if ($Current -lt 100) {
                & $ToolPath /SetVolume $TargetId 100 2>$null | Out-Null

                if ($LASTEXITCODE -ne 0) {
                    Write-Log "ERROR: Failed to set $DeviceType volume."
                    $Failed = $true
                    continue
                }

                # With /Stdout, even a missing endpoint can return exit code 0.
                $Readback = (& $ToolPath /Stdout /GetPercent $TargetId 2>$null | Out-String).Trim()
                if ($Readback -notmatch '^100(?:[.,]0+)?$') {
                    Write-Log "ERROR: $DeviceType '$($Device.Name)' did not reach 100%. Readback: '$Readback'."
                    $Failed = $true
                    continue
                }

                Write-Log "Corrected $DeviceType '$($Device.Name)': $Current% -> 100%."
            }
            else {
                Write-Log "$DeviceType '$($Device.Name)' already at $Current%. No change."
            }
        }

        if (-not $Failed) {
            Write-Log "Resume check completed successfully on attempt $Attempt."
            exit 0
        }

    }
    catch {
        Write-Log "Attempt $Attempt failed: $($_.Exception.Message)"
    }

    if ($Timer.ElapsedMilliseconds -ge 20000) {
        break
    }
}

Write-Log 'ERROR: Resume check failed.'
exit 1
