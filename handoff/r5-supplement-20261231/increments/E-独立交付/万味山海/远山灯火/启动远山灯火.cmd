@echo off
setlocal
python.exe -B -X utf8 "%~dp0stage.py" play
if errorlevel 1 pause
