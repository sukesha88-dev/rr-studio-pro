#!/usr/bin/env python3
"""Write Windows resource objects (.syso) for the Go linker: app icon + version information.
Usage: mkrsrc.py icon.ico version [out-dir]   ->  rsrc_windows_amd64.syso, rsrc_windows_386.syso"""
import struct, sys

ico_path, version = sys.argv[1], sys.argv[2]
ico = open(ico_path, 'rb').read()
_, typ, count = struct.unpack_from('<HHH', ico, 0)
assert typ == 1 and count > 0, 'not an .ico file'
images, group = [], b''
for i in range(count):
    w, h, cc, _, planes, bpp, size, off = struct.unpack_from('<BBBBHHII', ico, 6 + 16 * i)
    images.append(ico[off:off + size])
    group += struct.pack('<BBBBHHIH', w, h, cc, 0, planes, bpp, size, i + 1)
group = struct.pack('<HHH', 0, 1, count) + group


def u16(s):
    return s.encode('utf-16-le') + b'\0\0'


def pad4(b):
    return b + b'\0' * (-len(b) % 4)


def block(key, value=b'', vtype=1, children=b'', vlen=None):
    """VS_VERSIONINFO-style node: wLength, wValueLength, wType, szKey, padding, Value, padding, Children"""
    head = pad4(struct.pack('<HHH', 0, 0, vtype) + u16(key))
    body = pad4(head + value) + children
    if vlen is None:
        vlen = len(value) // 2 if vtype == 1 else len(value)
    return struct.pack('<HH', len(body), vlen) + body[4:]


v = [int(x) for x in (version.split('.') + ['0'] * 4)[:4]]
ms, ls = (v[0] << 16) | v[1], (v[2] << 16) | v[3]
fixed = struct.pack('<IIIIIIIIIIIII', 0xFEEF04BD, 0x10000, ms, ls, ms, ls, 0x3F, 0, 0x4, 0x1, 0, 0, 0)
strings = {'CompanyName': 'RR Infratech Solutions', 'FileDescription': 'RR Studio Pro - recording studio',
           'ProductName': 'RR Studio Pro', 'ProductVersion': version, 'FileVersion': version,
           'LegalCopyright': '(c) RR Infratech Solutions. Built on Ardour (GPL)', 'OriginalFilename': 'RR Studio Pro.exe', 'InternalName': 'RRStudioPro'}
st = b''.join(pad4(block(k, u16(val))) for k, val in strings.items())
sfi = block('StringFileInfo', children=pad4(block('040904B0', children=st)), vtype=1, vlen=0)
vfi = block('VarFileInfo', children=block('Translation', struct.pack('<HH', 0x0409, 1200), vtype=0), vtype=1, vlen=0)
verinfo = block('VS_VERSION_INFO', fixed, vtype=0, children=pad4(sfi) + vfi)

# resource tree: type -> id -> language -> data
RT_ICON, RT_GROUP_ICON, RT_VERSION = 3, 14, 16
tree = [(RT_ICON, [(i + 1, img) for i, img in enumerate(images)]), (RT_GROUP_ICON, [(1, group)]), (RT_VERSION, [(1, verinfo)])]


def build(machine, reltype):
    dirs, out = [], bytearray()
    # layout pass: directories first, then data entries, then data
    def dirsize(n):
        return 16 + 8 * n
    off = dirsize(len(tree))
    type_off = []
    for _, names in tree:
        type_off.append(off)
        off += dirsize(len(names))
    lang_off = []
    for _, names in tree:
        lo = []
        for _ in names:
            lo.append(off)
            off += dirsize(1)
        lang_off.append(lo)
    entry_off = []
    for _, names in tree:
        eo = []
        for _ in names:
            eo.append(off)
            off += 16
        entry_off.append(eo)
    data_off = []
    for _, names in tree:
        do = []
        for _, data in names:
            off += -off % 8
            do.append(off)
            off += len(data)
        data_off.append(do)
    sec = bytearray(off)
    relocs = []

    def wdir(at, entries):
        struct.pack_into('<IIHHHH', sec, at, 0, 0, 0, 0, 0, len(entries))
        for i, (ident, target) in enumerate(entries):
            struct.pack_into('<II', sec, at + 16 + 8 * i, ident, target)
    wdir(0, [(t, 0x80000000 | type_off[i]) for i, (t, _) in enumerate(tree)])
    for i, (_, names) in enumerate(tree):
        wdir(type_off[i], [(nid, 0x80000000 | lang_off[i][j]) for j, (nid, _) in enumerate(names)])
        for j, (_, data) in enumerate(names):
            wdir(lang_off[i][j], [(0x0409, entry_off[i][j])])
            struct.pack_into('<IIII', sec, entry_off[i][j], data_off[i][j], len(data), 0, 0)
            relocs.append(entry_off[i][j])      # OffsetToData is an RVA: needs a relocation
            sec[data_off[i][j]:data_off[i][j] + len(data)] = data
    hdr = 20 + 40
    raw = hdr
    rel = raw + len(sec)
    sym = rel + 10 * len(relocs)
    obj = bytearray(struct.pack('<HHIIIHH', machine, 1, 0, sym, 1, 0, 0))
    obj += struct.pack('<8sIIIIIIHHI', b'.rsrc', 0, 0, len(sec), raw, rel, 0, len(relocs), 0, 0x40000040)
    obj += sec
    for r in relocs:
        obj += struct.pack('<IIH', r, 0, reltype)
    obj += struct.pack('<8sIhHBB', b'.rsrc', 0, 1, 0, 3, 0) + struct.pack('<I', 4)
    return bytes(obj)


import os
out = sys.argv[3] if len(sys.argv) > 3 else '.'
open(os.path.join(out, 'rsrc_windows_amd64.syso'), 'wb').write(build(0x8664, 3))   # IMAGE_REL_AMD64_ADDR32NB
open(os.path.join(out, 'rsrc_windows_386.syso'), 'wb').write(build(0x14C, 7))      # IMAGE_REL_I386_DIR32NB
print('resources:', count, 'icon images, version', version)
