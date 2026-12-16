#!/usr/bin/env python3
"""
Hatred Modern Mod Fixer & Patcher
=================================
Automated utility to:
1. Binary-patch the Goldberg steam_api64.dll memory overflow bug (ISteamUGC007::GetNumSubscribedItems),
   keeping the original as steam_api64.dll.bak.
2. Create hardlinks for every Steam Workshop pak (*-WindowsNoEditor.pak) matching the internal UE4 naming format.
3. Deploy .hatmod descriptor files if missing from the mod_descriptors folder.
"""

import os
import sys
import shutil

def patch_steam_api_dll(dll_path):
    if not os.path.exists(dll_path):
        print(f"[-] DLL not found: {dll_path}")
        return False

    patch_offset = 0x147af0
    expected_bytes = bytes.fromhex('4883e930e98712feff')
    replacement_bytes = bytes.fromhex('31c0c3909090909090')

    with open(dll_path, 'rb') as f:
        data = bytearray(f.read())

    if len(data) < patch_offset + len(expected_bytes):
        print(f"[-] File too small: {dll_path}")
        return False

    current_bytes = data[patch_offset:patch_offset+len(expected_bytes)]
    if current_bytes == expected_bytes:
        # Keep the original so the patch can be undone by restoring the .bak file.
        backup_path = dll_path + ".bak"
        if not os.path.exists(backup_path):
            shutil.copy2(dll_path, backup_path)
            print(f"[+] Backed up original DLL to: {backup_path}")
        data[patch_offset:patch_offset+len(replacement_bytes)] = replacement_bytes
        with open(dll_path, 'wb') as f:
            f.write(data)
        print(f"[+] Successfully patched Goldberg crash bug in: {dll_path}")
        return True
    elif current_bytes == replacement_bytes:
        print(f"[*] Already patched: {dll_path}")
        return True
    else:
        print(f"[!] Warning: Unexpected bytes at {hex(patch_offset)} in {dll_path}: {current_bytes.hex()}")
        return False

def fix_pak_hardlinks(game_root):
    mods_dir = os.path.join(game_root, "Hatred", "Content", "Paks", "Mods")
    if not os.path.exists(mods_dir):
        os.makedirs(mods_dir, exist_ok=True)
        print(f"[*] Created Mods directory: {mods_dir}")

    # Workshop downloads are named <ModInternalName>-WindowsNoEditor.pak, but the loader
    # looks for <ModInternalName>.pak. Handle every such pak, not just the known mods.
    suffix = "-WindowsNoEditor.pak"
    links = [
        (name, name[:-len(suffix)] + ".pak")
        for name in sorted(os.listdir(mods_dir))
        if name.lower().endswith(suffix.lower()) and os.path.isfile(os.path.join(mods_dir, name))
    ]
    if not links:
        print(f"[*] No *{suffix} files found in: {mods_dir}")

    for src_name, dst_name in links:
        src = os.path.join(mods_dir, src_name)
        dst = os.path.join(mods_dir, dst_name)
        if os.path.exists(src):
            if not os.path.exists(dst):
                try:
                    os.link(src, dst)
                    print(f"[+] Created hardlink: {dst_name} -> {src_name}")
                except Exception as e:
                    print(f"[!] Failed to create hardlink ({e}), copying instead...")
                    shutil.copyfile(src, dst)
                    print(f"[+] Copied: {dst_name}")
            else:
                print(f"[*] Expected pak already exists: {dst_name}")

    # Copy .hatmod templates if missing
    script_dir = os.path.dirname(os.path.abspath(__file__))
    desc_dir = os.path.join(script_dir, "mod_descriptors")
    if os.path.exists(desc_dir):
        for fname in os.listdir(desc_dir):
            if fname.endswith(".hatmod"):
                src_desc = os.path.join(desc_dir, fname)
                dst_desc = os.path.join(mods_dir, fname)
                if not os.path.exists(dst_desc):
                    shutil.copyfile(src_desc, dst_desc)
                    print(f"[+] Deployed missing descriptor: {fname}")

def main():
    if len(sys.argv) > 1:
        game_root = sys.argv[1]
    else:
        # Check current working directory or standard default locations
        if os.path.exists(os.path.join(".", "Hatred", "Binaries", "Win64", "Hatred-Win64-Shipping.exe")):
            game_root = os.path.abspath(".")
        elif os.path.exists(r"C:\Games\Hatred\Hatred\Binaries\Win64\Hatred-Win64-Shipping.exe"):
            game_root = r"C:\Games\Hatred"
        else:
            print("Usage: python apply_fixes.py <PATH_TO_HATRED_ROOT>")
            sys.exit(1)

    print(f"=== Hatred Modern Mod Fixer ===")
    print(f"Target: {game_root}")
    dll_candidates = [
        os.path.join(game_root, "Engine", "Binaries", "ThirdParty", "Steamworks", "Steamv132", "Win64", "steam_api64.dll"),
        os.path.join(game_root, "Hatred", "Binaries", "Win64", "steam_api64.dll")
    ]
    for dll in dll_candidates:
        patch_steam_api_dll(dll)

    fix_pak_hardlinks(game_root)
    print("=== Complete! You can now launch Hatred and select mods in User Content ===")

if __name__ == "__main__":
    main()
