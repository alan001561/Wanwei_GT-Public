@echo off
setlocal
cd /d "%~dp0"
set "TEMP=%~dp0player"
set "TMP=%TEMP%"
set "PYTHONDONTWRITEBYTECODE=1"
set "PYTHONUTF8=1"
python -B -X utf8 "%~dp0launch.py" play
if errorlevel 1 pause
endlocal