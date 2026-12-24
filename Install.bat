@echo off
setlocal
cd /d "%~dp0"
if not exist "%~dp0svcl.exe" (
  echo SoundVolumeCommandLine is missing.
  echo Download the 64-bit version from:
  echo https://www.nirsoft.net/utils/sound_volume_command_line.html
  echo Extract svcl.exe into this folder, then run Install.bat again.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1"
if errorlevel 1 pause
