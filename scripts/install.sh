#!/bin/bash
# Builds Lock In, installs it to ~/Applications, and (re)launches it.
# It registers itself to launch at login on first run; toggle in the menu.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh

DEST="$HOME/Applications"
mkdir -p "$DEST"
pkill -x LockIn 2>/dev/null || true
sleep 0.5
rm -rf "$DEST/LockIn.app"
cp -R build/LockIn.app "$DEST/LockIn.app"
open "$DEST/LockIn.app"
echo "Installed to $DEST/LockIn.app"
