import Foundation

private let appsDir = "/Applications"
private let unusedThreshold: TimeInterval = 180 * 86_400

func scanUnusedApps() async -> [ScanItem] {
    let bundles = ((try? readDirectory(appsDir)) ?? [])
        .filter { $0.isDirectory && $0.name.hasSuffix(".app") }
        .map { appsDir + "/" + $0.name }
    let cutoff = Date().addingTimeInterval(-unusedThreshold)

    let items = await bundles.concurrentMap { bundle -> ScanItem? in
        let lastOpened = readLastUsedDate(bundle)
        let size = await measurePath(bundle)
        guard size.exists, size.bytes > 0 else { return nil }
        if let lastOpened, lastOpened >= cutoff { return nil }

        let name = String((bundle as NSString).lastPathComponent.dropLast(".app".count))
        return ScanItem(
            id: "app:\(name)",
            label: name,
            path: bundle,
            kind: .file,
            bytes: size.bytes,
            lastUsed: lastOpened,
            note: lastOpened == nil ? "Nunca aberto (segundo Spotlight)" : nil
        )
    }
    return items.compactMap { $0 }.sorted { $0.bytes > $1.bytes }
}
