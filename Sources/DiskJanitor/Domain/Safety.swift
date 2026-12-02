import Foundation

private let home = NSHomeDirectory()

private let allowedRoots = [home, "/Applications", "/opt/homebrew"]

func expandPath(_ path: String) -> String {
    path.hasPrefix("~/") ? normalize(home + "/" + path.dropFirst(2)) : normalize(path)
}

// Lexical only, like Node's path.resolve: symlinks are checked separately against the real path
private func normalize(_ path: String) -> String {
    let absolute = path.hasPrefix("/") ? path : FileManager.default.currentDirectoryPath + "/" + path
    var parts: [Substring] = []
    for part in absolute.split(separator: "/") {
        switch part {
        case ".": continue
        case "..": _ = parts.popLast()
        default: parts.append(part)
        }
    }
    return "/" + parts.joined(separator: "/")
}

func isAllowedPath(_ rawPath: String) -> Bool {
    let path = expandPath(rawPath)
    return allowedRoots.contains { path == $0 || path.hasPrefix($0 + "/") }
}

@discardableResult
func assertAllowed(_ rawPath: String) throws -> String {
    let path = expandPath(rawPath)
    guard isAllowedPath(path) else { throw JanitorError("caminho não permitido: \(path)") }
    return path
}

// Resolve symlinks first so a link inside $HOME can't be used to inspect a path outside the whitelist
func resolveAllowed(_ rawPath: String) throws -> String {
    try assertAllowed(resolveRealPath(assertAllowed(rawPath)))
}
