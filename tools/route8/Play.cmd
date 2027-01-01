@echo off
setlocal
set "ENGINE=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if exist "%~dp0Godot_v4.7.2-stable_win64.exe" set "ENGINE=%~dp0Godot_v4.7.2-stable_win64.exe"
set "PCK=%~dp0HomewardOdyssey.pck"
if not exist "%ENGINE%" goto missing
if not exist "%PCK%" goto missing
set "APPDATA=%~dp0NewVoyage"
set "OPTIONS=--route8"
if /i "%~n0"=="Rewards" (
    set "APPDATA=%~dp0RewardPractice"
    set "OPTIONS=--route8 --rewards"
)
if /i "%~n0"=="Resume" set "APPDATA=%~dp0ContinuedVoyage"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%APPDATA%" goto missing
if /i "%~1"=="--check" goto check
start "" "%ENGINE%" --main-pack "%PCK%" --windowed --resolution 1280x720 -- %OPTIONS%
exit /b 0
:check
"%ENGINE%" --headless --main-pack "%PCK%" --quit-after 12 -- %OPTIONS%
exit /b %errorlevel%
:missing
echo Please extract the entire folder before playing.
echo Keep HomewardOdyssey.pck and the Godot 4.7.2 engine in the same writable folder.
pause
exit /b 1
