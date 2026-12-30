@echo off
setlocal
cd /d "%~dp0"
set "TEMP=%~dp0"
set "TMP=%TEMP%"
set "PYTHONDONTWRITEBYTECODE=1"
set "PYTHONUTF8=1"
python -B -X utf8 "%~dp0play_far.py" %1
if errorlevel 1 pause
endlocal
