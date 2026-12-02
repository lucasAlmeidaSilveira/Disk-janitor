import Foundation

private let appSupportDir = "~/Library/Application Support"
private let cachesDir = "~/Library/Caches"
private let crashpadDir = "Crashpad"
private let reportSubdirs = ["pending", "completed", "new"]

struct CrashStore: Sendable {
    let app: String
    let path: String
    let reportCount: Int
    let targets: [ChildEntry]
}

private struct StoreCandidate: Sendable {
    let root: String
    let path: String
}

private struct ReportFolder: Sendable {
    let target: ChildEntry
    let reportCount: Int
}

private func subdirectories(_ directory: String) -> [String] {
    ((try? readDirectory(directory)) ?? []).filter(\.isDirectory).map { directory + "/" + $0.name }
}

// Apps keep it at <App>/Crashpad; vendor folders nest one level deeper (Google/Chrome/Crashpad)
private func crashpadCandidates(_ root: String, nested: Bool) -> [StoreCandidate] {
    let apps = subdirectories(root)
    let owners = nested ? apps + apps.flatMap(subdirectories) : apps
    return owners.map { StoreCandidate(root: root, path: $0 + "/" + crashpadDir) }
}

private func readStore(_ candidate: StoreCandidate) async -> CrashStore? {
    guard linkStatus(candidate.path)?.isDirectory == true else { return nil }

    let folders = await reportSubdirs.concurrentMap { name -> ReportFolder? in
        let directory = candidate.path + "/" + name
        let reports = readDirectoryNames(directory)
        if reports.isEmpty { return nil }
        let size = await measurePath(directory)
        return ReportFolder(
            target: ChildEntry(name: name, path: directory, bytes: size.bytes, isDirectory: true),
            reportCount: reports.count
        )
    }
    .compactMap { $0 }
    if folders.isEmpty { return nil }

    let owner = (candidate.path as NSString).deletingLastPathComponent
    return CrashStore(
        app: String(owner.dropFirst(candidate.root.count + 1)),
        path: candidate.path,
        reportCount: folders.reduce(0) { $0 + $1.reportCount },
        targets: folders.map(\.target).sorted { $0.bytes > $1.bytes }
    )
}

func scanCrashStores() async -> [CrashStore] {
    let candidates = crashpadCandidates(expandPath(appSupportDir), nested: true)
        + crashpadCandidates(expandPath(cachesDir), nested: false)
    return await candidates.concurrentMap { await readStore($0) }.compactMap { $0 }
}
