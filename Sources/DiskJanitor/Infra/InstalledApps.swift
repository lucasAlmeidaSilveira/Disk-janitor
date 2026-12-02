import Foundation

struct InstalledApp: Sendable {
    let path: String
    let bundleId: String?
    let names: [String]
}

private let appDirs = [
    "/Applications",
    NSHomeDirectory() + "/Applications",
    "/System/Applications",
    "/System/Library/CoreServices",
]

private let maxDepth = 2

// Apps in the Trash, on external volumes or inside Time Machine backups are not "installed"
private let nonInstalledSegments = ["/.Trash/", "/Volumes/", "/Backups.backupdb/"]

private func listApps(in directory: String, depth: Int) -> [String] {
    ((try? readDirectory(directory)) ?? []).filter(\.isDirectory).flatMap { entry -> [String] in
        let full = directory + "/" + entry.name
        if entry.name.hasSuffix(".app") { return [full] }
        return depth > 1 ? listApps(in: full, depth: depth - 1) : []
    }
}

private func listAppsViaSpotlight() async throws -> [String] {
    let paths = (await spotlightFind("kMDItemContentType == 'com.apple.application-bundle'") ?? [])
        .filter { $0.hasSuffix(".app") }
    // Without Spotlight the installed list is incomplete and everything would look orphaned
    if paths.isEmpty {
        throw JanitorError("Spotlight indisponível — não dá pra listar os apps instalados com segurança")
    }
    return paths
}

private func readApp(_ path: String) -> InstalledApp {
    let baseName = String((path as NSString).lastPathComponent.dropLast(".app".count))
    guard let plist = readPropertyList(path + "/Contents/Info.plist") as? [String: Any] else {
        return InstalledApp(path: path, bundleId: nil, names: [baseName])
    }

    var names = [baseName]
    for key in ["CFBundleName", "CFBundleDisplayName"] {
        if let value = plistString(plist, key), !names.contains(value) { names.append(value) }
    }
    return InstalledApp(path: path, bundleId: plistString(plist, "CFBundleIdentifier"), names: names)
}

func listInstalledApps() async throws -> [InstalledApp] {
    async let viaSpotlight = listAppsViaSpotlight()
    let viaDirs = await appDirs.concurrentMap { listApps(in: $0, depth: maxDepth) }.flatMap { $0 }

    let paths = Set(try await viaSpotlight + viaDirs)
        .filter { path in !nonInstalledSegments.contains { path.contains($0) } }
    return await Array(paths).concurrentMap { readApp($0) }
}
