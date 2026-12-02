private let dataVolume = "/System/Volumes/Data"
private let kib = 1024

// df reports what the Data volume itself uses; statfs would count every volume sharing the APFS container
func readDiskUsage() async throws -> DiskUsage {
    let stdout = try await run("df", ["-k", dataVolume]).stdout
    guard let line = stdout.split(separator: "\n").last else { throw JanitorError("df não retornou dados") }

    let columns = line.split(whereSeparator: \.isWhitespace)
    guard columns.count >= 4, let blocks = Int(columns[1]), let used = Int(columns[2]), let available = Int(columns[3]) else {
        throw JanitorError("saída inesperada do df: \(line)")
    }
    return DiskUsage(
        totalBytes: blocks * kib,
        usedBytes: used * kib,
        freeBytes: available * kib,
        mountedOn: dataVolume
    )
}
