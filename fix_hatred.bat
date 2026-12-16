@echo off
setlocal
title Hatred Mod Fixer

echo =========================================================
echo             Hatred Modern Mod Fixer ^& Patcher
echo =========================================================
echo.

if not exist "%~dp0fix_hatred.ps1" (
    echo [ERROR] fix_hatred.ps1 was not found next to this file.
    echo Keep fix_hatred.bat, fix_hatred.ps1 and mod_descriptors\ together.
    pause
    exit /b 1
)

set "TARGET_DIR=%~1"

if not defined TARGET_DIR if exist "%CD%\Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" set "TARGET_DIR=%CD%"
if not defined TARGET_DIR if exist "%~dp0Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" set "TARGET_DIR=%~dp0"
if not defined TARGET_DIR if exist "C:\Games\Hatred\Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" set "TARGET_DIR=C:\Games\Hatred"
if not defined TARGET_DIR (
    echo Please enter the full path to your Hatred game root directory:
    set /p "TARGET_DIR=Game Path: "
)
if not defined TARGET_DIR (
    echo [ERROR] No game path given.
    pause
    exit /b 1
)

:: Drop quotes and a trailing backslash: "C:\Games\Hatred\" would escape the closing quote below.
set "TARGET_DIR=%TARGET_DIR:"=%"
if "%TARGET_DIR:~-1%"=="\" set "TARGET_DIR=%TARGET_DIR:~0,-1%"

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0fix_hatred.ps1" -GameRoot "%TARGET_DIR%"
set "RESULT=%ERRORLEVEL%"

echo.
if "%RESULT%"=="0" (
    echo =========================================================
    echo              All operations completed!
    echo =========================================================
    echo You can now launch Hatred, go to:
    echo User Content -^> Total Conversions
    echo Select your mod and click Apply / Activate.
) else (
    echo [ERROR] The fixer stopped with errors. See the messages above.
)
echo.
pause
exit /b %RESULT%
