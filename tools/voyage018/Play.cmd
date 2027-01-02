@echo off
setlocal
set "PACK=%~dp0HomewardOdyssey.pck"
set "ENGINE=%~dp0runtime\Godot_v4.7.2-stable_win64.exe"
if not exist "%ENGINE%" set "ENGINE=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%ENGINE%" goto missing
if not exist "%PACK%" goto fromsource
if /i "%~1"=="--check" goto check
start "" "%ENGINE%" --main-pack "%PACK%" --windowed --resolution 1280x720 -- --voyage018
exit /b 0
:check
"%ENGINE%" --headless --main-pack "%PACK%" --quit-after 12 -- --voyage018
exit /b %errorlevel%
:fromsource
set "PROJECT=%~dp0..\..\game"
if not exist "%PROJECT%\project.godot" goto missing
if /i "%~1"=="--check" goto sourcecheck
start "" "%ENGINE%" --path "%PROJECT%" --windowed --resolution 1280x720 -- --voyage018
exit /b 0
:sourcecheck
"%ENGINE%" --headless --path "%PROJECT%" --quit-after 12 -- --voyage018
exit /b %errorlevel%
:missing
echo Extract the entire Homeward_v018 folder, then launch Play.cmd.
pause
exit /b 1
