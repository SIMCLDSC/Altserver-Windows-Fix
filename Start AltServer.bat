@echo off
rem Starts AltServer for Linux in WSL and connects your iPhone to it over USB.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows\start.ps1" %*
pause
