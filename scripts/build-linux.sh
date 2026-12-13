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
DEBIAN_FRONTEND=noninteractive apt-get build-dep -y -qq ardour
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git python3 libboost-dev libarchive-dev \
	libwebsockets-dev libusb-1.0-0-dev libcppunit-dev liblo-dev libtag1-dev libpangomm-1.4-dev \
	libcwiid-dev libsuil-dev liblilv-dev libsratom-dev libserd-dev libsord-dev lv2-dev \
	libvamp-hostsdk3v5 vamp-plugin-sdk librubberband-dev libaubio-dev libsamplerate0-dev \
	libsndfile1-dev libfftw3-dev libjack-jackd2-dev libasound2-dev libpulse-dev xz-utils || true

"$KIT/scripts/apply-branding.sh" "$SRC"
cd "$SRC"
./waf configure --program-name="$PROGRAM_NAME" --optimize --no-phone-home --freedesktop --ptformat \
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
