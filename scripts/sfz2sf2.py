#!/usr/bin/env python3
"""Convert the RR Sound Library (SFZ + FLAC) into one SoundFont 2 bank, "RR Sound Library.sf2",
which RR Studio Pro's built-in ACE Fluid Synth plays without any extra plug-in.

Usage: sfz2sf2.py <sounds/indian dir> <output.sf2>        (needs ffmpeg on PATH)

Presets (bank 0, program number):  0 Sitar  1 Veena  2 Sarod  3 Santoor  4 Tanpura  5 Tumbi
6 Ektara  7 Bansuri  8 Shehnai  9 Nadaswaram  10 Harmonium  11 Sarangi  12 Violin  13 Cello
14 Flute  15 Choir.   Bank 128 program 0: Indian Percussion (notes 60-82, see indian_percussion.sfz).
"""
import math, os, re, struct, subprocess, sys

ORDER = ['sitar', 'veena', 'sarod', 'santoor', 'tanpura', 'tumbi', 'ektara', 'bansuri', 'shehnai',
         'nadaswaram', 'harmonium', 'sarangi', 'violin', 'cello', 'flute', 'choir']
RATE = 44100
# SoundFont generator numbers
G_RELEASE, G_INSTRUMENT, G_KEYRANGE, G_SAMPLEID, G_MODES, G_ROOT = 38, 41, 43, 53, 54, 58


def parse_sfz(path):
    glob_opts, regions = {}, []
    for line in open(path, encoding='utf-8'):
        line = line.split('//')[0].strip()
        if not line:
            continue
        kv = dict(re.findall(r'(\w+)=(\S+)', line))
        if line.startswith('<global>'):
            glob_opts.update(kv)
        elif line.startswith('<region>'):
            regions.append(kv)
    return glob_opts, regions


def decode(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', str(RATE), '-'],
                         check=True, capture_output=True).stdout
    return raw


def timecents(sec):
    return max(-12000, min(8000, round(1200 * math.log2(max(sec, 0.001)))))


def name20(s):
    b = s.encode('ascii', 'replace')[:19]
    return b + b'\0' * (20 - len(b))


def chunk(cid, data):
    if len(data) % 2:
        data += b'\0'
    return cid + struct.pack('<I', len(data)) + data


def lst(kind, body):
    return chunk(b'LIST', kind + body)


def build(root, out):
    smpl = bytearray()
    shdr, inst, ibag, igen, phdr, pbag, pgen = [], [], [], [], [], [], []
    plan = [(name, 0, prog) for prog, name in enumerate(ORDER)] + [('indian_percussion', 128, 0)]
    for name, bank, prog in plan:
        sfz = os.path.join(root, name + '.sfz')
        if not os.path.exists(sfz):
            sys.exit('missing ' + sfz)
        g, regions = parse_sfz(sfz)
        drum = bank == 128
        release = 5.0 if drum else float(g.get('ampeg_release', '0.3'))
        title = 'Indian Percussion' if drum else name.capitalize()
        inst.append((title, len(ibag)))
        for r in regions:
            pcm = decode(os.path.join(root, r['sample']))
            start = len(smpl) // 2
            smpl += pcm + b'\0' * 92            # 46 zero sample points after every sample (SF2 rule)
            end = start + len(pcm) // 2
            key = int(r.get('pitch_keycenter', r.get('key', 60)))
            lo, hi = (int(r['key']),) * 2 if 'key' in r else (int(r.get('lokey', 0)), int(r.get('hikey', 127)))
            sid = len(shdr)
            shdr.append((os.path.splitext(os.path.basename(r['sample']))[0][:19], start, end, start + 8, max(start + 16, end - 8), key))
            ibag.append(len(igen))
            igen += [(G_KEYRANGE, lo | (hi << 8)), (G_RELEASE, timecents(release) & 0xFFFF), (G_MODES, 0),
                     (G_ROOT, key), (G_SAMPLEID, sid)]
        phdr.append((title, prog, bank, len(pbag)))
        pbag.append(len(pgen))
        pgen += [(G_INSTRUMENT, len(inst) - 1)]
    # terminal records
    inst.append(('EOI', len(ibag)))
    ibag.append(len(igen)); igen.append((0, 0))
    phdr.append(('EOP', 0, 0, len(pbag)))
    pbag.append(len(pgen)); pgen.append((0, 0))

    info = chunk(b'ifil', struct.pack('<HH', 2, 1)) + chunk(b'isng', b'EMU8000\0') + \
        chunk(b'INAM', b'RR Sound Library\0') + chunk(b'ICOP', b'RR Infratech Solutions, GPL-2.0-or-later\0') + \
        chunk(b'ICMT', b'Indian instruments, orchestra and choir for RR Studio Pro\0')
    p_hdr = b''.join(name20(n) + struct.pack('<HHHIII', p, b, i, 0, 0, 0) for n, p, b, i in phdr)
    p_bag = b''.join(struct.pack('<HH', g_, 0) for g_ in pbag)
    p_gen = b''.join(struct.pack('<HH', o, a) for o, a in pgen)
    i_nst = b''.join(name20(n) + struct.pack('<H', i) for n, i in inst)
    i_bag = b''.join(struct.pack('<HH', g_, 0) for g_ in ibag)
    i_gen = b''.join(struct.pack('<HH', o, a) for o, a in igen)
    s_hdr = b''.join(name20(n) + struct.pack('<IIIIIBbHH', s, e, ls, le, RATE, k, 0, 0, 1) for n, s, e, ls, le, k in shdr)
    s_hdr += name20('EOS') + b'\0' * 26
    pdta = chunk(b'phdr', p_hdr) + chunk(b'pbag', p_bag) + chunk(b'pmod', b'\0' * 10) + chunk(b'pgen', p_gen) + \
        chunk(b'inst', i_nst) + chunk(b'ibag', i_bag) + chunk(b'imod', b'\0' * 10) + chunk(b'igen', i_gen) + chunk(b'shdr', s_hdr)
    body = b'sfbk' + lst(b'INFO', info) + lst(b'sdta', chunk(b'smpl', bytes(smpl))) + lst(b'pdta', pdta)
    with open(out, 'wb') as f:
        f.write(b'RIFF' + struct.pack('<I', len(body)) + body)
    print(f'{out}: {len(phdr) - 1} presets, {len(shdr)} samples, {os.path.getsize(out) / 1e6:.0f} MB')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2])
