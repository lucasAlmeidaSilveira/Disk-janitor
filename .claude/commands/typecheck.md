---
description: Run swift build and summarize errors and warnings
---

Run `swift build` from the project root and report:
- ✅ If it passes with no warnings: one-line confirmation.
- ❌ If it fails or warns: list each error/warning grouped by file, with file:line references and a one-line description. Don't paste raw compiler output.

If errors are in `Sources/DiskJanitor/Shared/Models.swift`, also warn that Domain, Infra and UI all consume those types — verify every caller.
