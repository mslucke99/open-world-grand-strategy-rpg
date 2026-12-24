@echo off
setlocal
cd /d "%~dp0"
rem Godot may be a loose exe, or an exe inside a folder of the same name (how Windows unzips it).
if not defined GODOT for %%F in ("%USERPROFILE%\Downloads\Godot_v4*_win64.exe") do set "GODOT=%%~fF"
if not defined GODOT for /d %%D in ("%USERPROFILE%\Downloads\Godot_v4*") do for %%F in ("%%~fD\Godot_v4*_win64.exe") do set "GODOT=%%~fF"
if not defined GODOT (
  echo Could not find Godot 4 in your Downloads folder.
  echo Set the GODOT environment variable to the full path of the Godot exe, then run this again.
  pause
  exit /b 1
)
if not exist ".godot\global_script_class_cache.cfg" (
  echo First run: preparing the project...
  "%GODOT%" --headless --path . --import >nul 2>&1
)
start "" "%GODOT%" --path . %*
