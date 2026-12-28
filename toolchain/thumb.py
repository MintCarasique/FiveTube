#!/usr/bin/env python3
"""Restores the Thumb bit in function pointers stored in data (method lists, global blocks).

The linker of current Xcode versions drops it for armv7: the device then runs Thumb code in ARM mode
and crashes in the first method it calls. Run before strip, which removes the symbols used here.
usage: thumb.py binary
"""
import struct, sys

path = sys.argv[1]
d = bytearray(open(path, 'rb').read())
u32 = lambda o: struct.unpack_from('<I', d, o)[0]
assert u32(0) == 0xFEEDFACE, 'expected a thin 32-bit Mach-O'

segments, text, off = [], None, 28
for _ in range(u32(16)):
    cmd, size = u32(off), u32(off + 4)
    if cmd == 1:                                    # LC_SEGMENT
        segments.append((u32(off + 24), u32(off + 32)))     # address, file offset
        for s in range(u32(off + 48)):
            o = off + 56 + s * 68
            if d[o:o + 16].rstrip(b'\0') == b'__text':
                text = range(u32(o + 32), u32(o + 32) + u32(o + 36))
    elif cmd == 2:                                  # LC_SYMTAB
        symoff, nsyms = u32(off + 8), u32(off + 12)
    elif cmd & 0x7FFFFFFF == 0x22:                  # LC_DYLD_INFO
        rebase, rebase_end = u32(off + 8), u32(off + 8) + u32(off + 12)
    off += size

thumb = set()
for i in range(nsyms):
    _, kind, _, desc, value = struct.unpack_from('<IBBHI', d, symoff + i * 12)
    if kind & 0xE0 == 0 and kind & 0x0E == 0x0E and desc & 8:       # N_SECT, N_ARM_THUMB_DEF
        thumb.add(value & ~1)


def pointers():
    """File offsets of all pointers dyld slides."""
    p = rebase

    def uleb():
        nonlocal p
        v = shift = 0
        while True:
            b = d[p]; p += 1
            v |= (b & 0x7F) << shift; shift += 7
            if b < 0x80:
                return v
    at = 0
    while p < rebase_end:
        op, imm = d[p] & 0xF0, d[p] & 0x0F
        p += 1
        count, skip = 0, 0
        if op == 0x00: return
        elif op == 0x10: assert imm == 1, 'unexpected rebase type'
        elif op == 0x20: at = segments[imm][1] + uleb()
        elif op == 0x30: at += uleb()
        elif op == 0x40: at += imm * 4
        elif op == 0x50: count = imm
        elif op == 0x60: count = uleb()
        elif op == 0x70: count, skip = 1, uleb()
        elif op == 0x80: count = uleb(); skip = uleb()
        else: sys.exit('unknown rebase opcode %#x' % op)
        for _ in range(count):
            yield at
            at = (at + 4 + skip) & 0xFFFFFFFF


fixed = 0
for o in pointers():
    v = u32(o)
    if v in text and not v & 1:
        if v not in thumb:
            sys.exit('data at %#x points into code at %#x, which is not a known Thumb function' % (o, v))
        struct.pack_into('<I', d, o, v | 1)
        fixed += 1
open(path, 'wb').write(d)
print('thumb pointers restored:', fixed)
