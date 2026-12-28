@echo off
if "%~1"=="" (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" -Reopen
) else (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" -Open "%~1"
)
if errorlevel 1 pause
