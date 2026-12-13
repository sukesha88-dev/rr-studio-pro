#!/usr/bin/env bash
# Turn the MSYS2 install tree into a self-contained RR Studio Pro folder, a portable .zip and a Setup.exe.
# Usage (MSYS2 UCRT64 shell): package-windows.sh <install-dir> <out-dir>
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
INST="$1"; OUT="$2"; MAJOR="${ARDOUR_TAG%%.*}"
LIBDIR=$(find "$INST/lib" -mindepth 1 -maxdepth 1 -type d -iregex ".*/[a-z]*$MAJOR" | head -n1)
[ -n "$LIBDIR" ] || { echo "no program library folder in $INST/lib:"; ls "$INST/lib"; exit 1; }
LIB=$(basename "$LIBDIR")
EXE=$(find "$LIBDIR" -maxdepth 1 -type f -iname '*-[0-9]*.exe' | head -n1)
[ -n "$EXE" ] || { echo "main program not found in $LIBDIR:"; ls "$LIBDIR" | head -40; exit 1; }
echo "=== Packaging: library folder $LIB, main program $(basename "$EXE")"
DIST="$OUT/RRStudioPro"; rm -rf "$DIST"; mkdir -p "$DIST/bin" "$DIST/lib" "$DIST/share" "$DIST/etc"
cp -a "$INST/bin/." "$DIST/bin/"; rm -f "$DIST/bin/$LIB"
cp -a "$LIBDIR" "$DIST/lib/"; mv "$DIST/lib/$LIB/$(basename "$EXE")" "$DIST/bin/$LIB.exe"
SH=$(find "$INST/share" -mindepth 1 -maxdepth 1 -type d -name "$LIB" | head -n1); [ -n "$SH" ] && cp -a "$SH" "$DIST/share/"
ET=$(find "$INST/etc" -mindepth 1 -maxdepth 1 -type d -name "$LIB" 2>/dev/null | head -n1 || true); [ -n "$ET" ] && cp -a "$ET" "$DIST/etc/"
for d in ladspa lv2 vamp; do [ -d "/ucrt64/lib/$d" ] && cp -a "/ucrt64/lib/$d" "$DIST/lib/" || true; done
# GTK pixbuf loaders / glib schemas the toolkit may need at run time
[ -d /ucrt64/lib/gdk-pixbuf-2.0 ] && cp -a /ucrt64/lib/gdk-pixbuf-2.0 "$DIST/lib/" || true
echo "=== Collecting runtime DLLs"
for round in 1 2 3 4 5 6; do
	n=0
	while read -r f; do
		while read -r dll; do
			[ -f "$dll" ] || continue
			name=$(basename "$dll")
			if [ ! -f "$DIST/bin/$name" ] && [ ! -f "$DIST/lib/$LIB/$name" ]; then cp "$dll" "$DIST/bin/"; n=$((n+1)); fi
		done < <(ldd "$f" 2>/dev/null | awk '/=> *\//{print $3}' | grep '^/ucrt64/bin/' || true)
	done < <(find "$DIST" -type f \( -iname '*.exe' -o -iname '*.dll' \))
	echo "    round $round: $n new DLLs"; [ "$n" -eq 0 ] && break
done
echo "=== RR Sound Library + licences"
mkdir -p "$DIST/share/soundpack"
cp -r "$KIT/sounds/indian" "$DIST/share/soundpack/indian"
[ -f "$KIT/sounds/RR Sound Library.sf2" ] && cp "$KIT/sounds/RR Sound Library.sf2" "$DIST/share/soundpack/" || echo "!!! RR Sound Library.sf2 not found"
cp "$KIT/LICENSE" "$DIST/LICENSE.txt"; [ -f "$KIT/_build/src/COPYING" ] && cp "$KIT/_build/src/COPYING" "$DIST/COPYING.txt"
echo "=== Launcher with RR icon"
( cd "$KIT/launcher" && python3 "$KIT/scripts/mkrsrc.py" "$KIT/branding/RRStudioPro.ico" "$ARDOUR_TAG.0.0" . \
  && CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H windowsgui -s -w -X main.lib=$LIB" -o "$DIST/RR Studio Pro.exe" . )
VER=$(cd "$KIT/_build/src" 2>/dev/null && git describe --tags 2>/dev/null || echo "$ARDOUR_TAG")
echo "=== Portable zip"
( cd "$OUT" && rm -f "RRStudioPro-$VER-windows-x64-portable.zip" && zip -qr "RRStudioPro-$VER-windows-x64-portable.zip" RRStudioPro )
echo "=== Sound Pack plugins"
timeout 900 bash "$KIT/scripts/fetch-plugins.sh" "$OUT/soundpack" || echo "!!! Sound Pack incomplete (continuing without the missing plugins)"
echo "=== Installer"
MAKENSIS=$(command -v makensis || true)
for c in "/c/Program Files (x86)/NSIS/makensis.exe" "/c/Program Files/NSIS/makensis.exe"; do [ -z "$MAKENSIS" ] && [ -x "$c" ] && MAKENSIS="$c"; done
if [ -z "$MAKENSIS" ] && [ -x /c/ProgramData/chocolatey/bin/choco.exe ]; then /c/ProgramData/chocolatey/bin/choco.exe install nsis -y --no-progress > /dev/null; MAKENSIS="/c/Program Files (x86)/NSIS/makensis.exe"; fi
[ -n "$MAKENSIS" ] || { echo "NSIS not found"; exit 1; }
w(){ cygpath -w "$1"; }
PACK=(); [ -n "$(ls -A "$OUT/soundpack/vst3" "$OUT/soundpack/lv2" 2>/dev/null)" ] && PACK=("-DPACKDIR=$(w "$OUT/soundpack")")
NV=$(echo "$ARDOUR_TAG" | awk -F. '{printf "%d.%d", $1, $2}')
"$MAKENSIS" -V3 -DVERSION="$NV" -DSRCDIR="$(w "$DIST")" -DOUTFILE="$(w "$OUT")\\RRStudioPro-$VER-w64-Setup.exe" \
	-DICON="$(w "$KIT/branding/RRStudioPro.ico")" -DLICENSEFILE="$(w "$DIST/LICENSE.txt")" "${PACK[@]}" "$(w "$KIT/installer/rrstudiopro.nsi")"
ls -lh "$OUT"
