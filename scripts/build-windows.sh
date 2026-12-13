#!/usr/bin/env bash
# Cross-compile RR Studio Pro for 64-bit Windows and build the setup.exe, using Ardour's own
# official MinGW build stack. Run as root in an Ubuntu 24.04 machine/container with internet.
# Takes 1.5-3 hours the first time (the dependency stack is cached afterwards).
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
export XARCH=${XARCH:-x86_64}
export ROOT=${ROOT:-/home/ardour}          # Ardour's scripts expect this layout
export MAKEFLAGS=${MAKEFLAGS:--j$(nproc)}
SRC="$ROOT/src/rrstudiopro"; OUT="$KIT/dist"; mkdir -p "$ROOT/src" "$OUT"

apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git curl wget unzip rsync nsis python3 ca-certificates sudo

# 1. Ardour's dependency stack (gtk, glib, libsndfile, portaudio with ASIO, ...)
if [ ! -f "$ROOT/win-stack-w64/include/pa_asio.h" ] && [ ! -d "$ROOT/win-stack-w64/lib" ]; then
	[ -d "$ROOT/build-tools" ] || git clone --depth 1 "$BUILD_TOOLS_GIT" "$ROOT/build-tools"
	STACK=$(find "$ROOT/build-tools" -name 'x-mingw.sh' | head -n1)
	[ -n "$STACK" ] || { echo "x-mingw.sh not found in ardour-build-tools"; exit 1; }
	echo "=== Building Windows dependency stack with $STACK"
	XARCH=$XARCH ROOT=$ROOT bash "$STACK"
fi

# 2. Source + branding
"$KIT/scripts/apply-branding.sh" "$SRC"

# 3. Compile (ASIO-capable portaudio backend when the stack provides it)
cd "$SRC"
BACKENDS="jack,dummy"; [ -f "$ROOT/win-stack-w64/include/pa_asio.h" ] && BACKENDS="jack,dummy,portaudio"
ARDOURCFG="--with-backends=$BACKENDS --program-name=$PROGRAM_NAME --optimize --no-phone-home --ptformat" \
	tools/x-win/compile.sh

# 4. Sound pack + installer
"$KIT/scripts/fetch-plugins.sh" "$ROOT/soundpack"
RR_SOUNDPACK="$ROOT/soundpack" TMPDIR=$OUT tools/x-win/package.sh --rrstudio
ls -lh "$OUT"
