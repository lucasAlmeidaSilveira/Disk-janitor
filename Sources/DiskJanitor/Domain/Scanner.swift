import Foundation

func scanCategory(_ categoryId: String) async throws -> ScanResult {
    guard let category = findCategory(categoryId) else { throw JanitorError("categoria desconhecida: \(categoryId)") }

    async let owners = findOpenFileOwners()
    let output = try await category.scan()
    let ownerOf = await owners

    let items = output.items.map { item -> ScanItem in
        if item.kind == .command { return item }
        var annotated = item
        annotated.runningApp = ownerOf(item.targets?.map(\.path) ?? [item.path])
        return annotated
    }

    return ScanResult(
        categoryId: categoryId,
        scannedAt: Date(),
        totalBytes: items.reduce(0) { $1.cleanable ? $0 + $1.bytes : $0 },
        items: items,
        hiddenCount: output.hiddenCount,
        errors: output.errors
    )
}
