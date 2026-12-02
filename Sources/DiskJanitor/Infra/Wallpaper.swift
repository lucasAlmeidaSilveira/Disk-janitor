import Foundation

private let indexPlist = "~/Library/Application Support/com.apple.wallpaper/Store/Index.plist"
private let aerialsProvider = "com.apple.wallpaper.choice.aerials"
private let uuidPattern = /[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}/.ignoresCase()

// nil means the active wallpaper could not be determined
private func activeWallpaperIds() -> Set<String>? {
    guard let plist = readPropertyList(expandPath(indexPlist)) else { return nil }

    var texts: [String] = []
    collectTexts(plist, into: &texts)
    let ids = Set(texts.flatMap { text in text.matches(of: uuidPattern).map { String($0.output).uppercased() } })

    if ids.isEmpty && texts.contains(where: { $0.contains(aerialsProvider) }) { return nil }
    return ids
}

// Each choice keeps its asset id in a nested binary plist stored as data, so data is searched as raw text too
private func collectTexts(_ value: Any, into texts: inout [String]) {
    switch value {
    case let string as String:
        texts.append(string)
    case let data as Data:
        texts.append(String(data: data, encoding: .isoLatin1) ?? "")
    case let array as [Any]:
        for element in array { collectTexts(element, into: &texts) }
    case let dictionary as [String: Any]:
        for (key, element) in dictionary {
            texts.append(key)
            collectTexts(element, into: &texts)
        }
    default:
        break
    }
}

func listInactiveWallpapers(_ directory: String) -> [ChildEntry] {
    // unknown active wallpaper: be conservative and preserve everything
    guard let active = activeWallpaperIds() else { return [] }

    return readDirectoryNames(directory).compactMap { name -> ChildEntry? in
        let id = name.count > 4 && name.hasSuffix(".mov") ? String(name.dropLast(4)) : name
        if active.contains(id.uppercased()) { return nil }
        let path = directory + "/" + name
        guard let status = fileStatus(path) else { return nil }
        return ChildEntry(name: name, path: path, bytes: status.allocatedBytes, isDirectory: status.isDirectory)
    }
    .sorted { $0.bytes > $1.bytes }
}
