# The Complete Guide to Modding Hatred (Total Conversions, FPS / TPS, Hatred 1.666)

A complete, reverse-engineered walkthrough and automated toolkit for downloading, installing, and running modern Steam Workshop Total Conversion mods—including **Hatred 1.666** and **Hatred 1.333 (First-Person / Third-Person / VR)**—from absolute scratch with zero crashes.

---

## Table of Contents
1. [Compatibility: Checking Your Game Version](#1-compatibility-checking-your-game-version)
2. [Downloading the Mods (Steam & Non-Steam)](#2-downloading-the-mods-steam--non-steam)
3. [Installing the Mods: Step-by-Step](#3-installing-the-mods-step-by-step)
4. [Deep Dive: The Reverse-Engineered Technical Fixes](#4-deep-dive-the-reverse-engineered-technical-fixes)
   - [Bug 1: The 'Fatal error!' Memory Overflow Crash (Goldberg Emulator Bug)](#bug-1-the-fatal-error-memory-overflow-crash-goldberg-emulator-bug)
   - [Bug 2: The Empty 'User Content' Menu (PAK Filename Mismatch)](#bug-2-the-empty-user-content-menu-pak-filename-mismatch)
   - [Bug 3: Mod Activation Auto-Restart Behavior](#bug-3-mod-activation-auto-restart-behavior)
5. [Automated 1-Click Setup (`fix_hatred.bat`)](#5-automated-1-click-setup-fix_hatredbat)
6. [Manual Installation & Hex-Patching Guide](#6-manual-installation--hex-patching-guide)
7. [Repository Contents](#7-repository-contents)

---

## 1. Compatibility: Checking Your Game Version

Before attempting to mod Hatred, verify that you are running a supported engine build.

| Game Version | Engine Version | Executable Size | Mod Support |
| :--- | :--- | :--- | :--- |
| **Retail 2015 (v1.0)** | Unreal Engine 4.7 / 4.8 | ~31.8 MB | ❌ **Incompatible** (crashes on boot) |
| **Survival Update (Build 24112025+)** | Unreal Engine 4.10.2 | ~40.7 MB | ✔️ **Fully Supported** (native TC loader) |

### How to verify your build:
1. Navigate to `<GameRoot>\Hatred\Binaries\Win64\`.
2. Right-click `Hatred-Win64-Shipping.exe` -> **Properties** -> **Details**.
3. Product version should read **`4.10.2`** (or file size should be ~40,796,672 bytes).
4. If you have the 2015 v1.0 release, you must update your installation to the Survival Update build. Modern mods use UE4.10 UAsset version `-6` and engine classes (`EMenuTypes::UserContentMenu`, updated `HatredPlayerController` CDO structures) that will crash older engines.

---

## 2. Downloading the Mods (Steam & Non-Steam)

The two major community Total Conversion mods are hosted on Steam Workshop:

* **Hatred 1.666 (Overhaul & Visuals):**
  * Workshop URL: [https://steamcommunity.com/sharedfiles/filedetails/?id=1942241858](https://steamcommunity.com/sharedfiles/filedetails/?id=1942241858)
  * Workshop ID: `1942241858`
* **Hatred 1.333 (First-Person, Third-Person, VR):**
  * Workshop URL: [https://steamcommunity.com/sharedfiles/filedetails/?id=2872983524](https://steamcommunity.com/sharedfiles/filedetails/?id=2872983524)
  * Workshop ID: `2872983524`

### How to download the files:
* **If you own the game on Steam:** Click "Subscribe" on the workshop pages.
* **If you are using a portable / offline copy:**
  * **Option A (SteamCMD):**
    Open command prompt and run:
    ```bash
    steamcmd +login anonymous +workshop_download_item 341940 1942241858 +workshop_download_item 341940 2872983524 +quit
    ```
    The files will be downloaded to `steamapps\workshop\content\341940\<ModID>\`.
  * **Option B (Web Workshop Downloaders):**
    Paste the workshop URLs above into any standard Steam Workshop downloader to fetch the `.zip` or `.rar` archives.

---

## 3. Installing the Mods: Step-by-Step

Anyone can install the mods completely in 4 simple steps:

### Step 1: Place Files in the Mods Folder
Inside your game directory, navigate to:
```text
<GameRoot>\Hatred\Content\Paks\
```
Create a folder named `Mods` if it doesn't already exist:
```text
<GameRoot>\Hatred\Content\Paks\Mods\
```
Copy your downloaded `.pak` files into this `Mods` folder. You can leave the `-WindowsNoEditor.pak` names as they are: the fixer takes care of them.
*(If your downloader did not provide the `.hatmod` descriptor files for the two mods above, don't worry: our tool includes them in `mod_descriptors/`)*.

### Step 2: Run the 1-Click Fixer
1. Copy `fix_hatred.bat`, `fix_hatred.ps1` and the `mod_descriptors` folder into your game root directory (where `Hatred.exe` is located). Keep them together: the `.bat` only launches the `.ps1`.
2. Double-click `fix_hatred.bat`.
3. The tool will automatically:
   * Back up `steam_api64.dll` to `steam_api64.dll.bak`, then hex-patch the Goldberg Steam emulator bug to prevent the fatal error startup crash.
   * Create the correct `.pak` hardlinks for **every** `*-WindowsNoEditor.pak` in the `Mods` folder, so Unreal Engine's mod loader discovers the archives (not just the two mods above).
   * Copy the required `.hatmod` descriptor files if missing.
4. Check that the window ends with **All operations completed!**. If it shows `[ERROR]`, read the message above it (usually a wrong game path).

### Step 3: Launch and Activate In-Game
1. Launch `Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe`.
2. In the main menu, click **User Content**.
3. Click **Total Conversions**.
4. You will see both **Hatred 1.6 - Beta** and **Hatred 1.333** in the list.
5. Select the mod you want and click **Apply / Activate**.
6. The game window will close and automatically relaunch with the mod active!

---

## 4. Deep Dive: The Reverse-Engineered Technical Fixes

### Bug 1: The 'Fatal error!' Memory Overflow Crash (Goldberg Emulator Bug)

#### Symptom:
When launching the game, a background dialog box labeled `Fatal error!` appears. While the main menu loads behind it, clicking "OK" immediately terminates the process.

#### Root Cause:
During startup, Unreal Engine 4 launches a background worker thread executing `FOnlineAsyncTaskRequestEnumerateUGCFiles::Tick` (at offset `+0x18078c0` in `Hatred-Win64-Shipping.exe`):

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
The `ISteamUGC007` vtable entry does not point at the stub directly. It points at a small *adjustor thunk*, which fixes up the `this` pointer for the interface sub-object and then jumps to the stub:
```assembly
0x1801486f0: sub rcx, 0x30          ; file offset 0x147af0
0x1801486f4: jmp 0x180129980        ; -> mov al, 1; ret
```
We patch **the thunk, not the stub**. A tiny `mov al, 1; ret` body is the kind of code the compiler folds and shares between many emulator methods, so overwriting it could change unrelated functions. The thunk belongs to this vtable entry only.

We binary-patch the thunk in `steam_api64.dll` at file offset `0x147af0` to return `0` cleanly:
```text
Original bytes: 48 83 E9 30 E9 87 12 FE FF  (sub rcx, 0x30; jmp 0x180129980)
Patched bytes:  31 C0 C3 90 90 90 90 90 90  (xor eax, eax; ret; nop * 6)
```
When `GetNumSubscribedItems()` returns `0`, the engine jumps directly to cleanup (`0x141807afe`), completely bypassing the crash.

The fixers save the original file as `steam_api64.dll.bak` first. To undo the patch, delete `steam_api64.dll` and rename the `.bak` back.

---

### Bug 2: The Empty 'User Content' Menu (PAK Filename Mismatch)

#### Symptom:
The game starts cleanly, but entering **User Content** -> **Total Conversions** shows an empty list.

#### Root Cause:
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
The same applies to any other Workshop mod: `<ModInternalName>-WindowsNoEditor.pak` needs a `<ModInternalName>.pak` next to it. Both fixers scan the `Mods` folder and do this for every such file, falling back to a copy if a hardlink cannot be created (e.g. on a non-NTFS drive).

---

### Bug 3: Mod Activation Auto-Restart Behavior

#### Behavior:
When selecting a mod in **User Content** -> **Total Conversions** and clicking **Apply**, the game window immediately closes.

#### Explanation:
This is intentional engine behavior. `UHatredUserWidgetModTCBrowser::ActivateSelectedTC` writes the selected mod name to `Hatred\Saved\active_tc` and calls `UHatredGameEngine::RestartGame()`.

Unreal Engine terminates the process and relaunches itself with the `-NoStartupMovie` argument so the Total Conversion pak archive can be mounted during the initial engine boot phase.

---

## 5. Automated 1-Click Setup (`fix_hatred.bat`)

The easiest way to apply all fixes:
1. Download this repo as a ZIP (or clone it).
2. Copy `fix_hatred.bat`, `fix_hatred.ps1` and `mod_descriptors/` into your game root.
3. Run `fix_hatred.bat`.

The fixer is safe to run more than once: already-patched DLLs and existing links are detected and skipped.

You can also pass the game path explicitly, or skip the `.bat`:
```cmd
fix_hatred.bat "C:\Path\To\Hatred"
powershell -ExecutionPolicy Bypass -File fix_hatred.ps1 -GameRoot "C:\Path\To\Hatred"
```

*(If Python is preferred, you can also run `python apply_fixes.py "C:\Path\To\Hatred"`)*.

---

## 6. Manual Installation & Hex-Patching Guide

If you prefer to perform the fixes manually using a hex editor (e.g. HxD):

1. **Patching `steam_api64.dll`:**
   * Open `Engine\Binaries\ThirdParty\Steamworks\Steamv132\Win64\steam_api64.dll` in your hex editor.
   * (Also check `Hatred\Binaries\Win64\steam_api64.dll` if present).
   * Navigate to offset `0x147AF0`.
   * Verify the original bytes: `48 83 E9 30 E9 87 12 FE FF`
   * Replace with: `31 C0 C3 90 90 90 90 90 90`
   * Save the file. *(Make a copy of the original DLL before editing, so you can restore it.)*

2. **Setting up Mod Files:**
   * Place your `.hatmod` descriptor in `Hatred\Content\Paks\Mods\`.
   * Ensure the `.pak` file in that folder is named exactly `<ModInternalName>.pak`, for example:
     * For 1.666: `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak`
     * For 1.333: `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak`

3. **(Optional) Pre-Activating via Config:**
   To launch directly into a mod without opening the menu, create or edit the text file `Hatred\Saved\active_tc` and paste the internal mod ID (e.g., `Hatred16_B892D52F48EC9CF01B4A718BA15B726E`).

---

## 7. Repository Contents

* `README.md`: This comprehensive guide.
* `fix_hatred.bat`: Zero-dependency, 1-click launcher: finds the game folder and runs `fix_hatred.ps1`.
* `fix_hatred.ps1`: The Windows PowerShell fixer (DLL backup + patch, pak hardlinks, descriptors). Uses only the PowerShell built into Windows.
* `apply_fixes.py`: Cross-platform Python patcher and link creator (same fixes).
* `.gitattributes`: Keeps Windows line endings on `.bat` / `.ps1` files in ZIP downloads.
* `LICENSE`: MIT license for the guide and scripts.
* `mod_descriptors/`:
  * `Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.hatmod`
  * `Hatred16_B892D52F48EC9CF01B4A718BA15B726E.hatmod`

---

## License & Disclaimer

### License
The guide text and the scripts in this repository are released under the [MIT License](LICENSE).

The license covers only the original work in this repository. It does **not** cover Hatred, its executables or assets, the Goldberg Steam Emulator, Steamworks, or any Steam Workshop mod (including the metadata in `mod_descriptors/`). Those belong to their respective owners and remain under their own terms.

### Disclaimer
* **Use at your own risk.** This toolkit modifies files in your game installation, including a binary patch to `steam_api64.dll`. It is provided "as is", without warranty of any kind. The authors are not liable for any damage, data loss, crashes, broken installations, account issues or other consequences arising from its use.
* **Back up first.** The fixers keep a copy of the original DLL as `steam_api64.dll.bak`, but you are responsible for backing up your game folder and save files before applying any modification.
* **No game files are distributed.** This repository contains no Hatred executables, assets or mod content: only documentation, analysis notes and scripts that patch files you already have. You need your own legally obtained copy of the game, and you are responsible for complying with its license, the Steam Subscriber Agreement and the laws of your country.
* **Not affiliated.** This is an unofficial community project. It is not affiliated with, endorsed by or supported by Destructive Creations, Valve, the Goldberg Steam Emulator project or the authors of the mods mentioned. Do not contact them for support with this toolkit.
* **Educational and compatibility purposes.** The reverse-engineering notes are published to document the cause of the crashes and to enable user-created modifications on legally acquired installations.
* **Mods belong to their authors.** Hatred 1.666, Hatred 1.333 and any other Workshop mods are the work of their respective creators. Download them from their official Workshop pages.

All trademarks, game names and game assets belong to their respective owners, including Destructive Creations.
