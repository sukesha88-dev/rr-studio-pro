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

# name | repository | asset-name pattern (grep -E) | licence
PLUGINS="
Surge XT synthesizer|surge-synthesizer/releases-xt|win64.*\.zip$|GPL-3.0
Dragonfly Reverb|michaelwillis/dragonfly-reverb|[Ww]in(dows)?-?(x)?64.*\.zip$|GPL-3.0
LSP Plugins (pro EQ, compressor, gate, limiter, analyser)|lsp-plugins/lsp-plugins|windows-x86_64\.zip$|LGPL-3.0
sfizz sampler (piano, strings, drum kits in SFZ)|sfztools/sfizz|win64\.zip$|BSD-2-Clause
Dexed FM synthesizer|asb2m10/dexed|[Ww]in.*64.*\.zip$|GPL-3.0
"

fail=0
while IFS='|' read -r name repo pattern lic; do
	[ -z "$name" ] && continue
	echo "=== $name ($repo)"
	url=$(curl -fsSL "${AUTH[@]}" "$API/$repo/releases/latest" \
		| python3 -c "import json,sys,re;d=json.load(sys.stdin);a=[x['browser_download_url'] for x in d.get('assets',[]) if re.search(sys.argv[1],x['name'])];print(a[0] if a else '')" "$pattern") || url=""
	if [ -z "$url" ]; then echo "!!! no Windows release found for $name, skipping"; fail=$((fail+1)); continue; fi
	f="$OUT/tmp/$(basename "$url")"
	curl -fsSL -o "$f" "$url"
	d="$OUT/tmp/x-$(basename "$repo")"; mkdir -p "$d"; unzip -q -o "$f" -d "$d"
	n=$(find "$d" -type d -name '*.vst3' -prune | wc -l)
	find "$d" -type d -name '*.vst3' -prune -exec cp -r {} "$OUT/vst3/" \;
	echo "$name — $lic — https://github.com/$repo" >> "$OUT/licenses/SOUND-PACK.txt"
	echo "    $n VST3 bundle(s) from $(basename "$url")"
	[ "$n" -gt 0 ] || fail=$((fail+1))
done <<< "$PLUGINS"
rm -rf "$OUT/tmp"
# RR Indian Sound Library (SFZ + FLAC, made from RR Studio's own instrument models) for the sfizz sampler
cp -r "$KIT/sounds/indian" "$OUT/indian"
echo "RR Indian Sound Library — 12 instruments + Indian percussion kit — (c) RR Infratech Solutions" >> "$OUT/licenses/SOUND-PACK.txt"
echo "=== Sound pack: $(ls "$OUT/vst3" | wc -l) plugins, $fail problem(s)"
ls "$OUT/vst3"
# a missing plugin does not stop the build; the build log lists it
exit 0
