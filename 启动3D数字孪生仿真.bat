@echo off
title 3D Digital Twin Launcher
cd /d "%~dp0"

echo ==========================================================
echo   Stacker Crane 3D Digital Twin - Portable Launcher
echo   Starting local offline server...
echo ==========================================================
echo.

REM Verify REAL Python (Microsoft Store stub fails with exit code 9009)
python -c "import http.server, socketserver" >nul 2>nul
if %errorlevel%==0 (
    echo [Mode] Using Python HTTP Server
    python -u "%~dp0server.py"
    if %errorlevel%==0 goto :end
)

py -3 -c "import http.server, socketserver" >nul 2>nul
if %errorlevel%==0 (
    echo [Mode] Using Py Launcher HTTP Server
    py -3 -u "%~dp0server.py"
    if %errorlevel%==0 goto :end
)

echo [Mode] Using Built-in Windows PowerShell Server (Zero Dependencies)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"

:end
echo.
echo Server stopped. Press any key to close.
pause
