#!/usr/bin/env bash
# Installs the built Linux package and checks that RR Studio Pro really runs (no screen needed):
# version, headless session, built-in instruments/effects, tracks, save, export.
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
PKG=$(ls "$KIT"/dist/RRStudioPro-*-linux-x86_64.tar.xz | head -n1)
T=$(mktemp -d)
tar -C "$T" -xJf "$PKG"
sh "$(ls -d "$T"/RRStudioPro-*/)install.sh"
B=/opt/RRStudioPro/bin
echo "=== installed programs:"; ls "$B"
# main program keeps Ardour's internal folder name (ardour9); the tools carry the RR name
MAIN=$(ls "$B" | grep -E '^(rrstudiopro|ardour)[0-9]+$' | head -n1); [ -n "$MAIN" ] || { echo "main program missing"; exit 1; }
NEW=$(ls "$B" | grep -E -- '-new_empty_session$' | head -n1); EXP=$(ls "$B" | grep -E -- '-export$' | head -n1)
[ -n "$NEW" ] && [ -n "$EXP" ] || { echo "session tools missing"; exit 1; }
echo "=== version"; "$B/$MAIN" --version 2>&1 | tee "$T/ver.txt" || true
grep -qi "rrstudiopro" "$T/ver.txt" || { echo "version text does not mention RR Studio Pro"; exit 1; }
[ -x /usr/local/bin/rrstudiopro ] || { echo "rrstudiopro command not installed"; exit 1; }
[ -f "/opt/RRStudioPro/share/soundpack/RR Sound Library.sf2" ] || { echo "RR Sound Library.sf2 not installed"; exit 1; }
echo "=== new session"
# Ardour's command-line tools sometimes crash while shutting down AFTER finishing their work,
# so judge them by what they produce, not by their exit code
"$B/$NEW" "$T/session" rrtest || echo "(tool exited with code $? after its work)"
[ -f "$T/session/rrtest.ardour" ] || { echo "session file was not created"; exit 1; }
LUA=$(ls "$B" | grep -E -- '-lua$' | head -n1); [ -n "$LUA" ] || { echo "lua tool missing"; exit 1; }
echo "=== headless session test ($LUA)"
RR_SESSION_DIR="$T/session" "$B/$LUA" "$KIT/tests/smoke.lua" 2>&1 | tee "$T/lua.txt" || true
grep -q "SMOKE OK" "$T/lua.txt" || { echo "headless session test failed"; exit 1; }
echo "=== exported file (written by the session above)"
python3 - "$T/session/rr-export" <<'P'
import glob, sys, wave
f = glob.glob(sys.argv[1] + '/*.wav'); assert f, 'no exported WAV file'
w = wave.open(f[0]); n = w.getnframes() / w.getframerate()
print(f"export ok: {f[0].split('/')[-1]}: {w.getnchannels()} ch, {w.getframerate()} Hz, {n:.1f} s"); assert w.getnchannels() == 2 and 1.5 < n < 3
P
echo "=== smoke test passed"
