<#
.SYNOPSIS
    Hatred Modern Mod Fixer & Patcher.

.DESCRIPTION
    1. Binary-patches the Goldberg steam_api64.dll crash (ISteamUGC007::GetNumSubscribedItems),
       keeping the original as steam_api64.dll.bak.
    2. Creates hardlinks so every Steam Workshop pak (*-WindowsNoEditor.pak) matches the
       name the mod loader expects.
    3. Installs the bundled .hatmod descriptors if they are missing.

    Normally started by fix_hatred.bat. Can also be run directly:
        powershell -ExecutionPolicy Bypass -File fix_hatred.ps1 -GameRoot "C:\Games\Hatred"
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$GameRoot
)

$ErrorActionPreference = 'Stop'

$GameRoot = $GameRoot.Trim().Trim('"').TrimEnd('\', '/')
$exePath = Join-Path $GameRoot 'Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe'
if (-not (Test-Path -LiteralPath $exePath)) {
    Write-Host "[ERROR] Could not find Hatred-Win64-Shipping.exe inside:" -ForegroundColor Red
    Write-Host "        $(Join-Path $GameRoot 'Hatred\Binaries\Win64\')"
    Write-Host "        Please make sure you pointed to the root game directory."
    exit 1
}

Write-Host "[*] Target Game Directory: $GameRoot"
Write-Host ""

# ---------------------------------------------------------------------------
# Step 1: Patch Goldberg steam_api64.dll
# ---------------------------------------------------------------------------
Write-Host "[*] Step 1: Checking and patching steam_api64.dll..."

$dllPaths = @(
    (Join-Path $GameRoot 'Engine\Binaries\ThirdParty\Steamworks\Steamv132\Win64\steam_api64.dll'),
    (Join-Path $GameRoot 'Hatred\Binaries\Win64\steam_api64.dll')
)
$patchOffset = 0x147af0
$expected    = [byte[]](0x48, 0x83, 0xe9, 0x30, 0xe9, 0x87, 0x12, 0xfe, 0xff)
$replacement = [byte[]](0x31, 0xc0, 0xc3, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90)

function Test-BytesAt([byte[]]$Data, [int]$Offset, [byte[]]$Pattern) {
    for ($i = 0; $i -lt $Pattern.Length; $i++) {
        if ($Data[$Offset + $i] -ne $Pattern[$i]) { return $false }
    }
    return $true
}

$foundDll = $false
foreach ($dll in $dllPaths) {
    if (-not (Test-Path -LiteralPath $dll)) { continue }
    $foundDll = $true

    $bytes = [System.IO.File]::ReadAllBytes($dll)
    if ($bytes.Length -lt ($patchOffset + $expected.Length)) {
        Write-Host "[!] File too small, skipped: $dll" -ForegroundColor Yellow
        continue
    }

    if (Test-BytesAt $bytes $patchOffset $expected) {
        # Keep the original so the patch can be undone by restoring the .bak file.
        $backup = "$dll.bak"
        if (-not (Test-Path -LiteralPath $backup)) {
            Copy-Item -LiteralPath $dll -Destination $backup
            Write-Host "[+] Backed up original DLL to: $backup" -ForegroundColor Green
        }
        [Array]::Copy($replacement, 0, $bytes, $patchOffset, $replacement.Length)
        [System.IO.File]::WriteAllBytes($dll, $bytes)
        Write-Host "[+] Patched Goldberg crash bug in: $dll" -ForegroundColor Green
    } elseif (Test-BytesAt $bytes $patchOffset $replacement) {
        Write-Host "[*] Already patched: $dll" -ForegroundColor Cyan
    } else {
        Write-Host "[!] Bytes at the patch location do not match the known Goldberg build, skipped: $dll" -ForegroundColor Yellow
    }
}
if (-not $foundDll) {
    Write-Host "[!] No steam_api64.dll found in the expected locations." -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# Step 2: Create pak hardlinks for the UE4 mod loader
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[*] Step 2: Checking and creating pak hardlinks for the UE4 mod loader..."

$modsDir = Join-Path $GameRoot 'Hatred\Content\Paks\Mods'
if (-not (Test-Path -LiteralPath $modsDir)) {
    New-Item -ItemType Directory -Path $modsDir -Force | Out-Null
    Write-Host "[*] Created Mods directory: $modsDir"
}

# Workshop downloads are named <ModInternalName>-WindowsNoEditor.pak, but the loader
# looks for <ModInternalName>.pak. Handle every such pak, not just the known mods.
$suffix = '-WindowsNoEditor.pak'
$workshopPaks = @(Get-ChildItem -LiteralPath $modsDir -File |
    Where-Object { $_.Name.EndsWith($suffix, [System.StringComparison]::OrdinalIgnoreCase) })

if ($workshopPaks.Count -eq 0) {
    Write-Host "[*] No *$suffix files found in: $modsDir"
}

foreach ($pak in $workshopPaks) {
    $dstName = $pak.Name.Substring(0, $pak.Name.Length - $suffix.Length) + '.pak'
    $link = @{ Src = $pak.Name; Dst = $dstName }
    $srcPath = $pak.FullName
    $dstPath = Join-Path $modsDir $dstName

    if (Test-Path -LiteralPath $dstPath) {
        Write-Host "[*] Expected pak already exists: $($link.Dst)" -ForegroundColor Cyan
        continue
    }

    # mklink is a native command: it reports failure through the exit code, not an exception.
    cmd /c mklink /H "`"$dstPath`"" "`"$srcPath`"" | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] Created hardlink: $($link.Dst) -> $($link.Src)" -ForegroundColor Green
    } else {
        Write-Host "[!] Hardlink failed (different drive or non-NTFS?), copying instead..." -ForegroundColor Yellow
        Copy-Item -LiteralPath $srcPath -Destination $dstPath -Force
        Write-Host "[+] Copied: $($link.Dst)" -ForegroundColor Green
    }
}

# ---------------------------------------------------------------------------
# Step 3: Install bundled .hatmod descriptors if missing
# ---------------------------------------------------------------------------
$descDir = Join-Path $PSScriptRoot 'mod_descriptors'
if (Test-Path -LiteralPath $descDir) {
    Get-ChildItem -LiteralPath $descDir -Filter '*.hatmod' | ForEach-Object {
        $destHatmod = Join-Path $modsDir $_.Name
        if (-not (Test-Path -LiteralPath $destHatmod)) {
            Copy-Item -LiteralPath $_.FullName -Destination $destHatmod -Force
            Write-Host "[+] Installed missing descriptor: $($_.Name)" -ForegroundColor Green
        }
    }
} else {
    Write-Host "[!] mod_descriptors folder not found next to the script; descriptors not installed." -ForegroundColor Yellow
}

exit 0
