#!/usr/bin/env python3
"""Ad-hoc signature for a thin armv7 Mach-O that iOS 5 accepts.

codesign refuses to produce SHA-1 signatures now, and iOS 5 knows nothing else.
usage: sign.py binary bundle-id entitlements.plist Info.plist [CodeResources]
"""
import hashlib, struct, sys

path, ident, ent, info = sys.argv[1:5]
res = sys.argv[5] if len(sys.argv) > 5 else None
d = bytearray(open(path, 'rb').read())
magic, _, _, _, ncmds, size, _ = struct.unpack_from('<7I', d, 0)
assert magic == 0xFEEDFACE, 'expected a thin 32-bit Mach-O'
sha = lambda b: hashlib.sha1(b).digest()

off, linkedit, first, old = 28, None, len(d), None
for _ in range(ncmds):
    cmd, n = struct.unpack_from('<2I', d, off)
    if cmd == 1:
        if d[off + 8:off + 24].rstrip(b'\0') == b'__LINKEDIT':
            linkedit = off
        for s in range(struct.unpack_from('<I', d, off + 48)[0]):
            o = struct.unpack_from('<I', d, off + 56 + s * 68 + 40)[0]
            if o:
                first = min(first, o)
    if cmd == 0x1D:
        old = off
    off += n
if old is not None:
    start = struct.unpack_from('<I', d, old + 8)[0]
    del d[start:]
else:
    assert off + 16 <= first, 'no room for LC_CODE_SIGNATURE'
    old = off
    struct.pack_into('<2I', d, 16, ncmds + 1, size + 16)
while len(d) % 16:
    d.append(0)
limit = len(d)

blob = lambda m, b: struct.pack('>2I', m, len(b) + 8) + b
ents = blob(0xFADE7171, open(ent, 'rb').read())
reqs = blob(0xFADE0C01, struct.pack('>I', 0))
special = [sha(ents), b'\0' * 20, sha(open(res, 'rb').read()) if res else b'\0' * 20, sha(reqs), sha(open(info, 'rb').read())]
pages = (limit + 4095) // 4096
name = ident.encode() + b'\0'
hashes = 44 + len(name) + 20 * len(special)
cdlen = hashes + 20 * pages
total = 12 + 8 * 3 + cdlen + len(reqs) + len(ents)
total = (total + 15) & ~15

struct.pack_into('<4I', d, old, 0x1D, 16, limit, total)
fileoff = struct.unpack_from('<I', d, linkedit + 32)[0]
filesize = limit + total - fileoff
struct.pack_into('<I', d, linkedit + 36, filesize)
struct.pack_into('<I', d, linkedit + 28, (filesize + 0x3FFF) & ~0x3FFF)

cd = struct.pack('>9I4BI', 0xFADE0C02, cdlen, 0x20001, 2, hashes, 44, len(special), pages, limit, 20, 1, 0, 12, 0)
cd += name + b''.join(special) + b''.join(sha(bytes(d[i:min(i + 4096, limit)])) for i in range(0, limit, 4096))
assert len(cd) == cdlen
at = 12 + 24
index = struct.pack('>6I', 0, at, 2, at + cdlen, 5, at + cdlen + len(reqs))
sb = struct.pack('>3I', 0xFADE0CC0, at + cdlen + len(reqs) + len(ents), 3) + index + cd + reqs + ents
d += sb.ljust(total, b'\0')
open(path, 'wb').write(d)
print('signed %s: %d pages' % (ident, pages))
