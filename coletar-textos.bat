@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\coletar-textos.ps1" %*
pause
