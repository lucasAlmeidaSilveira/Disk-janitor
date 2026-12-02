private let maxChildren = 40

func listChildren(_ directory: String) async throws -> ChildrenResult {
    async let subdirectoryBytes = measureSubdirectories(directory)
    let entries = try readDirectory(directory)
    let sizes = await subdirectoryBytes

    let children = entries.map { entry -> ChildEntry in
        let path = directory + "/" + entry.name
        if entry.isDirectory {
            return ChildEntry(name: entry.name, path: path, bytes: sizes[path] ?? 0, isDirectory: true)
        }
        return ChildEntry(name: entry.name, path: path, bytes: linkStatus(path)?.allocatedBytes ?? 0, isDirectory: false)
    }
    .sorted { $0.bytes > $1.bytes }

    let shown = Array(children.prefix(maxChildren))
    return ChildrenResult(entries: shown, hiddenCount: children.count - shown.count)
}

private func measureSubdirectories(_ directory: String) async -> [String: Int] {
    let stdout: String
    do {
        stdout = try await run("du", ["-k", "-d", "1", directory], timeout: 60, maxOutputBytes: 32 * 1024 * 1024).stdout
    } catch let error as ShellError {
        // du exits non-zero when any entry is unreadable but still prints everything it could measure
        stdout = error.stdout
    } catch {
        stdout = ""
    }

    var bytesByPath: [String: Int] = [:]
    for line in stdout.split(separator: "\n") {
        guard let tab = line.firstIndex(of: "\t"), let kib = Int(line[..<tab]) else { continue }
        let path = line[line.index(after: tab)...]
        if !path.isEmpty { bytesByPath[String(path)] = kib * 1024 }
    }
    return bytesByPath
}
