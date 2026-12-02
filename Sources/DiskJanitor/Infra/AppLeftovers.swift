import Foundation

private enum LocationMode: Sendable {
    case bundle, mixed, group, launchAgent
}

private struct Location: Sendable {
    let dir: String
    let label: String
    let mode: LocationMode
    var stripSuffixes: [String] = []
    // Tiny files that installed apps of the same vendor may still read (e.g. shared Office prefs)
    var vendorOwned = false
}

private let locations: [Location] = [
    Location(dir: "Application Support", label: "Application Support", mode: .mixed),
    Location(dir: "Caches", label: "Cache", mode: .bundle),
    Location(dir: "Containers", label: "Container (dados do app)", mode: .bundle),
    Location(dir: "Group Containers", label: "Group Container", mode: .group),
    Location(dir: "Preferences", label: "Preferências", mode: .bundle, stripSuffixes: [".plist"], vendorOwned: true),
    Location(dir: "Saved Application State", label: "Estado salvo de janelas", mode: .bundle, stripSuffixes: [".savedState"]),
    Location(dir: "HTTPStorages", label: "HTTP storage", mode: .bundle, stripSuffixes: [".binarycookies"]),
    Location(dir: "WebKit", label: "WebKit storage", mode: .bundle),
    Location(dir: "Cookies", label: "Cookies", mode: .bundle, stripSuffixes: [".binarycookies"]),
    Location(dir: "LaunchAgents", label: "Launch Agent", mode: .launchAgent, stripSuffixes: [".plist"]),
]

private let bundleIdPattern = /^[a-z0-9-]+(\.[a-z0-9_-]+)+$/.ignoresCase()
private let uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.ignoresCase()
private let teamIdPattern = /^([A-Z0-9]{10})\.(.+)$/
// Unicode word boundaries don't break at "." between letters, so "tvappservices.container" needs the simple kind
private let appleNamespacePattern = /^([a-z]+\.)?(com\.apple\.|is\.workflow\.|tvappservices\b)/
    .ignoresCase()
    .wordBoundaryKind(.simple)

// macOS-owned or user-data folders in Application Support that never belong to a removable app
private let protectedNames: Set<String> = [
    "addressbook", "animoji", "appplaceholdersyncd", "appstore", "apple", "askpermission", "askpermissiond",
    "automator", "byhost", "caches", "callhistorydb", "callhistorytransactions", "cef", "clouddocs",
    "contactsd", "controlcenter", "crashreporter", "differentialprivacy", "diskimages", "dock", "facetime",
    "familycircled", "fileprovider", "homeenergyd", "icdd", "icloud", "identityservicesd", "knowledge",
    "locationaccessstored", "mail", "mbuseragent", "messages", "mobilesync", "music", "networkserviceproxy",
    "notes", "photos", "safari", "sesstorage", "softwareupdate", "spotlight", "stickersd", "syncservices",
    "tipsd",
]

private let minNamePrefixLength = 5

private struct OwnershipIndex: Sendable {
    var bundleIds: [String] = []
    var names: Set<String> = []
    var vendors: Set<String> = []
}

private struct Candidate: Sendable {
    let key: String
    let path: String
    let location: Location
}

// The history and preferences of the running app must never look like leftovers, even when it
// runs from outside /Applications or Spotlight has not indexed it yet
private let thisApp = InstalledApp(path: "", bundleId: "com.lucassh.diskjanitor", names: ["Disk Janitor", "disk-janitor"])

private func normalizeName(_ value: String) -> String {
    value.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
}

private func vendorOf(_ bundleId: String) -> String? {
    let segments = bundleId.lowercased().split(separator: ".", omittingEmptySubsequences: false)
    return segments.count >= 3 ? normalizeName(String(segments[1])) : nil
}

private func buildIndex(_ apps: [InstalledApp]) -> OwnershipIndex {
    var index = OwnershipIndex()
    for app in apps {
        if let bundleId = app.bundleId {
            index.bundleIds.append(bundleId.lowercased())
            if let vendor = vendorOf(bundleId) { index.vendors.insert(vendor) }
        }
        for name in app.names {
            let normalized = normalizeName(name)
            if !normalized.isEmpty { index.names.insert(normalized) }
        }
    }
    return index
}

private func isBundleOwned(_ key: String, _ index: OwnershipIndex) -> Bool {
    let lower = key.lowercased()
    return index.bundleIds.contains { lower == $0 || lower.hasPrefix($0 + ".") || $0.hasPrefix(lower + ".") }
}

private func isNameOwned(_ key: String, _ index: OwnershipIndex) -> Bool {
    let normalized = normalizeName(key)
    if normalized.isEmpty || index.vendors.contains(normalized) { return true }
    return index.names.contains { name in
        normalized == name || (name.count >= minNamePrefixLength && normalized.hasPrefix(name))
    }
}

private func isVendorOwned(_ key: String, _ index: OwnershipIndex) -> Bool {
    vendorOf(key).map { index.vendors.contains($0) } ?? false
}

private func stripSuffixes(_ name: String, _ suffixes: [String]) -> String {
    for suffix in suffixes where name.hasSuffix(suffix) {
        return String(name.dropLast(suffix.count))
    }
    return name
}

private func isIgnoredKey(_ key: String) -> Bool {
    key.hasPrefix(".") || key.contains(appleNamespacePattern) || key.contains(uuidPattern)
}

private func isBundleId(_ key: String) -> Bool {
    key.contains(bundleIdPattern)
}

private func listEntries(_ dir: String) -> [String] {
    readDirectoryNames(dir).filter { !$0.hasPrefix(".") }
}

private func findBundleOrphans(_ location: Location, _ dir: String, _ index: OwnershipIndex) -> [Candidate] {
    listEntries(dir).compactMap { entry in
        let key = stripSuffixes(entry, location.stripSuffixes)
        if isIgnoredKey(key) || !isBundleId(key) { return nil }
        if isBundleOwned(key, index) { return nil }
        if location.vendorOwned && isVendorOwned(key, index) { return nil }
        return Candidate(key: key, path: dir + "/" + entry, location: location)
    }
}

private func findMixedOrphans(_ location: Location, _ dir: String, _ index: OwnershipIndex) -> [Candidate] {
    listEntries(dir).compactMap { entry in
        let key = stripSuffixes(entry, location.stripSuffixes)
        if isIgnoredKey(key) || protectedNames.contains(normalizeName(key)) { return nil }
        let owned = isBundleId(key) ? isBundleOwned(key, index) : isNameOwned(key, index)
        return owned ? nil : Candidate(key: key, path: dir + "/" + entry, location: location)
    }
}

// Group containers are shared by every app of the same Team ID, so one live sibling keeps them all
private func findGroupOrphans(_ location: Location, _ dir: String, _ index: OwnershipIndex) -> [Candidate] {
    struct Parsed {
        let entry: String
        let teamId: String?
        let rest: String
    }

    let parsed = listEntries(dir).map { entry -> Parsed in
        let teamMatch = entry.wholeMatch(of: teamIdPattern)
        var rest = teamMatch.map { String($0.output.2) } ?? entry
        if rest.hasPrefix("group.") { rest = String(rest.dropFirst("group.".count)) }
        return Parsed(entry: entry, teamId: teamMatch.map { String($0.output.1) }, rest: rest)
    }
    let isOwned = { (candidate: Parsed) in
        isBundleOwned(candidate.rest, index) || isVendorOwned(candidate.rest, index)
    }
    let aliveTeams = Set(parsed.compactMap { candidate in isOwned(candidate) ? candidate.teamId : nil })

    return parsed
        .filter { !isIgnoredKey($0.rest) && isBundleId($0.rest) }
        .filter { candidate in
            !isOwned(candidate) && !(candidate.teamId.map { aliveTeams.contains($0) } ?? false)
        }
        .map { Candidate(key: $0.entry, path: dir + "/" + $0.entry, location: location) }
}

private func launchAgentProgramExists(_ plistPath: String) -> Bool {
    guard let plist = readPropertyList(plistPath) as? [String: Any] else { return true }
    guard let program = plistString(plist, "Program") ?? plistFirstArrayString(plist, "ProgramArguments"),
          program.hasPrefix("/")
    else { return true }
    return pathExists(program)
}

private func findLaunchAgentOrphans(_ location: Location, _ dir: String) -> [Candidate] {
    listEntries(dir).compactMap { entry in
        guard entry.hasSuffix(".plist") else { return nil }
        let key = stripSuffixes(entry, location.stripSuffixes)
        if isIgnoredKey(key) { return nil }
        let path = dir + "/" + entry
        return launchAgentProgramExists(path) ? nil : Candidate(key: key, path: path, location: location)
    }
}

private func findOrphans(_ location: Location, library: String, index: OwnershipIndex) -> [Candidate] {
    let dir = library + "/" + location.dir
    switch location.mode {
    case .bundle: return findBundleOrphans(location, dir, index)
    case .mixed: return findMixedOrphans(location, dir, index)
    case .group: return findGroupOrphans(location, dir, index)
    case .launchAgent: return findLaunchAgentOrphans(location, dir)
    }
}

// Extensions and helpers (com.vendor.App.Widget) belong with their app (com.vendor.App).
// Group containers carry a Team ID and a "group." prefix that the app's other leftovers don't.
private func appKeyOf(_ key: String) -> String {
    var bare = key.wholeMatch(of: teamIdPattern).map { String($0.output.2) } ?? key
    if bare.hasPrefix("group.") { bare = String(bare.dropFirst("group.".count)) }
    if isBundleId(bare) {
        let segments = bare.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        if segments.count >= 3 { return "\(segments[1]).\(segments[2])" }
    }
    return normalizeName(bare)
}

// A folder named after the app ("REAPER") joins the bundle-id group of that app ("cockos.reaper")
private func joinNamedFoldersToBundles(_ items: inout [ScanItem]) {
    var bundleGroupsByApp: [String: Set<String>] = [:]
    for item in items {
        guard let group = item.group else { continue }
        let parts = group.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count > 1, !parts[1].isEmpty else { continue }
        bundleGroupsByApp[String(parts[1]), default: []].insert(group)
    }
    for index in items.indices {
        if let candidates = bundleGroupsByApp[items[index].group ?? ""], candidates.count == 1 {
            items[index].group = candidates.first
        }
    }
}

private func toScanItem(_ candidate: Candidate) async -> ScanItem? {
    let size = await measurePath(candidate.path)
    guard size.exists else { return nil }
    let status = fileStatus(candidate.path)
    return ScanItem(
        id: "leftover:\(candidate.path)",
        label: candidate.key,
        path: candidate.path,
        kind: status?.isDirectory == true ? .directory : .file,
        bytes: size.bytes,
        lastModified: status?.modified,
        group: appKeyOf(candidate.key),
        note: candidate.location.label
    )
}

// Keep every leftover of the same app adjacent; heaviest apps first
private func sortGroupedByApp(_ items: [ScanItem]) -> [ScanItem] {
    var groupBytes: [String: Int] = [:]
    for item in items {
        groupBytes[item.group ?? "", default: 0] += item.bytes
    }
    return items.sorted { a, b in
        let groupA = a.group ?? ""
        let groupB = b.group ?? ""
        if groupA != groupB {
            let bytesA = groupBytes[groupA] ?? 0
            let bytesB = groupBytes[groupB] ?? 0
            if bytesA != bytesB { return bytesA > bytesB }
            return groupA.localizedCompare(groupB) == .orderedAscending
        }
        return a.bytes > b.bytes
    }
}

func scanAppLeftovers() async throws -> [ScanItem] {
    let index = buildIndex(try await listInstalledApps() + [thisApp])
    let library = NSHomeDirectory() + "/Library"

    let candidates = await locations.concurrentMap { findOrphans($0, library: library, index: index) }.flatMap { $0 }
    var items = await candidates.concurrentMap { await toScanItem($0) }.compactMap { $0 }
    joinNamedFoldersToBundles(&items)
    return sortGroupedByApp(items)
}
