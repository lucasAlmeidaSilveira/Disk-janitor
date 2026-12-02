import Foundation

struct CleanupRequest: Sendable {
    let categoryId: String
    let itemIds: Set<String>
}

func cleanCategory(
    _ request: CleanupRequest,
    emit: (CleanupProgress) async -> Void
) async throws -> CleanupResult {
    guard let category = findCategory(request.categoryId) else {
        throw JanitorError("categoria desconhecida: \(request.categoryId)")
    }

    let startedAt = Date()
    // the caller only names items; what gets trashed comes from a fresh scan, never from stale UI data
    let fresh = try await scanCategory(request.categoryId)
    let items = fresh.items.filter { request.itemIds.contains($0.id) && $0.cleanable }

    var freedBytes = 0
    var successCount = 0
    var failed: [CleanupFailure] = []

    for (index, item) in items.enumerated() {
        await emit(CleanupProgress(
            categoryId: request.categoryId,
            currentIndex: index,
            total: items.count,
            currentLabel: item.label,
            freedBytes: freedBytes
        ))
        do {
            freedBytes += try await category.cleanItem(item)
            successCount += 1
        } catch {
            failed.append(CleanupFailure(itemId: item.id, path: item.path, message: error.localizedDescription))
        }
    }

    await emit(CleanupProgress(
        categoryId: request.categoryId,
        currentIndex: items.count,
        total: items.count,
        currentLabel: "Concluído",
        freedBytes: freedBytes
    ))

    let result = CleanupResult(
        categoryId: request.categoryId,
        startedAt: startedAt,
        finishedAt: Date(),
        freedBytes: freedBytes,
        successCount: successCount,
        failed: failed
    )
    // history is best-effort; never fail a cleanup because of logging
    try? appendHistory(result, categoryLabel: category.meta.label)
    return result
}
