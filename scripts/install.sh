#!/bin/bash
# Rebuilds the app and replaces /Applications/Disk Janitor.app. The previous copy goes to the Trash.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build-app.sh

installed="/Applications/Disk Janitor.app"
if pgrep -f "$installed/Contents/MacOS/" >/dev/null; then
  pkill -f "$installed/Contents/MacOS/" || true
  for _ in $(seq 1 50); do
    pgrep -f "$installed/Contents/MacOS/" >/dev/null || break
    sleep 0.1
  done
fi

if [ -e "$installed" ]; then
  trash "$installed"
fi
ditto "build/Disk Janitor.app" "$installed"
open "$installed"
echo "instalado em $installed"
