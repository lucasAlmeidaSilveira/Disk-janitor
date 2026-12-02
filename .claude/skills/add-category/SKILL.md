---
name: add-category
description: Guides adding a new cleanup category to disk-janitor. TRIGGER when the user asks to "add a category", "add cleanup for X", "add support for cleaning Y", or similar. The single extension point is Sources/DiskJanitor/Domain/Categories.swift — no UI changes needed.
---

# Add a category to disk-janitor

Adding a category is **one file change** in most cases: `Sources/DiskJanitor/Domain/Categories.swift`. The UI is data-driven: the sidebar, tables, preview and history all render whatever the category returns.

## Decide the tier

Ask the user (or infer):

- 🟢 `.safe` — cache or regenerable data. No login lost. No user files.
- 🟡 `.caution` — may invalidate local sessions or offline caches. User data at risk only if they trash the wrong item.
- 🔴 `.review` — involves user's own files. Item-by-item selection required.

## Decide the scan strategy

Which fits?

- **Fixed paths** (like Spotify cache, npm cache): add a `[Target]` constant and scan with `measureTargets(_:)`.
- **Enumeration** (like `/Applications/*.app` or `~/Downloads/*.dmg`): write a scanner in `Sources/DiskJanitor/Infra/<Name>.swift` returning `[ScanItem]`. Every item needs `kind` (`.file`, `.directory`, or `.command` when `path` is not a real path). Optional fields the UI already renders: `lastModified`/`lastUsed` (activity column), `group` (rows grouped with subtotal), `targets` (the exact subpaths removed when the clean is partial), `note`, and `cleanable: false` for informational rows.
- **External tool** (like `docker system df` or `mdfind`): wrap the tool in `Sources/DiskJanitor/Infra/<Name>.swift` using `run`/`tryRun`.

## Decide the clean strategy

`cleanItem` returns the bytes freed.

- **Trash children of a dir**: `cleanItem: { try await cleanChildren($0) }` (cache dirs; keeps the folder itself)
- **Trash single file or folder**: `cleanItem: { try await trashPath($0.path) }`
- **Trash only the listed subpaths**: `cleanItem: { await cleanTargets($0) }` (partial cleans whose scan filled `targets`)
- **External tool**: custom logic in Infra (like Docker's `pruneDocker()`). It doesn't go through the Trash, so the preview flags `.command` items as permanent — make sure the item's `kind` is `.command`.
- **Filtered iteration**: iterate children, skip some, trash the rest (like the wallpaper scan, shared by scan and clean so the size shown matches what is removed)

## Checklist

1. Add scan infra if needed → `Sources/DiskJanitor/Infra/<Name>.swift`
2. Add an entry to the `categories` array in `Domain/Categories.swift`:
   ```swift
   Category(
       meta: CategoryMeta(
           id: "<kebab-case-id>",
           label: "<Nome em pt-BR>",
           description: "<Descrição curta em pt-BR>",
           tier: .safe,
           icon: "<lowercase-key>"
       ),
       scan: { await scanFn() },
       cleanItem: { try await cleanFn($0) }
   )
   ```
3. If a new icon key is needed, map it to an SF Symbol in the `icons` dict in `Sources/DiskJanitor/UI/Components/CategoryRow.swift`.
4. Verify:
   - `swift build` (zero errors, zero warnings)
   - `swift run DiskJanitor`, scan the new category, and open its items

## Safety reminders (CLAUDE.md invariants)

- Any `cleanItem` must use `trashPath` / `trashChildren` (or the helpers above that call them) — never `FileManager.removeItem`, `unlink`, `rm`.
- Paths from your own scan are already under your controlled targets, and `trashPath` validates them with `assertAllowed`. If you introduce any other source of paths, validate with `assertAllowed(path)` first.
- If you write a new infra module that runs a tool, use `run`/`tryRun` from `Infra/Shell.swift` (executable + argument array, never a shell).
- If you change cleaning logic, test with one small item first (the Trash lets you undo).

## After adding

Invoke the `safety-reviewer` agent to check the invariants weren't violated.
