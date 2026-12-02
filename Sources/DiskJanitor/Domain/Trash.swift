import Foundation

func trashPath(_ path: String) async throws -> Int {
    let safe = try assertAllowed(path)
    let size = await measurePath(safe)
    if !size.exists { return 0 }
    // a symlinked parent folder would make a path that looks whitelisted point outside the whitelist
    try assertAllowed(resolveRealPath((safe as NSString).deletingLastPathComponent))
    try FileManager.default.trashItem(at: URL(fileURLWithPath: safe), resultingItemURL: nil)
    return size.bytes
}

func trashChildren(_ directory: String) async throws -> Int {
    let safe = try assertAllowed(directory)
    var freed = 0
    for entry in (try? readDirectory(safe)) ?? [] {
        // best effort — skip files locked by the OS or apps
        if let bytes = try? await trashPath(safe + "/" + entry.name) {
            freed += bytes
        }
    }
    return freed
}

struct TrashChangedError: LocalizedError {
    let contents: TrashContents

    var errorDescription: String? {
        "A Lixeira mudou desde que você conferiu. Confira de novo antes de esvaziar."
    }
}

// The one irreversible operation: Finder deletes everything in the trash, so it only runs while the
// trash still holds exactly what the person confirmed
func permanentlyEmptyTrash(confirmed: TrashContents) async throws -> CleanupResult {
    let current = try await readTrashContents()
    guard current == confirmed else { throw TrashChangedError(contents: current) }

    let startedAt = Date()
    try await finderEmptyTrash()
    let result = CleanupResult(
        categoryId: "trash",
        startedAt: startedAt,
        finishedAt: Date(),
        freedBytes: current.bytes ?? 0,
        successCount: current.itemCount,
        failed: []
    )
    try? appendHistory(result, categoryLabel: "Lixeira esvaziada")
    return result
}
