@echo off
setlocal
cd /d "%~dp0"
if not exist "%~dp0install.ps1" (
    echo [ERROR] install.ps1 not found!
    echo Please extract the ZIP file completely before running, do not double-click inside the archive.
    pause
    exit /b 1
)
where powershell >nul 2>&1
if errorlevel 1 (
    echo [ERROR] powershell.exe not found on this system.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
if errorlevel 1 (
    echo.
    echo [ERROR] Installer exited with error code %errorlevel%.
)
echo.
pause
