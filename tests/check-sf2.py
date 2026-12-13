#!/usr/bin/env python3
"""Checks "RR Sound Library.sf2".
  check-sf2.py <file.sf2>                 structure (the way a SoundFont player reads it)
  check-sf2.py <file.sf2> --play          also plays every instrument with FluidSynth (the engine
                                          inside RR Studio Pro's ACE Fluid Synth): sound + pitch
"""
import math, os, shutil, struct, subprocess, sys, tempfile, wave

path = sys.argv[1]
d = open(path, 'rb').read()
ok = True


def check(name, cond, info=''):
    global ok
    ok &= bool(cond)
    print(('PASS ' if cond else 'FAIL ') + name + (f' — {info}' if info != '' else ''))


def chunks(buf, off, end):
    out = {}
    while off < end:
        cid, size = buf[off:off + 4], struct.unpack_from('<I', buf, off + 4)[0]
        out[cid] = (off + 8, size)
        off += 8 + size + (size & 1)
    return out


check('RIFF sfbk file', d[:4] == b'RIFF' and d[8:12] == b'sfbk' and struct.unpack_from('<I', d, 4)[0] + 8 == len(d))
lists = {}
off = 12
while off < len(d):
    cid, size = d[off:off + 4], struct.unpack_from('<I', d, off + 4)[0]
    if cid == b'LIST':
        lists[d[off + 8:off + 12]] = (off + 12, size - 4)
    off += 8 + size + (size & 1)
check('INFO, sdta and pdta lists present', set(lists) >= {b'INFO', b'sdta', b'pdta'})
info = chunks(d, *(lambda o, s: (o, o + s))(*lists[b'INFO']))
ver = struct.unpack_from('<HH', d, info[b'ifil'][0])
check('version 2.x', ver[0] == 2, ver)
sd = chunks(d, *(lambda o, s: (o, o + s))(*lists[b'sdta']))
smpl_off, smpl_size = sd[b'smpl']
nsmp = smpl_size // 2
pd = chunks(d, *(lambda o, s: (o, o + s))(*lists[b'pdta']))
sizes = {b'phdr': 38, b'pbag': 4, b'pmod': 10, b'pgen': 4, b'inst': 22, b'ibag': 4, b'imod': 10, b'igen': 4, b'shdr': 46}
check('all 9 preset/instrument/sample tables present', set(pd) == set(sizes), sorted(x.decode() for x in pd))
check('every table has whole records', all(pd[k][1] % v == 0 and pd[k][1] >= 2 * v or (k in (b'pmod', b'imod') and pd[k][1] == v) for k, v in sizes.items()))


def recs(k, fmt):
    o, s = pd[k]
    n = s // sizes[k]
    return [struct.unpack_from(fmt, d, o + i * sizes[k]) for i in range(n)]


phdr = recs(b'phdr', '<20sHHHIII'); pbag = recs(b'pbag', '<HH'); pgen = recs(b'pgen', '<HH')
inst = recs(b'inst', '<20sH'); ibag = recs(b'ibag', '<HH'); igen = recs(b'igen', '<HH'); shdr = recs(b'shdr', '<20sIIIIIBbHH')
nm = lambda b: b.split(b'\0')[0].decode()
check('terminal records EOP / EOI / EOS', nm(phdr[-1][0]) == 'EOP' and nm(inst[-1][0]) == 'EOI' and nm(shdr[-1][0]) == 'EOS')
mono = lambda L: all(a <= b for a, b in zip(L, L[1:]))
check('bag indices increase', mono([p[3] for p in phdr]) and mono([b[0] for b in pbag]) and mono([i[1] for i in inst]) and mono([b[0] for b in ibag]))
check('last bag indices point at the generator ends', pbag[-1][0] == len(pgen) - 1 and ibag[-1][0] == len(igen) - 1)
presets = {(p[2], p[1]): nm(p[0]) for p in phdr[:-1]}
check('17 presets: 16 melodic + percussion kit on bank 128', len(presets) == 17 and (128, 0) in presets, presets)
bad = []
for i, s in enumerate(shdr[:-1]):
    n, st, en, ls, le, rate, key, corr, link, typ = s
    if not (0 <= st < en <= nsmp - 46 and st <= ls < le <= en and rate == 44100 and typ == 1):
        bad.append(nm(n))
check('every sample inside the sample data, 44.1 kHz mono', not bad and len(shdr) - 1 == 294, bad[:5] or f'{len(shdr) - 1} samples')
zbad = []
for ii in range(len(inst) - 1):
    for z in range(inst[ii][1], inst[ii + 1][1]):
        g = igen[ibag[z][0]:ibag[z + 1][0]]
        if not g or g[0][0] != 43 or g[-1][0] != 53 or g[-1][1] >= len(shdr) - 1:
            zbad.append((nm(inst[ii][0]), z))
check('every instrument zone: key range first, sample last (SF2 order rule)', not zbad, zbad[:3])
pbad = []
for pi in range(len(phdr) - 1):
    for z in range(phdr[pi][3], phdr[pi + 1][3]):
        g = pgen[pbag[z][0]:pbag[z + 1][0]]
        if not g or g[-1][0] != 41 or g[-1][1] >= len(inst) - 1:
            pbad.append(nm(phdr[pi][0]))
check('every preset points at an instrument', not pbad, pbad)

if '--play' in sys.argv:
    fs = shutil.which('fluidsynth')
    check('FluidSynth available', fs)
    if fs:
        T = tempfile.mkdtemp()

        def vlq(n):
            b = [n & 0x7F]
            while n > 0x7F:
                n >>= 7; b.insert(0, (n & 0x7F) | 0x80)
            return bytes(b)
        # one test MIDI file: each melodic preset plays A3 (57) and A4 (69); the kit plays tabla Dha and Na
        ev, tests, t = [], [], 0
        TPQ, step = 480, 480 * 2         # 120 BPM: one note per second
        for (bank, prog), name in sorted(presets.items()):
            ch = 9 if bank == 128 else 0
            if ch == 0:
                ev.append((t, bytes([0xC0, prog])))
            for note in ([60, 62] if bank == 128 else [57, 69]):
                ev.append((t, bytes([0x90 | ch, note, 100]))); ev.append((t + step * 3 // 4, bytes([0x80 | ch, note, 0])))
                tests.append((name, note, t / TPQ * 0.5, bank)); t += step
        ev.sort(key=lambda e: e[0])
        trk, last = b'', 0
        for tt, m in ev:
            trk += vlq(tt - last) + m; last = tt
        trk += b'\x00\xff\x2f\x00'
        mid = os.path.join(T, 't.mid')
        open(mid, 'wb').write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, TPQ) + b'MTrk' + struct.pack('>I', len(trk)) + trk)
        out = os.path.join(T, 'o.wav')
        subprocess.run([fs, '-ni', '-g', '0.6', '-r', '44100', '-F', out, path, mid], check=True, capture_output=True)
        w = wave.open(out); sr = w.getframerate(); ch = w.getnchannels()
        raw = w.readframes(w.getnframes()); samples = struct.unpack('<%dh' % (len(raw) // 2), raw)[::ch]
        silent, offpitch, rows = [], [], []
        for name, note, sec, bank in tests:
            a = int((sec + 0.05) * sr); seg = samples[a:a + int(0.5 * sr)]
            peak = max(abs(x) for x in seg) / 32768 if seg else 0
            if peak < 0.01:
                silent.append(f'{name} {note}'); continue
            if bank == 128:
                rows.append(f'{name} {note}: peak {peak:.2f}'); continue
            # pitch by autocorrelation
            n = min(len(seg), 8192); x = [v / 32768 for v in seg[:n]]
            f0 = 440 * 2 ** ((note - 69) / 12); best, bl = -1, 0
            for L in range(int(sr / (f0 * 1.12)), int(sr / (f0 / 1.12)) + 1):
                c = sum(x[i] * x[i + L] for i in range(0, n - L, 2))
                if c > best: best, bl = c, L
            cents = 1200 * math.log2((sr / bl) / f0) if bl else 999
            rows.append(f'{name} {note}: {cents:+.0f} cents')
            if abs(cents) > 25:
                offpitch.append(f'{name} {note} {cents:+.0f}c')
        print('    ' + ' | '.join(rows))
        check('FluidSynth plays every instrument (none silent)', not silent, silent)
        check('every instrument plays at the right pitch (within 25 cents)', not offpitch, offpitch)
sys.exit(0 if ok else 1)
