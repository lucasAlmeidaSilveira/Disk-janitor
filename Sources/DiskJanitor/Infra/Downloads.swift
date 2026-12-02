import Foundation

private let downloadsDir = "~/Downloads"
private let installerExtensions = [".dmg", ".pkg", ".iso", ".zip", ".tar.gz", ".xz"]
private let ageThreshold: TimeInterval = 30 * 86_400

func scanOldInstallers() -> [ScanItem] {
    let directory = expandPath(downloadsDir)
    let cutoff = Date().addingTimeInterval(-ageThreshold)
    let entries = (try? readDirectory(directory)) ?? []

    return entries
        .filter { entry in
            let name = entry.name.lowercased()
            return entry.isFile && installerExtensions.contains { name.hasSuffix($0) }
        }
        .compactMap { entry -> ScanItem? in
            let path = directory + "/" + entry.name
            guard let status = fileStatus(path), status.modified <= cutoff else { return nil }
            return ScanItem(
                id: "dl:\(entry.name)",
                label: entry.name,
                path: path,
                kind: .file,
                bytes: status.allocatedBytes,
                lastModified: status.modified
            )
        }
        .sorted { $0.bytes > $1.bytes }
}
