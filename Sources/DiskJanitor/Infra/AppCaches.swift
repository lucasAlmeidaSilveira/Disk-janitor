private let appSupportDir = "~/Library/Application Support"

// Only Chromium creates folders with these names, so one of them marks an Electron data folder
private let chromiumMarkers = ["Code Cache", "GPUCache", "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache"]

private let partitionsDir = "Partitions"
private let genericCacheDir = "Cache"

private let electronCacheSubdirs = [genericCacheDir] + chromiumMarkers + [
    "GrShaderCache",
    "ShaderCache",
    "Service Worker/CacheStorage",
    "Service Worker/ScriptCache",
]

struct AppCacheTarget: Sendable {
    let id: String
    let label: String
    let base: String
    var note: String?
}

struct ElectronApp: Sendable {
    let name: String
    let base: String
}

private struct CacheCandidate: Sendable {
    let name: String
    let path: String
}

// Each persistent session partition is a Chromium profile of its own; Notion keeps all its caches in one
private func profileRoots(_ root: String) -> [String] {
    let partitions = (try? readDirectory(root + "/" + partitionsDir)) ?? []
    return [root] + partitions.filter(\.isDirectory).map { root + "/" + partitionsDir + "/" + $0.name }
}

private func cacheCandidates(_ base: String) -> [CacheCandidate] {
    let root = expandPath(base)
    return profileRoots(root).flatMap { profile in
        let prefix = profile == root ? "" : String(profile.dropFirst(root.count + 1)) + "/"
        return electronCacheSubdirs.map { CacheCandidate(name: prefix + $0, path: profile + "/" + $0) }
    }
}

func cacheSubpaths(_ base: String) -> [String] {
    cacheCandidates(base).map(\.path)
}

private func isDirectory(_ path: String) -> Bool {
    fileStatus(path)?.isDirectory ?? false
}

// "Cache" is a generic name: only treat it as regenerable when it has Chromium's disk-cache layout
private func isChromiumDiskCache(_ cache: String) -> Bool {
    isDirectory(cache + "/Cache_Data") || fileStatus(cache + "/index") != nil
}

func measureAppCache(_ base: String) async -> [ChildEntry] {
    let candidates = cacheCandidates(base)
    let sizes = await candidates.concurrentMap { candidate -> PathSize? in
        let isGeneric = candidate.path.hasSuffix("/" + genericCacheDir)
        return isGeneric && !isChromiumDiskCache(candidate.path) ? nil : await measurePath(candidate.path)
    }
    return zip(candidates, sizes).compactMap { candidate, size in
        guard let size, size.exists, size.bytes > 0 else { return nil }
        return ChildEntry(name: candidate.name, path: size.path, bytes: size.bytes, isDirectory: true)
    }
}

func discoverElectronApps() -> [ElectronApp] {
    let root = expandPath(appSupportDir)
    let entries = (try? readDirectory(root)) ?? []
    return entries.filter(\.isDirectory).compactMap { entry in
        let base = root + "/" + entry.name
        return chromiumMarkers.contains { isDirectory(base + "/" + $0) } ? ElectronApp(name: entry.name, base: base) : nil
    }
}
