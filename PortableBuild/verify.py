"""Check the SHA-256 integrity seal produced by an ad hoc build. No identity or trust checks."""
from hashlib import sha256
from pathlib import Path
import os
import plistlib
import struct
import sys

def check(ok, reason):
    if not ok:
        raise SystemExit('Validation failed for ' + reason)

contents = Path(sys.argv[1]) / 'Contents'
info = (contents / 'Info.plist').read_bytes()
config = plistlib.loads(info)
exe = contents / 'MacOS' / config['CFBundleExecutable']
check(os.access(exe, os.X_OK), 'executable permissions')
binary = exe.read_bytes()
magic, cpu, _, kind, ncmds = struct.unpack_from('<IIIII', binary)
check((magic, cpu, kind) == (0xfeedfacf, 0x0100000c, 2), 'ARM64 Mach-O executable')
offset = 32
commands = {}
for _ in range(ncmds):
    cmd, length = struct.unpack_from('<II', binary, offset)
    commands[cmd] = binary[offset + 8:offset + length]
    offset += length
check(0x80000028 in commands, 'LC_MAIN')
check(struct.unpack_from('<II', commands[0x32]) == (1, 0x0f0703), 'macOS deployment target')
start, size = struct.unpack('<II', commands[0x1d])
check(start + size == len(binary), 'code signature range')
sig = binary[start:]
magic, length, count = struct.unpack_from('>III', sig)
check(magic == 0xfade0cc0 and length <= size, 'embedded signature')
blobs = {}
for i in range(count):
    slot, pos = struct.unpack_from('>II', sig, 12 + i*8)
    blob_size = struct.unpack_from('>I', sig, pos+4)[0]
    blobs[slot] = sig[pos:pos + blob_size]

cd = blobs[0]
magic, _, _, flags, hashes, ident, special, pages, limit, width, algo, _, log_page = struct.unpack_from('>9I4B', cd)
check(magic == 0xfade0c02 and flags & 2 and width == 32 and algo == 2, 'ad hoc SHA-256 code directory')
check(cd[ident:].split(b'\0')[0].decode() == config['CFBundleIdentifier'], 'bundle ID')
step = 1 << log_page
check(limit == start and pages == (limit + step - 1) // step, 'complete page coverage')
for i in range(pages):
    page = binary[i*step:min((i+1)*step, limit)]
    check(sha256(page).digest() == cd[hashes+i*width:hashes+(i+1)*width], f'page {i}')

resources = (contents / '_CodeSignature/CodeResources').read_bytes()
check(special == 3, 'three special slots')
for i, obj in enumerate((info, blobs[2], resources), 1):
    check(sha256(obj).digest() == cd[hashes-i*width:hashes-(i-1)*width], f'special slot {i}')
files = plistlib.loads(resources)['files2']
check(set(files) == {str(p.relative_to(contents)) for p in (contents/'Resources').rglob('*') if p.is_file()}, 'resource inventory')
for name, data in files.items():
    check(sha256((contents/name).read_bytes()).digest() == data['hash2'], name)
print(f'ARM64 macOS 15.7.3+ • verified {pages} executable pages, {special} special slots, {len(files)} resources (ad hoc)')
