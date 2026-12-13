#!/usr/bin/env python3
"""Apply RR Studio Pro branding, theme, shortcuts and installer changes to an Ardour source tree.

Usage: rrpatch.py <ardour-src> <kit-dir>
Every change is checked; the script stops with an error if Ardour's source has moved on
and a patch no longer applies, so a broken build is never produced silently.
"""
import os, re, shutil, sys, glob

SRC, KIT = (os.path.abspath(a) for a in sys.argv[1:3])
PN = 'RRStudioPro'
G = os.path.join(SRC, 'gtk2_ardour')


def die(msg):
    sys.exit('rrpatch: ERROR: ' + msg)


def read(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def write(p, s):
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def replace_once(path, old, new, count=1):
    s = read(path)
    if new in s:
        return  # already applied (script is re-runnable)
    n = s.count(old)
    if n != count:
        die(f'{os.path.relpath(path, SRC)}: expected {count} match(es) of {old!r}, found {n}')
    write(path, s.replace(old, new))


if not os.path.isfile(os.path.join(G, 'wscript')):
    die('not an Ardour source tree: ' + SRC)

# 1. artwork --------------------------------------------------------------------------------
B = os.path.join(KIT, 'branding')
for f in glob.glob(os.path.join(B, PN + '-*.png')):
    shutil.copy(f, os.path.join(G, 'resources'))
shutil.copy(os.path.join(B, PN + '.ico'), os.path.join(G, 'icons'))           # Windows exe + installer icon
shutil.copy(os.path.join(B, PN + '.ico'), os.path.join(G, 'resources'))
osx = os.path.join(SRC, 'tools', 'osx_packaging')
if os.path.isdir(osx) and os.path.exists(os.path.join(B, PN + '.icns')):
    shutil.copy(os.path.join(B, PN + '.icns'), osx)
# Linux desktop icons are hard-coded to the Ardour artwork: make them follow the program name
replace_once(os.path.join(G, 'wscript'), "'resources/Ardour-icon_", "'resources/' + bld.env['PROGRAM_NAME'] + '-icon_", count=6)

# 2. themes: every Ardour theme is offered; the default "dark" theme gets the RR look -----------
TH = os.path.join(G, 'themes')
for f in glob.glob(os.path.join(TH, '*-ardour.colors')):
    shutil.copy(f, f.replace('-ardour.colors', '-' + PN.lower() + '.colors'))


def tint(m):
    name, val = m.group(1), m.group(2)
    r, g, b, a = (int(val[i:i + 2], 16) for i in (0, 2, 4, 6))
    if max(r, g, b) - min(r, g, b) <= 10 and max(r, g, b) <= 0xb0:   # neutral grey -> studio blue-grey
        r, g, b = max(0, r - 3), min(255, g + 2), min(255, b + 10)
    if name.startswith('alert:blue') or 'selected' in name and 'region' in name:
        r, g, b = 0x3d, 0x9b, 0xff
    return f'<Color name="{name}" value="{r:02x}{g:02x}{b:02x}{a:02x}"/>'


dark = os.path.join(TH, 'dark-' + PN.lower() + '.colors')
s = read(dark)
s2 = re.sub(r'<Color name="([^"]+)" value="([0-9a-fA-F]{8})"/>', tint, s)
if s2.count('<Color ') != s.count('<Color '):
    die('theme rewrite lost colours')
write(dark, s2.replace('theme-name="dark"', 'theme-name="dark"'))

# 3. Studio One-style shortcuts ---------------------------------------------------------------
SHORTCUTS = [  # (Ardour action, key, cheat-sheet text)
    ('Transport/Record', 'KP_Multiply', 'record (numpad *)'),
    ('Transport/ToggleClick', 'c', 'metronome on/off'),
    ('Editor/split-region', '<@SECONDARY@>x', 'split at cursor'),
    ('Editor/duplicate', 'd', 'duplicate'),
    ('Common/show-mixer', 'F3', 'show mixer (console)'),
    ('Main/AddTrackBus', 't', 'add tracks'),
    ('Main/ExportAudio', '<@PRIMARY@>e', 'export mixdown'),
    ('Region/quantize-region', 'q', 'quantize'),
]
KEYS = os.path.join(G, 'ardour.keys.in')
lines = read(KEYS).split('\n')
owner = {}
for ln in lines:
    m = re.match(r'%(\S+)\s+(\S+)', ln)
    if m:
        owner[m.group(1)] = m.group(2)


def parse(ln):
    if not ln.startswith('@'):
        return None
    p = ln[1:].split('|')
    if len(p) < 4:
        return None
    return p[0], p[1].strip(), p[2].strip(), '|'.join(p[3:])


actions = {parse(l)[1]: i for i, l in enumerate(lines) if parse(l)}
for act, key, txt in SHORTCUTS:
    if act not in actions:
        die('shortcut action not found in Ardour: ' + act)
targets = {act: key for act, key, _ in SHORTCUTS}
own_of = {act: owner.get(parse(lines[actions[act]])[0].lstrip('-+'), 'Global') for act in targets}
out = []
for ln in lines:
    p = parse(ln)
    if not p:
        out.append(ln)
        continue
    grp, act, key, desc = p
    if act in targets:
        out.append(f'@{grp}|{act}|{targets[act]}|{next(t for a, k, t in SHORTCUTS if a == act)}')
        continue
    o = owner.get(grp.lstrip('-+'), 'Global')
    # a clash = same key in the same window, or a global key that would be shadowed in the main editor
    clash = any(key == k and (o == own_of[a] or (own_of[a] == 'Global' and o in ('Global', 'Editor', 'Editing'))) for a, k in targets.items())
    out.append(';RR moved: ' + ln if clash else ln)   # keep as a comment so nothing is lost
write(KEYS, '\n'.join(out))
replace_once(KEYS, '$ARDOUR Shortcuts', '$RR Studio Pro Shortcuts')

# 4. Windows installer -----------------------------------------------------------------------
PK = os.path.join(SRC, 'tools', 'x-win', 'package.sh')
replace_once(PK, '\t\t--chanstrip)', '''\t\t--rrstudio)
\t\t\tRRSTUDIO=1
\t\t\tWITH_HARRISON_LV2=""        # Harrison XT plugins are not open source: not redistributed
\t\t\tWITH_HARRISON_VBM=""
\t\t\tWITH_COMMERCIAL_X42_LV2=""  # commercial x42 plugins: not redistributed
\t\t\tWITH_GRATIS_X42_LV2=1       # GPL: autotune, drums, organ, limiter, tuner...
\t\t\tWITH_GMSYNTH=1              # GPL General MIDI instrument (piano, strings, drums...)
\t\t\tPROGRAM_NAME=RRStudioPro
\t\t\tPROGRAM_KEY=RRStudioPro
\t\t\tPRODUCT_NAME=RRStudioPro
\t\t\tshift ;;
\t\t--chanstrip)''')
replace_once(PK, 'if test -n "$MIXBUS" -o -n "$LIVETRAX" -o -n "$VBM"; then\n\n# TODO: proper welcome/finish text.',
             '''if test -n "$RRSTUDIO"; then
\tcat >> $NSISFILE << EOF
!define MUI_FINISHPAGE_TITLE "Welcome to RR Studio Pro"
!define MUI_FINISHPAGE_TEXT "RR Studio Pro by RR Infratech Solutions is installed.\\$\\\\r\\$\\\\nOpen it from the Start Menu.\\$\\\\r\\$\\\\nRR Studio Pro is free software built on Ardour (GPL). The source code is available from RR Infratech Solutions."
!define MUI_FINISHPAGE_LINK "User manual"
!define MUI_FINISHPAGE_LINK_LOCATION "${MANUAL_URL}"
!define MUI_FINISHPAGE_NOREBOOTSUPPORT
EOF
elif test -n "$MIXBUS" -o -n "$LIVETRAX" -o -n "$VBM"; then

# TODO: proper welcome/finish text.''')
s = read(PK)
anchor = 'Section "WASAPI sound driver" SecWASAPI'
i = s.find(anchor)
j = s.rfind('cat >> $NSISFILE << EOF', 0, i)
if i < 0 or j < 0:
    die('package.sh: WASAPI section anchor not found')
pack = '''# RR Sound Pack: extra open-source instruments and effects (VST3), see fetch-plugins.sh
if test -n "${RR_SOUNDPACK:-}" -a -d "${RR_SOUNDPACK:-/nonexistent}"; then
	mkdir -p $DESTDIR/soundpack && cp -r "$RR_SOUNDPACK"/. $DESTDIR/soundpack/
	cat >> $NSISFILE << EOF
Section "RR Sound Pack: instruments and effects" SecRRPack
  SetOutPath "\\$COMMONFILES64\\\\VST3"
  File /nonfatal /r soundpack\\\\vst3\\\\*.*
  SetOutPath "\\$INSTDIR\\\\share\\\\soundpack\\\\indian"
  File /r soundpack\\\\indian\\\\*.*
  SetOutPath "\\$INSTDIR\\\\share\\\\soundpack"
  File /nonfatal /r soundpack\\\\licenses
SectionEnd
EOF
fi

'''
if 'SecRRPack' not in s:
    write(PK, s[:j] + pack + s[j:])
print('rrpatch: branding, theme, shortcuts and installer changes applied to', SRC)
