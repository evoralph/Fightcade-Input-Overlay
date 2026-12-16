@echo off
setlocal
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Launch-Overlay.ps1"
if errorlevel 1 pause
