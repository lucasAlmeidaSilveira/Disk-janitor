#!/bin/bash
# Builds "build/Disk Janitor.app" from the SwiftPM executable, without Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

identity="Disk Janitor Local Signing"
if ! security find-identity -v -p codesigning | grep -q "\"$identity\""; then
  echo "falta o certificado \"$identity\": rode scripts/setup-signing.sh uma vez" >&2
  exit 1
fi

swift build -c release --arch arm64
binary="$(swift build -c release --arch arm64 --show-bin-path)/DiskJanitor"

app="build/Disk Janitor.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/DiskJanitor"
cp resources/Info.plist "$app/Contents/Info.plist"
cp resources/icon.icns "$app/Contents/Resources/AppIcon.icns"

# A stable identity keeps the permissions macOS granted (Full Disk Access, Finder automation) across rebuilds
codesign --force --sign "$identity" "$app"
echo "$app"
