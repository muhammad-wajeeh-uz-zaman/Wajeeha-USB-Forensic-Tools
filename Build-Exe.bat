@echo off
REM ============================================================
REM  Wajeeha USB Forensic Tools - EXE Builder
REM
REM  Compiles WajeehaUSBForensicTools.ps1 into a single, standalone
REM  WajeehaUSBForensicTools.exe that:
REM    - has NO visible console/black window (pure GUI, like any
REM      normal Windows utility)
REM    - automatically asks for Administrator (UAC prompt) when
REM      double-clicked - no separate launcher needed
REM
REM  Run this file ONCE to build the EXE. After that, just give
REM  people the .exe - they don't need PowerShell knowledge, the
REM  .ps1, or this builder at all.
REM
REM  Requires internet access the first time, to install the free
REM  "ps2exe" PowerShell module (https://www.powershellgallery.com/packages/ps2exe).
REM ============================================================

echo ============================================================
echo  Wajeeha USB Forensic Tools - EXE Builder
echo ============================================================
echo.

cd /d "%~dp0"

echo [1/2] Checking for the ps2exe module (installs it if missing)...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "if (-not (Get-Module -ListAvailable -Name ps2exe)) { " ^
    "  Write-Host 'Installing ps2exe for the current user...'; " ^
    "  Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue; " ^
    "  Install-Module -Name ps2exe -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop " ^
    "} else { Write-Host 'ps2exe already installed.' }"

if %errorlevel% NEQ 0 (
    echo.
    echo Could not install ps2exe automatically. If you're offline, install it manually
    echo on a machine with internet access by running: Install-Module ps2exe -Scope CurrentUser
    echo then copy the module folder over, or run this builder again once online.
    pause
    exit /b 1
)

echo.
echo [2/2] Compiling WajeehaUSBForensicTools.ps1 into WajeehaUSBForensicTools.exe ...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "Import-Module ps2exe; " ^
    "Invoke-ps2exe -InputFile '%~dp0WajeehaUSBForensicTools.ps1' -OutputFile '%~dp0WajeehaUSBForensicTools.exe' -noConsole -requireAdmin -title 'Wajeeha USB Forensic Tools' -description 'USB AutoPlay protection, unhide, scan, write-protect and more' -company 'Wajeeha' -product 'Wajeeha USB Forensic Tools' -version '2.0.0.0'"

echo.
if exist "%~dp0WajeehaUSBForensicTools.exe" (
    echo ============================================================
    echo  SUCCESS: WajeehaUSBForensicTools.exe has been created.
    echo  You can now delete/ignore the .ps1 and .bat files and just
    echo  double-click the .exe like any normal application.
    echo ============================================================
) else (
    echo ============================================================
    echo  FAILED: the EXE was not created. Scroll up for the error.
    echo ============================================================
)

echo.
pause
