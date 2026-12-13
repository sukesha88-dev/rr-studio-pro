#!/usr/bin/env bash
# Fetch the pinned Ardour engine (if needed) and turn it into RR Studio Pro.
# Usage: scripts/apply-branding.sh <source-dir>
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
. "$KIT/rrkit.conf"
SRC="${1:?usage: apply-branding.sh <source-dir>}"

if [ ! -f "$SRC/gtk2_ardour/wscript" ]; then
	echo "=== Fetching Ardour $ARDOUR_TAG"
	git clone --depth 1 --branch "$ARDOUR_TAG" "$ARDOUR_GIT" "$SRC"
fi
# Ardour's version script reads git tags: keep the real tag so the version number is right
python3 "$KIT/scripts/rrpatch.py" "$SRC" "$KIT"
