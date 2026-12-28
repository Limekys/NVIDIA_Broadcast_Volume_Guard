# NVIDIA Broadcast Volume Guard

Automatically restores NVIDIA Broadcast microphone and speaker volume to 100% after Windows wakes from sleep.

**Platform:** Windows 11

## Features

- Automatically detects NVIDIA Broadcast audio devices.
- Supports microphone (Capture) and speakers (Render).
- Identifies devices by name or description containing `NVIDIA Broadcast`.
- Uses device IDs to address the correct audio endpoints.
- Restores volume to 100% only when it is below 100%.
- Retries device detection if NVIDIA Broadcast is not ready after resume.
- Does not continuously monitor audio levels.
- Does not interfere with manual volume changes made after the resume correction.

## Requirements

- Windows 11.
- Windows Script Host with VBScript support for the hidden launcher.
- 64-bit SoundVolumeCommandLine (`svcl.exe`), included in this repository.

No additional downloads are required.

## Installation

1. Download or clone this repository.
2. Make sure all files remain in the same folder.
3. Run `Install.bat` as Administrator.
4. The installer registers a Windows Scheduled Task triggered by either `Kernel-Power` event 107 or `Power-Troubleshooter` event 1 in the System log. Run `Install.bat` again to update an existing task.

After installation, Task Scheduler runs `RunVolumeGuard.vbs` through `wscript.exe` on resume. The launcher starts PowerShell with its console hidden, waits for the check to finish and returns the result to Task Scheduler.

## Configuration

Edit `config.ini`:

```ini
; Search string in device name or description
SearchText=NVIDIA Broadcast

; Enable or disable individual device types
ProcessMicrophone=true
ProcessSpeakers=true
```

### Available options

| Setting | Description |
|---|---|
| `SearchText` | Text used to identify NVIDIA Broadcast devices |
| `ProcessMicrophone=true` | Enable microphone volume correction |
| `ProcessMicrophone=false` | Disable microphone volume correction |
| `ProcessSpeakers=true` | Enable speaker volume correction |
| `ProcessSpeakers=false` | Disable speaker volume correction |

Examples:

- Both enabled: corrects microphone and speakers.
- Only microphone enabled: corrects microphone only.
- Only speakers enabled: corrects speakers only.
- Both disabled: no volume changes are made.

Device detection uses endpoint direction:
- `Capture` — microphone / recording device.
- `Render` — speakers / playback device.

The script does not rely exclusively on the Windows display name, so renaming a device should not normally break detection.

## How It Works

After Windows resumes from sleep:

1. Starts the first check 5 seconds after launch. The task ignores additional resume triggers while a check is in progress.
2. Retrieves the available audio endpoints.
3. Searches for devices matching `SearchText`.
4. Selects active endpoints for the enabled Capture and Render directions.
5. Reads each selected device's current volume.
6. Sets volume to 100% if it is below 100% and reads it back to verify the change.
7. Exits as soon as all enabled devices are confirmed at 100%. If a device is missing or a correction fails, retries at 10, 15 and 20 seconds after launch.
8. Records operations and errors in `VolumeGuard.log`.

The script performs a one-time correction after resume. It does not continuously monitor audio levels or override subsequent manual changes.

## Logging and Troubleshooting

Log file: `VolumeGuard.log`

The log records:
- Processed devices.
- Previous and corrected volume levels.
- Devices already at 100%.
- Detection failures and other errors.

For manual testing, run:

```powershell
.\VolumeGuard.ps1
```

To inspect available audio devices:

```powershell
.\svcl.exe /scomma ""
```

Check the `Name`, `Device Name`, `Direction`, and device ID fields.

If a device is not detected, verify that `SearchText` matches its name or description.

## Uninstallation

Run `Uninstall.bat` to remove the scheduled task.

## Third-Party Software and License

This project includes SoundVolumeCommandLine (`svcl.exe`) by Nir Sofer (NirSoft).

- Official website: https://www.nirsoft.net/utils/sound_volume_command_line.html
- Copyright: © Nir Sofer.
- License: Freeware, subject to the redistribution terms published by NirSoft.

SoundVolumeCommandLine is distributed unmodified and free of charge in accordance with its original redistribution terms.

The NirSoft utility is third-party software and is not part of this project's own source code or license.

All rights to SoundVolumeCommandLine belong to its original author.

## Disclaimer

This project is provided "AS IS", without warranty of any kind.

The author is not responsible for any damage, data loss, or unexpected behavior resulting from its use.
