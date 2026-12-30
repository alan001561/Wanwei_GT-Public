@echo off
setlocal
python -B -X utf8 "%~dp0launch.py" viewer
if errorlevel 1 pause
endlocal
