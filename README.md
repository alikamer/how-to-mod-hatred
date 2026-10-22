# How to Mod Hatred (Total Conversions, FPS / TPS, 1.666)

A definitive, reverse-engineered guide to properly installing and running modern Steam Workshop Total Conversion mods (such as **Hatred 1.666** and **Hatred 1.333 FPS / TPS**) on Hatred without crashes or errors.

---

## Table of Contents
1. [Core Requirements](#1-core-requirements)
2. [Mod File Locations & Structure](#2-mod-file-locations--structure)
3. [The Two Critical Issues & Fixes](#3-the-two-critical-issues--fixes)
   - [Fix 1: The 'Fatal error!' Startup Crash (Goldberg Bug)](#fix-1-the-fatal-error-startup-crash-goldberg-bug)
   - [Fix 2: Empty 'User Content' Menu (PAK Naming Bug)](#fix-2-empty-user-content-menu-pak-naming-bug)
4. [Quick Automated Fix Script](#4-quick-automated-fix-script)
5. [In-Game Activation](#5-in-game-activation)

---

## 1. Core Requirements

* **Game Version:** You **MUST** use the updated **Unreal Engine 4.10.2** version (compiled late 2025, Build `24112025` or newer).
  * **Warning:** The original 2015 retail release (v1.0 FitGirl / Skidrow on UE 4.7/4.8) **will not work**. Modern mods use UE4.10 UAsset version `-6` and engine classes (`HatredPlayerController` updates, `EMenuTypes::UserContentMenu`). Injecting them into the 2015 version results in immediate CDO constructor crashes.

---

## 2. Mod File Locations & Structure

Place both the `.hatmod` descriptor and the `.pak` archive inside:
`<GameRoot>\Hatred\Content\Paks\Mods\`

Example for **Hatred 1.333 (FPS/TPS/VR)**:
* `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.hatmod`
* `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak`

Example for **Hatred 1.666**:
* `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.hatmod`
* `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak`

---

## 3. The Two Critical Issues & Fixes

### Fix 1: The 'Fatal error!' Startup Crash (Goldberg Bug)
* **Symptom:** On startup, a "Fatal error!" dialog box pops up in the background. Clicking "OK" immediately kills the game.
* **Root Cause:**
  * When using Goldberg Steam Emulator, `FOnlineAsyncTaskRequestEnumerateUGCFiles::Tick` invokes `SteamUGC()->GetNumSubscribedItems()` on interface `ISteamUGC007`.
  * Goldberg implemented method 27 as a dummy boolean stub (`mov al, 1; ret`). It only writes 1 byte (`AL`), leaving the upper 24 bits of `EAX` filled with residual heap pointer garbage (`0xcecaa6`).
  * The engine reads `r14d = 0xcecaa601` (~3.46 billion items) and calls `TArray::AddZeroed(3.4 billion)`. This causes an out-of-memory access violation (`0xc0000005`) in `VCRUNTIME140.dll!memcpy`.
* **Fix:**
  * Hex-patch `steam_api64.dll` at file offset `0x147af0`:
    * Replace `48 83 e9 30 e9 87 12 fe ff` (`sub rcx, 0x30; jmp ...`)
    * With `31 c0 c3 90 90 90 90 90 90` (`xor eax, eax; ret; nop * 6`).
  * This forces `GetNumSubscribedItems()` to cleanly return `0`, bypassing the invalid allocation.

### Fix 2: Empty 'User Content' Menu (PAK Naming Bug)
* **Symptom:** The game runs, but under **User Content** -> **Total Conversions**, the list is completely empty.
* **Root Cause:**
  * `UHatredGameInstance::EnumerateMods` parses the `.hatmod` file to obtain `ModInternalName` and performs a strict `FileExists()` check for:
    `<ModsDir>/<ModInternalName>.pak`
  * Raw Steam Workshop files are downloaded as `<ModInternalName>-WindowsNoEditor.pak`.
  * Because the file names don't match, the engine ignores the mod and does not add it to the menu.
* **Fix:**
  * Create an NTFS hardlink (or rename/copy) so that the file exists without `-WindowsNoEditor`:
    ```cmd
    mklink /H "Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak" "Hatred16_B892D52F48EC9CF01B4A718BA15B726E-WindowsNoEditor.pak"
    mklink /H "Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak" "Hatred1333_68F76C0A40C80F143A0502A72B62FA7F-WindowsNoEditor.pak"
    ```

---

## 4. Quick Automated Fix Script

Run the included `apply_fixes.py` python script targeting your game installation:

```bash
python apply_fixes.py "C:\Games\Hatred"
```

The script will automatically:
1. Detect and patch `steam_api64.dll` (both under `Engine\Binaries` and `Hatred\Binaries`).
2. Create hardlinks for the `.pak` files in `Hatred\Content\Paks\Mods`.

---

## 5. In-Game Activation

1. Launch the game executable (`Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe`).
2. Navigate to **User Content** -> **Total Conversions**.
3. Select your desired mod (e.g. `Hatred 1.6 - Beta` or `Hatred 1.333`).
4. Click **Apply / Activate**.
5. The game will automatically write the config to `Hatred\Saved\active_tc` and restart itself via `-NoStartupMovie`.
6. Enjoy playing Hatred with FPS/TPS and modernized features!
