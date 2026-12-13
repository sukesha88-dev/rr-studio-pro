#!/usr/bin/env bash
# RR Sound Pack: downloads the latest Windows VST3 builds of open-source instruments and
# effects from their official GitHub releases. Runs on the build server (needs internet).
# Usage: scripts/fetch-plugins.sh <output-dir>     -> <output-dir>/vst3, <output-dir>/licenses
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:?usage: fetch-plugins.sh <output-dir>}"
mkdir -p "$OUT/vst3" "$OUT/licenses" "$OUT/tmp"
API=https://api.github.com/repos
AUTH=()
[ -n "${GITHUB_TOKEN:-}" ] && AUTH=(-H "Authorization: Bearer $GITHUB_TOKEN")

# name # repository # asset patterns tried in order, ';'-separated (case-insensitive) # licence
PLUGINS="
Surge XT synthesizer#surge-synthesizer/releases-xt#win64.*pluginsonly.*\.zip$;win64.*\.zip$#GPL-3.0
Dragonfly Reverb#michaelwillis/dragonfly-reverb#win64.*\.zip$;win.*\.zip$#GPL-3.0
LSP Plugins (pro EQ, compressor, gate, limiter, analyser)#lsp-plugins/lsp-plugins#vst3.*win.*(x86_64|x64|64).*\.zip$;win.*(x86_64|x64|64).*vst3.*\.zip$;lv2.*win.*(x86_64|x64|64).*\.zip$;win.*(x86_64|x64|64).*\.zip$#LGPL-3.0
sfizz sampler (plays the RR Sound Library)#sfztools/sfizz#win64.*\.zip$;win.*\.zip$#BSD-2-Clause
Dexed FM synthesizer#asb2m10/dexed#win.*64.*\.zip$;win.*\.zip$;windows.*\.zip$#GPL-3.0
"
mkdir -p "$OUT/lv2"
fail=0
while IFS='#' read -r name repo patterns lic; do
	[ -z "$name" ] && continue
	echo "=== $name ($repo)"
	curl -fsSL --max-time 60 --retry 2 "${AUTH[@]}" "$API/$repo/releases/latest" -o "$OUT/tmp/rel.json" || { echo "!!! release info unavailable"; fail=$((fail+1)); continue; }
	url=$(python3 - "$OUT/tmp/rel.json" "$patterns" <<'P'
import json, re, sys
d = json.load(open(sys.argv[1], encoding='utf-8')); assets = d.get('assets', [])
for pat in sys.argv[2].split(';'):
    hit = [a['browser_download_url'] for a in assets if re.search(pat, a['name'], re.I)]
    if hit:
        print(hit[0]); break
else:
    sys.stderr.write('    available files: ' + ', '.join(a['name'] for a in assets) + '\n')
P
) || url=""   # one plugin's problem must never stop the others
	if [ -z "$url" ]; then echo "!!! no Windows release file matched for $name"; fail=$((fail+1)); continue; fi
	f="$OUT/tmp/$(basename "$url")"
	curl -fsSL --max-time 300 --retry 2 -o "$f" "$url" || { echo "!!! download failed"; fail=$((fail+1)); continue; }
	d="$OUT/tmp/x-$(basename "$repo")"; rm -rf "$d"; mkdir -p "$d"; unzip -q -o "$f" -d "$d" || { echo "!!! could not unpack"; fail=$((fail+1)); continue; }
	n3=$(find "$d" -name '*.vst3' -prune | wc -l); n2=$(find "$d" -type d -name '*.lv2' -prune | wc -l)
	find "$d" -name '*.vst3' -prune -exec cp -r {} "$OUT/vst3/" \;
	find "$d" -type d -name '*.lv2' -prune -exec cp -r {} "$OUT/lv2/" \;
	echo "$name — $lic — https://github.com/$repo" >> "$OUT/licenses/SOUND-PACK.txt"
	echo "    $n3 VST3 + $n2 LV2 from $(basename "$url")"
	if [ "$n3" -eq 0 ] && [ "$n2" -eq 0 ]; then echo "    archive contents:"; (cd "$d" && find . -maxdepth 3 | head -30); fail=$((fail+1)); fi
done <<< "$PLUGINS"
rm -rf "$OUT/tmp"
# RR Indian Sound Library (SFZ + FLAC, made from RR Studio's own instrument models) for the sfizz sampler
cp -r "$KIT/sounds/indian" "$OUT/indian"
echo "RR Indian Sound Library — 12 instruments + Indian percussion kit — (c) RR Infratech Solutions" >> "$OUT/licenses/SOUND-PACK.txt"
echo "=== Sound pack: $(ls "$OUT/vst3" | wc -l) VST3 + $(ls "$OUT/lv2" | wc -l) LV2 plugins, $fail problem(s)"
ls "$OUT/vst3" "$OUT/lv2"
# a missing plugin does not stop the build; the build log lists it
exit 0
