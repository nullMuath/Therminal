@echo off
setlocal
set THERMINAL_VIA_CMD=1
rem PowerShell 7 hands down its own module path, which Windows PowerShell cannot use
set PSModulePath=
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0therminal.ps1" %*
