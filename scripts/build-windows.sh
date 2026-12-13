#!/usr/bin/env bash
# Build RR Studio Pro for 64-bit Windows natively with MSYS2 (UCRT64) on a Windows machine,
# e.g. GitHub's windows-latest runner (see .github/workflows/build.yml), then package it.
# Run inside an MSYS2 UCRT64 shell with the packages listed in the workflow installed.
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
SRC="$KIT/_build/src"; OUT="$KIT/dist"; mkdir -p "$KIT/_build" "$OUT"
PY=/usr/bin/python3        # MSYS2's POSIX python keeps the toolchain on PATH for waf

echo "=== Ardour $ARDOUR_TAG source + RR branding"
[ -f "$SRC/gtk2_ardour/wscript" ] || git clone -c core.longpaths=true --depth 1 --branch "$ARDOUR_TAG" "$ARDOUR_GIT" "$SRC"
"$PY" "$KIT/scripts/rrpatch.py" "$SRC" "$KIT"

echo "=== FFTW with thread-safe planner (MSYS2's build lacks fftwf_make_planner_thread_safe)"
mkdir -p "$KIT/_build/fftw" && cd "$KIT/_build/fftw"
curl -sSfL --retry 3 -o fftw.tar.gz "https://deb.debian.org/debian/pool/main/f/fftw3/fftw3_3.3.10.orig.tar.gz"
tar xf fftw.tar.gz && cd fftw-3.3.10
./configure --with-pic --enable-sse2 --enable-avx --enable-avx2 --enable-float --enable-threads \
	--with-our-malloc16 --disable-fortran --prefix=/ucrt64 > /dev/null
make -j"$(nproc)" > /dev/null && make install > /dev/null

echo "=== Configure + compile"
cd "$SRC"
# link fftw3f_threads on mingw too (same fix as MSYS2's own Ardour package)
sed -i "s/ and bld.env\['build_target'\] != 'mingw' and bld.env\['build_target'\] != 'msvc'//" libs/audiographer/wscript
sed -i "s/ and not (bld.env\['build_target'\] == 'mingw' and sys.platform != 'win32') and bld.env\['build_target'\] != 'msvc'//" gtk2_ardour/wscript
"$PY" ./waf configure --dist-target=mingw --prefix="$SRC/install" --cxx17 --no-phone-home --optimize --ptformat \
	--with-backends=portaudio,jack,dummy --program-name="$PROGRAM_NAME"
"$PY" ./waf -j"$(nproc)"
"$PY" ./waf install

bash "$KIT/scripts/package-windows.sh" "$SRC/install" "$OUT"
