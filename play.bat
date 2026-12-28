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
rem Godot keeps its own list of the project's scripts and does not refresh it when the game is just played,
rem so an updated game would open an empty window. Refresh it whenever the scripts are not the ones it last saw.
if not exist ".godot" mkdir ".godot"
findstr /s /b /c:"class_name" src\*.gd > ".godot\scripts.new"
if not exist ".godot\global_script_class_cache.cfg" goto prepare
fc /b ".godot\scripts.new" ".godot\scripts.txt" >nul 2>&1 && goto play
:prepare
echo The game is new or has been updated: getting it ready. This takes a moment...
rem Twice: the first pass finds new scripts, the second loads the ones that use them.
start "" /wait /b "%GODOT%" --headless --path . --import >nul 2>&1
start "" /wait /b "%GODOT%" --headless --path . --import >nul 2>&1
copy /y ".godot\scripts.new" ".godot\scripts.txt" >nul
:play
start "" "%GODOT%" --path . %*
