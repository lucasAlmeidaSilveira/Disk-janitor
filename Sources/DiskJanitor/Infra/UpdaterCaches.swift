private let cachesDir = "~/Library/Caches"

// Squirrel.Mac (*.ShipIt) and electron-updater (*-updater) keep downloaded installers here
private let updaterSuffixes = [".ShipIt", "-updater"]

struct UpdaterCache: Sendable {
    let app: String
    let path: String
}

func listUpdaterCaches() -> [UpdaterCache] {
    let root = expandPath(cachesDir)
    let entries = (try? readDirectory(root)) ?? []
    return entries.compactMap { entry in
        guard entry.isDirectory, let suffix = updaterSuffixes.first(where: { entry.name.hasSuffix($0) }) else { return nil }
        return UpdaterCache(app: String(entry.name.dropLast(suffix.count)), path: root + "/" + entry.name)
    }
}
