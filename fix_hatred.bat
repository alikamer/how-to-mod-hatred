@echo off
setlocal enabledelayedexpansion
title Hatred Mod Fixer

echo =========================================================
echo             Hatred Modern Mod Fixer ^& Patcher
echo =========================================================
echo.

set "TARGET_DIR=%~1"

if "%TARGET_DIR%"=="" (
    if exist "Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" (
        set "TARGET_DIR=%CD%"
    ) else if exist "C:\Games\Hatred\Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" (
        set "TARGET_DIR=C:\Games\Hatred"
    ) else (
        echo Please enter the full path to your Hatred game root directory:
        set /p TARGET_DIR="Game Path: "
    )
)

if not exist "%TARGET_DIR%\Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe" (
    echo [ERROR] Could not find Hatred-Win64-Shipping.exe inside:
    echo %TARGET_DIR%\Hatred\Binaries\Win64\
    echo Please make sure you pointed to the root game directory.
    pause
    exit /b 1
)

echo [*] Target Game Directory: %TARGET_DIR%
echo.

:: 1. Patch Goldberg steam_api64.dll
echo [*] Step 1: Checking and patching steam_api64.dll...
powershell -NoProfile -ExecutionPolicy Bypass -Command "& {
    $dllPaths = @(
        Join-Path '%TARGET_DIR%' 'Engine\Binaries\ThirdParty\Steamworks\Steamv132\Win64\steam_api64.dll',
        Join-Path '%TARGET_DIR%' 'Hatred\Binaries\Win64\steam_api64.dll'
    )
    $patchOffset = 0x147af0
    $expected = [byte[]](0x48, 0x83, 0xe9, 0x30, 0xe9, 0x87, 0x12, 0xfe, 0xff)
    $replacement = [byte[]](0x31, 0xc0, 0xc3, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90)

    foreach ($dll in $dllPaths) {
        if (Test-Path $dll) {
            $bytes = [System.IO.File]::ReadAllBytes($dll)
            if ($bytes.Length -gt ($patchOffset + $expected.Length)) {
                $matchesExpected = $true
                for ($i = 0; $i -lt $expected.Length; $i++) {
                    if ($bytes[$patchOffset + $i] -ne $expected[$i]) {
                        $matchesExpected = $false
                        break
                    }
                }

                $isAlreadyPatched = $true
                for ($i = 0; $i -lt $replacement.Length; $i++) {
                    if ($bytes[$patchOffset + $i] -ne $replacement[$i]) {
                        $isAlreadyPatched = $false
                        break
                    }
                }

                if ($matchesExpected) {
                    for ($i = 0; $i -lt $replacement.Length; $i++) {
                        $bytes[$patchOffset + $i] = $replacement[$i]
                    }
                    [System.IO.File]::WriteAllBytes($dll, $bytes)
                    Write-Host \"[+] Successfully patched Goldberg crash bug in: $dll\" -ForegroundColor Green
                } elseif ($isAlreadyPatched) {
                    Write-Host \"[*] Already patched: $dll\" -ForegroundColor Cyan
                } else {
                    Write-Host \"[!] Warning: File bytes at patch location do not match standard Goldberg signature: $dll\" -ForegroundColor Yellow
                }
            }
        }
    }
}"

:: 2. Fix pak hardlinks in Mods directory
echo.
echo [*] Step 2: Checking and creating pak hardlinks for UE4 mod loader...
powershell -NoProfile -ExecutionPolicy Bypass -Command "& {
    $modsDir = Join-Path '%TARGET_DIR%' 'Hatred\Content\Paks\Mods'
    if (-not (Test-Path $modsDir)) {
        New-Item -ItemType Directory -Path $modsDir -Force | Out-Null
    }

    $links = @(
        @{ Src = 'Hatred1333_68F76C0A40C80F143A0502A72B62FA7F-WindowsNoEditor.pak'; Dst = 'Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak' },
        @{ Src = 'Hatred16_B892D52F48EC9CF01B4A718BA15B726E-WindowsNoEditor.pak'; Dst = 'Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak' }
    )

    foreach ($link in $links) {
        $srcPath = Join-Path $modsDir $link.Src
        $dstPath = Join-Path $modsDir $link.Dst

        if (Test-Path $srcPath) {
            if (-not (Test-Path $dstPath)) {
                try {
                    $null = cmd /c mklink /H \"$dstPath\" \"$srcPath\"
                    Write-Host \"[+] Created hardlink: $($link.Dst) -> $($link.Src)\" -ForegroundColor Green
                } catch {
                    Copy-Item $srcPath $dstPath -Force
                    Write-Host \"[+] Copied: $($link.Dst)\" -ForegroundColor Green
                }
            } else {
                Write-Host \"[*] Destination pak already exists: $($link.Dst)\" -ForegroundColor Cyan
            }
        }
    }

    # Copy descriptor templates if missing
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
    if (-not $scriptDir) { $scriptDir = $PSScriptRoot }
    $descDir = Join-Path $scriptDir 'mod_descriptors'
    if (Test-Path $descDir) {
        Get-ChildItem -Path $descDir -Filter '*.hatmod' | ForEach-Object {
            $destHatmod = Join-Path $modsDir $_.Name
            if (-not (Test-Path $destHatmod)) {
                Copy-Item $_.FullName $destHatmod -Force
                Write-Host \"[+] Installed missing descriptor: $($_.Name)\" -ForegroundColor Green
            }
        }
    }
}"

echo.
echo =========================================================
echo              All operations completed!
echo =========================================================
echo You can now launch Hatred, go to:
echo User Content -^> Total Conversions
echo Select your mod and click Apply / Activate.
echo.
pause
