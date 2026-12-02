struct PathSize: Sendable {
    let path: String
    let bytes: Int
    let exists: Bool
}

func measurePath(_ path: String) async -> PathSize {
    guard let status = fileStatus(path) else { return PathSize(path: path, bytes: 0, exists: false) }
    if status.isFile { return PathSize(path: path, bytes: status.allocatedBytes, exists: true) }

    guard let result = await tryRun("du", ["-sk", path], timeout: 60) else {
        return PathSize(path: path, bytes: 0, exists: true)
    }
    let kib = result.stdout.split(whereSeparator: \.isWhitespace).first.flatMap { Int($0) } ?? 0
    return PathSize(path: path, bytes: kib * 1024, exists: true)
}
