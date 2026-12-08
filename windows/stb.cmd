@echo off
rem Double-click this file for the menu, or run it from cmd.exe:
rem   windows\stb.cmd setup
rem   windows\stb.cmd start
rem   windows\stb.cmd unlock
rem   windows\stb.cmd clean
rem   windows\stb.cmd cleanup
rem Agents should call stb.ps1 directly: next, doctor, unlock -QueueOnly, unlock -WaitOnly
setlocal

if "%~1"=="" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0stb.ps1" help
    echo.
    pause
    exit /b 0
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0stb.ps1" %*
if errorlevel 1 pause
