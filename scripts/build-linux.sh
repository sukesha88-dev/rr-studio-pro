#!/usr/bin/env bash
# Build RR Studio Pro for Linux (x86_64) on Ubuntu 24.04 and pack it as a .tar.xz with an installer.
# Usage (as root, e.g. on a GitHub runner or in an Ubuntu 24.04 container): scripts/build-linux.sh
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
WORK="${WORK:-$KIT/_build}"
SRC="$WORK/src"; OUT="$KIT/dist"; mkdir -p "$WORK" "$OUT"

echo "=== Installing build dependencies"
# source packages are needed for "build-dep"; add them whatever format the machine uses
. /etc/os-release
printf 'deb-src http://archive.ubuntu.com/ubuntu %s main universe\ndeb-src http://archive.ubuntu.com/ubuntu %s-updates main universe\n' "$VERSION_CODENAME" "$VERSION_CODENAME" > /etc/apt/sources.list.d/rr-deb-src.list
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get build-dep -y -qq ardour || true
# every library Ardour 9 checks for (from its wscripts); names that don't exist on this release are skipped
PKGS="build-essential git python3 pkg-config gettext xz-utils libboost-dev libglib2.0-dev libglibmm-2.4-dev
 libatk1.0-dev libatkmm-1.6-dev libpango1.0-dev libpangomm-1.4-dev libcairo2-dev libcairomm-1.0-dev libgdk-pixbuf-2.0-dev
 libfontconfig1-dev libfreetype6-dev libharfbuzz-dev libx11-dev libxext-dev libxi-dev libxrandr-dev libxinerama-dev
 libsndfile1-dev libflac-dev libogg-dev libsamplerate0-dev libcurl4-openssl-dev libarchive-dev liblo-dev libtag1-dev
 vamp-plugin-sdk librubberband-dev libasound2-dev libjack-jackd2-dev libpulse-dev libusb-1.0-0-dev libhidapi-dev
 libdbus-1-dev libudev-dev libwebsockets-dev libxml2-dev liblilv-dev libserd-dev libsord-dev libsratom-dev lv2-dev
 libsuil-dev liblrdf0-dev libaubio-dev libfftw3-dev libfluidsynth-dev libpng-dev libjpeg-dev libreadline-dev
 libcppunit-dev libsigc++-2.0-dev libsoundtouch-dev libltc-dev libcwiid-dev libbluetooth-dev"
AVAIL=""; for p in $PKGS; do apt-cache show "$p" > /dev/null 2>&1 && AVAIL="$AVAIL $p" || echo "  (not on this release: $p)"; done
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends $AVAIL

"$KIT/scripts/apply-branding.sh" "$SRC"
cd "$SRC"
./waf configure --program-name="$PROGRAM_NAME" --cxx17 --optimize --no-phone-home --freedesktop --ptformat \
	--with-backends=jack,alsa,pulseaudio,dummy --prefix=/opt/$PROGRAM_NAME
./waf -j"$(nproc)"
./waf i18n || true
rm -rf "$WORK/pkg"; ./waf install --destdir="$WORK/pkg"

VER=$(git describe --tags 2>/dev/null || echo "$ARDOUR_TAG")
PKG="$PROGRAM_NAME-$VER-linux-x86_64"
STAGE="$WORK/$PKG"; rm -rf "$STAGE"; mkdir -p "$STAGE"
cp -a "$WORK/pkg/opt/$PROGRAM_NAME" "$STAGE/$PROGRAM_NAME"
cp COPYING "$STAGE/COPYING"
mkdir -p "$STAGE/$PROGRAM_NAME/share/soundpack" && cp -r "$KIT/sounds/indian" "$STAGE/$PROGRAM_NAME/share/soundpack/indian"
[ -f "$KIT/sounds/RR Sound Library.sf2" ] && cp "$KIT/sounds/RR Sound Library.sf2" "$STAGE/$PROGRAM_NAME/share/soundpack/" || echo "!!! RR Sound Library.sf2 not found"
cat > "$STAGE/install.sh" << 'EOF'
#!/bin/sh
# Installs RR Studio Pro into /opt and adds it to the applications menu
set -e
here="$(cd "$(dirname "$0")" && pwd)"
sudo rm -rf /opt/RRStudioPro && sudo cp -a "$here/RRStudioPro" /opt/RRStudioPro
exe=$(ls /opt/RRStudioPro/bin/ | grep -i -m1 -E '^(rrstudiopro|ardour)[0-9]*$')
sudo ln -sf "/opt/RRStudioPro/bin/$exe" /usr/local/bin/rrstudiopro
sudo tee /usr/share/applications/rrstudiopro.desktop > /dev/null << D
[Desktop Entry]
Type=Application
Name=RR Studio Pro
Comment=Record, produce, mix and master music
Exec=/usr/local/bin/rrstudiopro %f
Icon=/opt/RRStudioPro/share/$(ls /opt/RRStudioPro/share | grep -m1 ardour)/resources/RRStudioPro-icon_256px.png
Categories=AudioVideo;Audio;Music;
D
echo "RR Studio Pro installed. Start it from the applications menu or run: rrstudiopro"
EOF
chmod +x "$STAGE/install.sh"
tar -C "$WORK" -cJf "$OUT/$PKG.tar.xz" "$PKG"
ls -lh "$OUT"
