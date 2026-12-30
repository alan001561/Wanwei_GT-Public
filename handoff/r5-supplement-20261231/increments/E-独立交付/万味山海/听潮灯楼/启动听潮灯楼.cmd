@echo off
setlocal
set "PYTHONUTF8=1"
python.exe -B "%~dp0harbor.py" play
if errorlevel 1 pause
endlocal
