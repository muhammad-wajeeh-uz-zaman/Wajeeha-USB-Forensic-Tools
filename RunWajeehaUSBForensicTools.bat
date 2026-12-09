@echo off
REM ============================================================
REM  Wajeeha USB Forensic Tools - Launcher (runs the .ps1 directly)
REM  Elevates to Administrator and runs the PowerShell GUI.
REM  If you've compiled WajeehaUSBForensicTools.exe instead, you
REM  don't need this file at all - just double-click the .exe.
REM ============================================================

:: Check for admin rights; if not elevated, relaunch elevated.
net session >nul 2>&1
if %errorlevel% NEQ 0 (
    echo Requesting administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"
echo Launching Wajeeha USB Forensic Tools ...
echo (This window stays open on purpose so any error text is readable.)
echo.
powershell -NoProfile -NoExit -ExecutionPolicy Bypass -File "%~dp0WajeehaUSBForensicTools.ps1"
