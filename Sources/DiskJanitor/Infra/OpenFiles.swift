import Foundation

typealias OpenFileLookup = @Sendable ([String]) -> String?

private struct OpenFile: Sendable {
    let path: [UInt8]
    let app: String
    // position in lsof's output, which lists processes by pid; the earliest match names the owner
    let order: Int
}

private let cacheTTL: TimeInterval = 5
private let watchedRoots = [NSHomeDirectory(), "/Applications", "/opt/homebrew"].map { Array(($0 + "/").utf8) }
private let slash = UInt8(ascii: "/")

private func appName(_ executable: String) -> String {
    if let match = executable.firstMatch(of: /\/([^\/]+)\.app\//) { return String(match.output.1) }
    return (executable as NSString).lastPathComponent
}

// Our own process tree is left out: the du/mdfind children of a running scan would show up as owners
private func readForeignProcesses() async -> [String: String] {
    let own = String(getpid())
    var apps: [String: String] = [:]
    for line in await tryRun("ps", ["-axo", "pid=,ppid=,comm="])?.stdout.split(separator: "\n") ?? [] {
        guard let match = line.wholeMatch(of: /\s*(\d+)\s+(\d+)\s+(.+)/) else { continue }
        let pid = String(match.output.1)
        if pid == own || match.output.2 == own { continue }
        apps[pid] = appName(String(match.output.3))
    }
    return apps
}

private func readOpenFiles() async -> [OpenFile] {
    async let processes = readForeignProcesses()
    // -n -P -l skip host, port and user lookups, which otherwise take several seconds
    async let listing = tryRun("lsof", ["-w", "-n", "-P", "-l", "-F", "pn"], timeout: 15, maxOutputBytes: 64 * 1024 * 1024)
    let owners = await processes

    var files: [OpenFile] = []
    var app: String?
    for line in (await listing)?.stdout.utf8.split(separator: UInt8(ascii: "\n")) ?? [] {
        guard let field = line.first else { continue }
        if field == UInt8(ascii: "p") {
            app = owners[String(decoding: line.dropFirst(), as: UTF8.self)]
            continue
        }
        guard let app, field == UInt8(ascii: "n"), line.dropFirst().first == slash else { continue }
        let path = Array(line.dropFirst())
        if watchedRoots.contains(where: { path.starts(with: $0) }) {
            files.append(OpenFile(path: path, app: app, order: files.count))
        }
    }
    return files.sorted { $0.path == $1.path ? $0.order < $1.order : $0.path.lexicographicallyPrecedes($1.path) }
}

// Sorted by path, so the files at or under a root form contiguous runs found by binary search
private struct OpenFilesIndex: Sendable {
    let files: [OpenFile]

    func owner(of roots: [String]) -> String? {
        var earliest: OpenFile?
        for root in roots {
            let exact = Array(root.utf8)
            let nested = exact + [slash]
            let matching = run(from: exact) { $0 == exact } + run(from: nested) { $0.starts(with: nested) }
            for file in matching where file.order < earliest?.order ?? .max {
                earliest = file
            }
        }
        return earliest?.app
    }

    private func run(from key: [UInt8], while belongs: ([UInt8]) -> Bool) -> ArraySlice<OpenFile> {
        let start = lowerBound(key)
        var end = start
        while end < files.count, belongs(files[end].path) { end += 1 }
        return files[start..<end]
    }

    private func lowerBound(_ key: [UInt8]) -> Int {
        var low = 0
        var high = files.count
        while low < high {
            let middle = (low + high) / 2
            if files[middle].path.lexicographicallyPrecedes(key) { low = middle + 1 } else { high = middle }
        }
        return low
    }
}

private actor OpenFilesCache {
    private var cached: (at: Date, task: Task<OpenFilesIndex, Never>)?

    func index() async -> OpenFilesIndex {
        if let cached, Date().timeIntervalSince(cached.at) <= cacheTTL {
            return await cached.task.value
        }
        let task = Task { OpenFilesIndex(files: await readOpenFiles()) }
        cached = (Date(), task)
        return await task.value
    }
}

private let openFilesCache = OpenFilesCache()

func findOpenFileOwners() async -> OpenFileLookup {
    let index = await openFilesCache.index()
    return { roots in index.owner(of: roots) }
}
