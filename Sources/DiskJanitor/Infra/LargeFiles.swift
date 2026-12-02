import Foundation

private let minBytes = 500 * 1024 * 1024
private let maxItems = 30

private let skippedSegments = [
    "/node_modules/",
    "/.git/",
    "/.venv/",
    "/venv/",
    "/__pycache__/",
    "/Library/Containers/com.docker.docker/",
    "/Library/CloudStorage/",
]

private let skippedBundles = [
    ".app/", ".photoslibrary/", ".musiclibrary/", ".imovielibrary/", ".framework/", ".bundle/", ".kext/", ".pkg/",
]

private func shouldSkip(_ path: String) -> Bool {
    if skippedSegments.contains(where: { path.contains($0) }) { return true }
    let lowered = path.lowercased()
    return skippedBundles.contains { lowered.contains($0) }
}

struct LargeFilesScan: Sendable {
    let items: [ScanItem]
    let hiddenCount: Int
    let errors: [ScanIssue]
}

private struct LargeFile {
    let path: String
    let bytes: Int
    let modified: Date
}

func scanLargeFiles(isCoveredElsewhere: (String) -> Bool) async -> LargeFilesScan {
    let home = NSHomeDirectory()
    guard let paths = await spotlightFind("kMDItemFSSize > \(minBytes)", onlyIn: home) else {
        return LargeFilesScan(
            items: [],
            hiddenCount: 0,
            errors: [ScanIssue(path: home, message: "Spotlight (mdfind) falhou ou demorou demais para responder.")]
        )
    }

    let found = paths
        .filter { !$0.isEmpty && !shouldSkip($0) && !isCoveredElsewhere($0) }
        .compactMap { path -> LargeFile? in
            guard let status = fileStatus(path), status.isFile else { return nil }
            return LargeFile(path: path, bytes: status.allocatedBytes, modified: status.modified)
        }
        .sorted { $0.bytes > $1.bytes }
    let top = found.prefix(maxItems)

    let items = top.map { file in
        ScanItem(
            id: "lf:\(file.path)",
            label: (file.path as NSString).lastPathComponent,
            path: file.path,
            kind: .file,
            bytes: file.bytes,
            lastModified: file.modified,
            lastUsed: readLastUsedDate(file.path)
        )
    }
    return LargeFilesScan(items: items, hiddenCount: found.count - top.count, errors: [])
}
