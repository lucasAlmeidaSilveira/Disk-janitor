---
name: install-update
description: Rebuilds and reinstalls the Disk Janitor .app into /Applications/. TRIGGER when the user asks to "update the installed app", "reinstall", "atualizar o app", or wants their code changes reflected in the app launched from Launchpad/Spotlight. Not for iterating (use `swift run DiskJanitor` for that).
---

# Update installed Disk Janitor.app

This runs the full pipeline: build → assemble and sign → quit the running app → swap the installed copy → open.

## Preflight

1. Confirm you're at `~/disk-janitor`. If not, `cd` there first.
2. Ask the user to finish any cleanup in progress (the app will be closed).

## Run

```bash
cd ~/disk-janitor
scripts/install.sh
```

What the script does:

1. **`scripts/build-app.sh`** — `swift build -c release --arch arm64`, then assembles `build/Disk Janitor.app` (executable, `resources/Info.plist`, `resources/icon.icns` as `AppIcon.icns`) and signs it with the local "Disk Janitor Local Signing" certificate. **A signature is required on Apple Silicon**, and this one stays the same across builds, so the permissions macOS granted (Full Disk Access, Finder automation) keep working.
2. **`pkill`** — quits the running copy from `/Applications/` and waits for it to exit.
3. **`trash`** — moves the old `/Applications/Disk Janitor.app` to the Trash (never `rm`).
4. **`ditto`** — copies the new bundle into `/Applications/`.
5. **`open`** — launches the new build.

## Verify

- `pgrep -fl "Disk Janitor.app"` shows `/Applications/Disk Janitor.app/Contents/MacOS/DiskJanitor`.
- `codesign -d -r- "/Applications/Disk Janitor.app"` shows `certificate leaf = H"…"` (not `cdhash`).
- The window reflects the UI changes. Launching from Spotlight or Launchpad uses the new binary.

## When it fails

- **Build errors**: run `swift build` and fix them first.
- **"cannot verify developer" from Gatekeeper**: only happens if the .app was AirDropped/downloaded. A local build has no quarantine attribute. If it does happen: `xattr -dr com.apple.quarantine "/Applications/Disk Janitor.app"`.
- **"falta o certificado \"Disk Janitor Local Signing\""**: the one-time setup hasn't run on this Mac. It changes the keychain and certificate trust settings and shows password dialogs, so ask the user before running `scripts/setup-signing.sh`.
- **macOS asks for permissions again after a reinstall**: check `codesign -d -r-` on the installed app. If it shows `cdhash`, the build was signed ad-hoc; if the certificate was recreated, the user has to grant Full Disk Access again.

## Report back

- Show the size of the deployed `.app` (`du -sh "/Applications/Disk Janitor.app"`)
- Confirm the process is running
