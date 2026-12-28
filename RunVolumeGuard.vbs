Option Explicit

Dim shell, files, scriptPath, command
Set shell = CreateObject("WScript.Shell")
Set files = CreateObject("Scripting.FileSystemObject")
scriptPath = files.BuildPath(files.GetParentFolderName(WScript.ScriptFullName), "VolumeGuard.ps1")
command = """%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe""" & _
          " -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File """ & scriptPath & """"

' Start hidden, wait for the check and return its exit code to Task Scheduler.
WScript.Quit shell.Run(command, 0, True)
