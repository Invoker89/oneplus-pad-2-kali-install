#!/usr/bin/env python3
"""Swap the default/Fn key tables in Osilvfe's oneplus_pogo.ko.

Osilvfe's 7.4 driver sends the Smart Keyboard top row as F1-F12 by default and
as brightness/volume/media keys only with Fn/Search. On the Pad 2 the previous
pad2-linux behaviour was the opposite (media keys by default, F-keys with Fn),
and F2 by default triggers Xfce's Rename action on the desktop. This offline
patch swaps keycode/fn_keycode in both static tables of the module binary so
no kernel rebuild is needed. It is idempotent and verifies every table entry.

Usage: patch-pogo-keys.py /path/to/oneplus_pogo.ko
"""
import struct
import sys

MEDIA_USAGES = (0x70, 0x6f, 0xb6, 0xcd, 0xb5, 0xe2, 0xea, 0xe9)
KBD_USAGES = (0x68, 0x6b, 0x6c, 0x46, 0x73, 0x72)


def find_table(data, usages, second_marker):
    """Find a contiguous 6-byte-per-entry table containing usages."""
    for start in range(0, len(data) - 6 * len(usages)):
        entries = []
        ok = True
        for i, usage in enumerate(usages):
            off = start + i * 6
            u, k, f = struct.unpack_from('<HHH', data, off)
            if u != usage:
                ok = False
                break
            entries.append((off, u, k, f))
        if ok:
            return entries
    return None


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    path = sys.argv[1]
    data = bytearray(open(path, 'rb').read())
    changed = 0
    for idx, usages in enumerate((MEDIA_USAGES, KBD_USAGES)):
        entries = find_table(data, usages, 0)
        if entries is None:
            sys.exit(f'patch-pogo-keys: table not found in {path}')
        # Already patched: media table starts with brightness keycode (224),
        # keyboard table starts with MICMUTE (248).
        first_k = entries[0][2]
        if (idx == 0 and first_k >= 224) or (idx == 1 and first_k == 248):
            continue
        for off, u, k, f in entries:
            if f:
                struct.pack_into('<HHH', data, off, u, f, k)
                changed += 1
    if not changed:
        print('patch-pogo-keys: already patched, nothing to do')
        return
    with open(path, 'wb') as out:
        out.write(data)
    print(f'patch-pogo-keys: swapped {changed} key table entries in {path}')


if __name__ == '__main__':
    main()
