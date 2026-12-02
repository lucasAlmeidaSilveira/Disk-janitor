#!/bin/bash
# Publishes the app as a GitHub release, tagged with the version in resources/Info.plist.
set -euo pipefail
cd "$(dirname "$0")/.."

notes="${1:?uso: scripts/release.sh <arquivo com as notas da versão>}"
version="$(plutil -extract CFBundleShortVersionString raw resources/Info.plist)"

# The download has to be built from the same code as the commit the release tags on GitHub
git fetch -q origin
if ! git diff --quiet origin/main -- Package.swift Sources resources scripts/build-app.sh \
  || [ -n "$(git ls-files --others --exclude-standard -- Package.swift Sources resources)" ]; then
  echo "o código do app difere do origin/main: commite e faça o push antes de publicar" >&2
  exit 1
fi

scripts/build-app.sh
zip="build/Disk-Janitor-$version-arm64.zip"
# ditto keeps the bundle and its signature intact; macOS calls an app whose signature broke "damaged"
ditto -c -k --keepParent "build/Disk Janitor.app" "$zip"

gh release create "v$version" "$zip" --target "$(git rev-parse origin/main)" \
  --title "Disk Janitor $version" --notes-file "$notes"
