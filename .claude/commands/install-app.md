---
description: Rebuild and reinstall Disk Janitor.app to /Applications
---

Invoke the `install-update` skill to rebuild the app and deploy it to /Applications. The skill runs `scripts/install.sh`: release build → assemble `build/Disk Janitor.app` and sign it with the local "Disk Janitor Local Signing" certificate → quit the running app → move the old copy to the Trash → ditto → open → verify.
