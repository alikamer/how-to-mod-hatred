#!/usr/bin/env python3
"""
Hatred Modern Mod Fixer & Patch Script
======================================
1. Patches Goldberg steam_api64.dll to prevent the 3.4 billion item allocation crash (Fatal error).
2. Fixes pak file names in Hatred/Content/Paks/Mods/ so UE4 EnumerateMods recognizes them.
"""

import os
import sys

def patch_steam_api_dll(dll_path):
    if not os.path.exists(dll_path):
        print(f"[-] Not found: {dll_path}")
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
        print(f"[-] Mods directory not found: {mods_dir}")
        return

    links = [
        ('Hatred1333_68F76C0A40C80F143A0502A72B62FA7F-WindowsNoEditor.pak', 'Hatred1333_68F76C0A40C80F143A0502A72B62FA7F.pak'),
        ('Hatred16_B892D52F48EC9CF01B4A718BA15B726E-WindowsNoEditor.pak', 'Hatred16_B892D52F48EC9CF01B4A718BA15B726E.pak')
    ]

    for src_name, dst_name in links:
        src = os.path.join(mods_dir, src_name)
        dst = os.path.join(mods_dir, dst_name)
        if os.path.exists(src):
            if not os.path.exists(dst):
                try:
                    os.link(src, dst)
                    print(f"[+] Created hardlink: {dst_name} -> {src_name}")
                except Exception as e:
                    print(f"[!] Failed to create hardlink: {e}")
            else:
                print(f"[*] Expected pak already exists: {dst_name}")

def main():
    game_root = sys.argv[1] if len(sys.argv) > 1 else r"C:\Games\Hatred"
    if not os.path.isdir(game_root):
        print(f"[!] Game directory does not exist: {game_root}")
        print("Usage: python apply_fixes.py [PATH_TO_HATRED_ROOT]")
        sys.exit(1)

    print(f"--- Applying Hatred Mod Fixes to: {game_root} ---")
    dll_candidates = [
        os.path.join(game_root, "Engine", "Binaries", "ThirdParty", "Steamworks", "Steamv132", "Win64", "steam_api64.dll"),
        os.path.join(game_root, "Hatred", "Binaries", "Win64", "steam_api64.dll")
    ]
    for dll in dll_candidates:
        patch_steam_api_dll(dll)

    fix_pak_hardlinks(game_root)
    print("--- Done! ---")

if __name__ == "__main__":
    main()
