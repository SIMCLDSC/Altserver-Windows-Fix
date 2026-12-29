@echo off
rem Sets up AltServer for Linux on Windows (WSL 2). For Wi-Fi mode too, run it from a terminal with -WiFi.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows\setup.ps1" %*
pause
