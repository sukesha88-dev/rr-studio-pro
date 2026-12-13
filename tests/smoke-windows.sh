#!/usr/bin/env bash
# Installs the real Setup.exe silently on a Windows machine and checks the installed RR Studio Pro:
# files, uninstall entry, sound library, then a headless session with built-in synth/effects and an export.
# Run in an MSYS2 shell after scripts/build-windows.sh.
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
SETUP=$(ls "$KIT"/dist/RRStudioPro-*-w64-Setup.exe | head -n1)
R=/c/RRSP; T=$(mktemp -d)
echo "=== silent install of $(basename "$SETUP")"
MSYS2_ARG_CONV_EXCL='*' "$SETUP" /S /D=C:\\RRSP
for f in "RR Studio Pro.exe" "Uninstall RR Studio Pro.exe" "LICENSE.txt" "share/soundpack/indian/sitar.sfz" "share/soundpack/indian/indian_percussion.sfz" "share/soundpack/RR Sound Library.sf2"; do
	[ -e "$R/$f" ] || { echo "missing after install: $f"; exit 1; }; echo "installed: $f"
done
MSYS2_ARG_CONV_EXCL='*' reg query "HKLM\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\RRStudioPro" /v DisplayName
echo "plug-ins in RR Studio Pro's own folder:"; ls "$R/lib/lv2" 2>/dev/null || true
LIB=$(basename "$(find "$R/lib" -mindepth 1 -maxdepth 1 -type d -iregex '.*/[a-z]*[0-9]+' | head -n1)")
W(){ cygpath -w "$1"; }
export PATH="$R/bin:$R/lib/$LIB:$PATH"
# same settings as the RR launcher: ARDOUR_DLL_PATH is ONE folder
export ARDOUR_DLL_PATH="$(W "$R/lib/$LIB")" ARDOUR_BACKEND_PATH="$(W "$R/lib/$LIB/backends")"
export ARDOUR_DATA_PATH="$(W "$R/share/$LIB")" ARDOUR_CONFIG_PATH="$(W "$R/etc/$LIB")"
echo "engine modules:"; ls "$R/lib/$LIB/backends"
export VAMP_PATH="$(W "$R/lib/vamp")" LV2_PATH="$(W "$R/lib/lv2")"
NEW=$(find "$R" -iname '*new_empty_session*.exe' | head -n1); EXP=$(find "$R" -iname '*-export.exe' | head -n1)
LUA=$(find "$R" \( -iname 'luasession*.exe' -o -iname '*-lua.exe' \) | head -n1)
echo "tools: $NEW | $EXP | $LUA"; [ -n "$NEW" ] && [ -n "$EXP" ] && [ -n "$LUA" ]
echo "=== new session"
"$NEW" "$(W "$T/session")" rrtest || echo "(tool exited with code $? after its work)"
[ -f "$T/session/rrtest.ardour" ] || { echo "session file was not created"; exit 1; }
echo "=== headless session test"
RR_SESSION_DIR="$(W "$T/session")" "$LUA" "$(W "$KIT/tests/smoke.lua")" 2>&1 | tee "$T/lua.txt" || true
grep -q "SMOKE OK" "$T/lua.txt" || { echo "headless session test failed"; exit 1; }
echo "=== exported file (written by the session above)"
python3 - "$T/session/rr-export" <<'P'
import glob, sys, wave
f = glob.glob(sys.argv[1] + '/*.wav'); assert f, 'no exported WAV file'
w = wave.open(f[0]); n = w.getnframes() / w.getframerate()
print(f"export ok: {f[0].split('/')[-1]}: {w.getnchannels()} ch, {w.getframerate()} Hz, {n:.1f} s"); assert w.getnchannels() == 2 and 1.5 < n < 3
P
echo "=== start the studio through the RR launcher (window cannot be seen on the build server)"
"$R/RR Studio Pro.exe" & sleep 25
if MSYS2_ARG_CONV_EXCL='*' tasklist /FI "IMAGENAME eq $LIB.exe" | grep -qi "$LIB.exe"; then
	echo "launcher started $LIB.exe and it is still running after 25 s (all its DLLs load)"
	MSYS2_ARG_CONV_EXCL='*' taskkill /F /IM "$LIB.exe" > /dev/null
else
	echo "!!! $LIB.exe is not running 25 s after the launcher started it"; exit 1
fi
echo "=== smoke test passed"
