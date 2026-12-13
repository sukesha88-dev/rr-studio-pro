#!/usr/bin/env bash
# Checks that the RR Studio Pro changes apply cleanly to the pinned Ardour release.
# Runs in seconds; no compiler needed. Usage: tests/verify-kit.sh [existing-ardour-checkout]
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ -n "${1:-}" ]; then cp -a "$1" "$T/src"; else git clone -q --depth 1 --branch "$ARDOUR_TAG" "$ARDOUR_GIT" "$T/src"; fi
S="$T/src"; G="$S/gtk2_ardour"; pass=0; fail=0
ok(){ if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }

python3 "$KIT/scripts/rrpatch.py" "$S" "$KIT" > /dev/null
python3 "$KIT/scripts/rrpatch.py" "$S" "$KIT" > /dev/null   # must be safe to run twice

for f in splash small-splash icon_16px icon_22px icon_32px icon_48px icon_256px icon_512px; do
	ok "artwork $PROGRAM_NAME-$f.png installed" "[ -s '$G/resources/$PROGRAM_NAME-$f.png' ]"
done
ok "Windows icon icons/$PROGRAM_NAME.ico" "[ -s '$G/icons/$PROGRAM_NAME.ico' ]"
ok "Linux icons follow program name" "[ \$(grep -c \"bld.env\['PROGRAM_NAME'\] + '-icon_\" '$G/wscript') -eq 6 ]"
ok "no Ardour artwork referenced for icons" "! grep -q \"'resources/Ardour-icon_\" '$G/wscript'"
ok "all themes available for RR Studio Pro" "[ \$(ls '$G'/themes/*-rrstudiopro.colors | wc -l) -eq \$(ls '$G'/themes/*-ardour.colors | wc -l) ]"
ok "default dark theme is valid XML" "python3 -c \"import xml.dom.minidom,sys;xml.dom.minidom.parse('$G/themes/dark-rrstudiopro.colors')\""
ok "dark theme has the RR blue-grey look" "grep -q 'value=\"[0-9a-f]\{6\}ff\"' '$G/themes/dark-rrstudiopro.colors' && ! cmp -s '$G/themes/dark-rrstudiopro.colors' '$G/themes/dark-ardour.colors'"
python3 "$S/tools/fmt-bindings.py" --platform=linux --winkey=Mod4 --accelmap 1 "$G/ardour.keys.in" > "$T/keys" 2> "$T/keys.err" || true
ok "shortcut file compiles with Ardour's own tool" "[ -s '$T/keys' ] && [ ! -s '$T/keys.err' ]"
for a in 'Transport/Record' 'Transport/ToggleClick' 'Editor/split-region' 'Editor/duplicate' 'Common/show-mixer' 'Main/AddTrackBus' 'Main/ExportAudio' 'Region/quantize-region'; do
	ok "shortcut set: $a" "grep -q \"$a\" '$T/keys'"
done
ok "each new key used once per window" "[ \$(grep -c '^@.*|t|' '$G/ardour.keys.in') -le 1 ]"
ok "installer: --rrstudio option" "grep -q -- '--rrstudio)' '$S/tools/x-win/package.sh'"
ok "installer: Harrison (non-free) plugins excluded" "grep -A3 -- '--rrstudio)' '$S/tools/x-win/package.sh' | grep -q 'WITH_HARRISON_LV2=\"\"'"
ok "installer: RR welcome page" "grep -q 'Welcome to RR Studio Pro' '$S/tools/x-win/package.sh'"
ok "installer: sound pack section" "grep -q 'SecRRPack' '$S/tools/x-win/package.sh'"
ok "installer script still valid bash" "bash -n '$S/tools/x-win/package.sh'"
ok "configure accepts --program-name" "grep -q \"'--program-name'\" '$S/wscript'"
ok "Indian Sound Library: 17 SFZ instruments" "[ \$(ls '$KIT'/sounds/indian/*.sfz | wc -l) -eq 17 ]"
ok "Indian Sound Library: every sample file present" "python3 -c \"import re,os,glob,sys;d='$KIT/sounds/indian';m=[s for f in glob.glob(d+'/*.sfz') for s in re.findall(r'sample=(\\\\S+)',open(f).read()) if not os.path.exists(os.path.join(d,s))];sys.exit(1 if m else 0)\""
ok "installer installs Indian Sound Library" "grep -q 'soundpack.*indian' '$S/tools/x-win/package.sh'"
for f in "$KIT"/scripts/*.sh "$KIT"/tests/*.sh; do ok "bash syntax $(basename "$f")" "bash -n '$f'"; done
echo "=== $pass passed, $fail failed"
[ "$fail" -eq 0 ]
