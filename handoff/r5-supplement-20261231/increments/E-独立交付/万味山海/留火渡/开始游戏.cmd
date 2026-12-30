@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "root=%~dp0"
set "app=%~dp0engine\Godot_v4.8-stable_win64.exe"
set "playdir=%~dp0play"
set "userdata=%~dp0player"
if "%~1"=="--probe" set "userdata=%~dp0build\launch-probe"
if not exist "%app%" goto badpath
if not exist "%playdir%\project.godot" goto badpath
if not exist "%playdir%\voyage\liuhuo\story.gd" goto badpath
if not exist "%userdata%\tmp" md "%userdata%\tmp"
if not exist "%userdata%\tmp" goto badpath
set "APPDATA=%userdata%"
set "LOCALAPPDATA=%userdata%"
set "TEMP=%userdata%\tmp"
set "TMP=%TEMP%"
if "%~1"=="--probe" goto probe
start "" /D "%playdir%" "%app%" --path "%playdir%" --max-fps 60 --log-file "%userdata%\voyage.log"
exit /b %errorlevel%
:probe
start "" /wait /D "%playdir%" "%app%" --path "%playdir%" --max-fps 60 --log-file "%userdata%\voyage.log" --position -13000,-13000 --audio-driver Dummy --quit-after 120
exit /b %errorlevel%
:badpath
echo Please keep this launcher beside the game folders and check write access.
if not "%~1"=="--probe" pause
exit /b 1
