# The Complete Guide to Modding Hatred (Total Conversions, FPS / TPS, Hatred 1.666)

A reverse-engineered, technical guide and automated toolkit for installing and running modern Steam Workshop Total Conversion mods—including **Hatred 1.666** and **Hatred 1.333 (First-Person / Third-Person / VR)**—without crashes, memory overflows, or missing menu entries.

---

## Table of Contents
1. [Overview & Mod Compatibility](#1-overview--mod-compatibility)
2. [Prerequisites: Engine Version Requirement](#2-prerequisites-engine-version-requirement)
3. [Mod Structure & Steam Workshop IDs](#3-mod-structure--steam-workshop-ids)
4. [Deep Dive: The Technical Roadblocks & Reverse-Engineered Solutions](#4-deep-dive-the-technical-roadblocks--reverse-engineered-solutions)
   - [Bug 1: The 'Fatal error!' Memory Overflow Crash (Goldberg Emulator Bug)](#bug-1-the-fatal-error-memory-overflow-crash-goldberg-emulator-bug)
   - [Bug 2: The Empty 'User Content' Menu (PAK Filename Mismatch)](#bug-2-the-empty-user-content-menu-pak-filename-mismatch)
   - [Bug 3: Mod Activation Auto-Restart Behavior](#bug-3-mod-activation-auto-restart-behavior)
5. [Quick Start (Automated 1-Click Setup)](#5-quick-start-automated-1-click-setup)
6. [Manual Installation & Hex-Patching Guide](#6-manual-installation--hex-patching-guide)
7. [Repository Contents](#7-repository-contents)

---

## 1. Overview & Mod Compatibility

Hatred supports in-game Total Conversion (TC) mods through an integrated menu (`User Content` -> `Total Conversions`). Two of the most significant mods created by the community are:

* **Hatred 1.666 (Steam Workshop ID `1942241858`):** Complete gameplay and audiovisual overhaul, revamping weapon ballistics, destruction physics, audio effects, execution mechanics, and mission difficulty.
* **Hatred 1.333 (Steam Workshop ID `2872983524`):** Total perspective overhaul featuring true First-Person (FPS), over-the-shoulder Third-Person (TPS), and VR headset camera support.

However, running these mods on modern installations—especially portable or emulated copies—triggers severe engine crashes and discovery issues. This repository explains why those issues occur and provides fixes for them.

---

## 2. Prerequisites: Engine Version Requirement

> [!IMPORTANT]
> The original retail 2015 v1.0 release (Unreal Engine 4.7 / 4.8) **cannot run modern mods**.

* **Why?** Modern Steam Workshop Total Conversions are compiled targeting **Unreal Engine 4.10.2** (UAsset summary package version `-6`). The 2015 release (UAsset summary version `-5`) lacks the necessary engine classes (`EMenuTypes::UserContentMenu`, updated `HatredPlayerController` CDO structures).
* **Requirement:** Ensure you are running Hatred Build `24112025` (Survival Update) or newer, running Unreal Engine 4.10.2.

---

## 3. Mod Structure & Steam Workshop IDs

A valid Hatred Total Conversion mod consists of two files:
1. **`.hatmod` file:** A serialized binary descriptor (`FDCPerModSettingsData`) containing the mod's internal GUID, version, title, and total conversion flags.
2. **`.pak` file:** The Unreal Engine pak archive containing the cooked game assets and blueprints.

Both files must reside inside:
```text
<GameRoot>\Hatred\Content\Paks\Mods\
```

| Mod Name | Workshop ID | Descriptor File | PAK Archive |
| :--- | :--- | :--- | :--- |
| **Hatred 1.333 (FPS/TPS/VR)** | `2872983524` | `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.hatmod` | `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak` |
| **Hatred 1.666** | `1942241858` | `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.hatmod` | `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak` |

*(Note: Pre-extracted `.hatmod` descriptor templates are included in the `mod_descriptors/` folder of this repository in case your downloader only fetched the `.pak` file.)*

---

## 4. Deep Dive: The Technical Roadblocks & Reverse-Engineered Solutions

### Bug 1: The 'Fatal error!' Memory Overflow Crash (Goldberg Emulator Bug)

#### Symptom:
When launching the game, a background dialog box labeled `Fatal error!` appears. While the main menu loads behind it, clicking "OK" immediately terminates the process.

#### Root Cause Analysis:
During startup, Unreal Engine 4 launches a background worker thread executing `FOnlineAsyncTaskRequestEnumerateUGCFiles::Tick` (at offset `+0x18078c0` in `Hatred-Win64-Shipping.exe`).

```assembly
0x1418079b9: call qword ptr [rip + 0xcdcf79] ; Calls SteamUGC()
0x1418079bf: mov rcx, rax                    ; rcx = ISteamUGC*
0x1418079c2: mov rdx, qword ptr [rax]        ; rdx = vtable
0x1418079c5: call qword ptr [rdx + 0xd8]     ; Calls vtable[27]: GetNumSubscribedItems()
0x1418079cb: mov r14d, eax                   ; r14d = returned item count
...
0x141807a19: mov edx, r14d                   ; edx = count
0x141807a23: call TArray::AddZeroed          ; TArray::AddZeroed(count)
```

1. The game calls `SteamUGC()->GetNumSubscribedItems()` on interface `ISteamUGC007` (vtable index 27, offset `0xd8`).
2. In the Goldberg Steam Emulator (`steam_api64.dll`), this method was stubbed out as returning a `bool`:
   ```assembly
   0x180129980: mov al, 1
   0x180129982: ret
   ```
3. Because the function only wrote to `AL` (8-bit) and did not zero out the full 32-bit register (`EAX`), the upper 24 bits of `EAX` retained residual heap pointer data (e.g. `0xcecaa6`).
4. As a result, `EAX` returned `0xcecaa601` (**~3.46 billion items**).
5. `TArray::AddZeroed` attempted to allocate memory for 3.4 billion items, causing an access violation (`0xc0000005`) in `VCRUNTIME140.dll!memcpy`.

#### The Fix:
We binary-patch the thunk in `steam_api64.dll` at file offset `0x147af0` to return `0` cleanly:
```text
Original bytes: 48 83 E9 30 E9 87 12 FE FF  (sub rcx, 0x30; jmp ...)
Patched bytes:  31 C0 C3 90 90 90 90 90 90  (xor eax, eax; ret; nop * 6)
```
When `GetNumSubscribedItems()` returns `0`, the engine jumps directly to cleanup (`0x141807afe`), completely bypassing the crash.

---

### Bug 2: The Empty 'User Content' Menu (PAK Filename Mismatch)

#### Symptom:
The game starts cleanly, but entering **User Content** -> **Total Conversions** shows an empty list.

#### Root Cause Analysis:
In `Hatred-Win64-Shipping.exe`, `UHatredGameInstance::EnumerateMods` (offset `+0x171e00`) scans `Hatred/Content/Paks/Mods/` for `*.hatmod` files. For each file, it deserializes the internal name (`ModInternalName`) and constructs:
```text
PakPath = GetPath(hatmod) + "/" + ModInternalName + ".pak"
```
It then calls `IFileManager::FileExists(PakPath)`. If the file does not exist, it branches to skip the mod (`je 0x140172611`).

Steam Workshop downloaders save pak files with the suffix `-WindowsNoEditor.pak` (e.g., `Hatred16_...-WindowsNoEditor.pak`). Because the engine checks for `Hatred16_....pak` (without `-WindowsNoEditor`), `FileExists()` returns false and silently skips discovery.

#### The Fix:
Create an NTFS hardlink (or duplicate/rename) so that the expected `.pak` filename exists alongside the `-WindowsNoEditor.pak` file:
```cmd
mklink /H "Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak" "Hatred16_B892D52F48EC9CF01B4A718BA15B726E-WindowsNoEditor.pak"
mklink /H "Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak" "Hatred1333_68F76C0A40C80F143A0502A72B62FA7F-WindowsNoEditor.pak"
```

---

### Bug 3: Mod Activation Auto-Restart Behavior

#### Behavior:
When selecting a mod in **User Content** -> **Total Conversions** and clicking **Apply**, the game window immediately closes.

#### Explanation:
This is intentional engine behavior. `UHatredUserWidgetModTCBrowser::ActivateSelectedTC` writes the selected mod name to `Hatred\Saved\active_tc` and calls `UHatredGameEngine::RestartGame()`.

Unreal Engine terminates the process and relaunches itself with the `-NoStartupMovie` argument so the Total Conversion pak archive can be mounted during the initial engine boot phase.

---

## 5. Quick Start (Automated 1-Click Setup)

### Option A: Standalone Batch File (No Python Required)
1. Download or clone this repository.
2. Copy `fix_hatred.bat` and the `mod_descriptors/` folder into your Hatred game root directory (or run `fix_hatred.bat` and specify your game path when prompted).
3. The script will automatically:
   * Binary-patch both instances of `steam_api64.dll` (`Engine\Binaries` and `Hatred\Binaries`).
   * Create the required NTFS hardlinks for both Hatred 1.333 and Hatred 1.666 pak archives.
   * Deploy any missing `.hatmod` descriptor files.
4. Launch Hatred and open **User Content** -> **Total Conversions**.

### Option B: Python Utility
Run the cross-platform Python fixer:
```bash
python apply_fixes.py "C:\Path\To\Hatred"
```

---

## 6. Manual Installation & Hex-Patching Guide

If you prefer to perform the fixes manually using a hex editor (e.g. HxD):

1. **Patching `steam_api64.dll`:**
   * Open `Engine\Binaries\ThirdParty\Steamworks\Steamv132\Win64\steam_api64.dll` in your hex editor.
   * (Also check `Hatred\Binaries\Win64\steam_api64.dll` if present).
   * Navigate to offset `0x147AF0`.
   * Verify the original bytes: `48 83 E9 30 E9 87 12 FE FF`
   * Replace with: `31 C0 C3 90 90 90 90 90 90`
   * Save the file.

2. **Setting up Mod Files:**
   * Place your `.hatmod` descriptor in `Hatred\Content\Paks\Mods\`.
   * Ensure the `.pak` file in that folder is named exactly:
     * For 1.666: `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak`
     * For 1.333: `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak`

3. **(Optional) Pre-Activating via Config:**
   To launch directly into a mod without opening the menu, create or edit the text file `Hatred\Saved\active_tc` and paste the internal mod ID (e.g., `Hatred16_B892D52F48EC9CF01B4A718BA15B726E`).

---

## 7. Repository Contents

* `README.md`: This comprehensive guide.
* `fix_hatred.bat`: Zero-dependency, 1-click Windows batch & PowerShell automation script.
* `apply_fixes.py`: Cross-platform Python patcher and link creator.
* `mod_descriptors/`:
  * `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.hatmod`
  * `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.hatmod`

---

## License & Disclaimer
This guide and toolkit are intended solely for educational, reverse-engineering, and compatibility purposes to enable user-created modifications on legally acquired game installations. All trademarks and game assets belong to Destructive Creations.
