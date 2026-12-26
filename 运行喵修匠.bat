@echo off
setlocal
cd /d "%~dp0"

if not exist "%~dp0MiaoXiuJiang.ps1" (
    echo [ERROR] MiaoXiuJiang.ps1 not found.
    echo Keep this .bat in the same folder as the .ps1 file.
    pause
    exit /b 1
)

rem --- request administrator rights ---
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -WorkingDirectory '%~dp0' -Verb RunAs"
    exit /b
)

rem --- load the script as UTF-8 text so the Chinese UI never garbles ---
powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -Command "Set-Location -LiteralPath '%~dp0'; $c = [IO.File]::ReadAllText('%~dp0MiaoXiuJiang.ps1', [Text.Encoding]::UTF8); Invoke-Expression $c"

if errorlevel 1 (
    echo.
    echo [ERROR] MiaoXiuJiang failed to start.
    echo Check the log file in this folder, or right-click this bat and Run as administrator.
    echo.
    pause
)
