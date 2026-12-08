#!/usr/bin/env python3
"""Print the ELF interpreter (PT_INTERP) of a 64-bit little-endian
executable. Used by criterion H7."""
import struct, sys

with open(sys.argv[1], "rb") as f:
    head = f.read(64)
    if head[:6] != b"\x7fELF\x02\x01":
        sys.exit("not a 64-bit little-endian ELF file")
    phoff, = struct.unpack_from("<Q", head, 32)
    phentsize, phnum = struct.unpack_from("<HH", head, 54)
    for i in range(phnum):
        f.seek(phoff + i * phentsize)
        p_type, _, p_offset, _, _, p_filesz = struct.unpack_from("<IIQQQQ", f.read(phentsize))
        if p_type == 3:  # PT_INTERP
            f.seek(p_offset)
            print(f.read(p_filesz).rstrip(b"\0").decode())
            sys.exit(0)
sys.exit("no PT_INTERP")
