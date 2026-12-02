import Foundation

private let maxEntriesReturned = 50

// Same folder the Electron build used, so earlier cleanups stay in the history
private let historyDirectory = URL(fileURLWithPath: NSHomeDirectory())
    .appendingPathComponent("Library/Application Support/disk-janitor", isDirectory: true)
private let historyFile = historyDirectory.appendingPathComponent("history.jsonl")

// Matches JavaScript's toISOString(), the format of the entries the Electron build wrote
private let preciseTimestamp: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}()

private let plainTimestamp = ISO8601DateFormatter()

private let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .custom { date, encoder in
        var container = encoder.singleValueContainer()
        try container.encode(preciseTimestamp.string(from: date))
    }
    return encoder
}()

private let decoder: JSONDecoder = {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let date = preciseTimestamp.date(from: text) ?? plainTimestamp.date(from: text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "data inválida: \(text)")
        }
        return date
    }
    return decoder
}()

func appendHistory(_ result: CleanupResult, categoryLabel: String) throws {
    let entry = HistoryEntry(
        id: UUID().uuidString.lowercased(),
        categoryId: result.categoryId,
        categoryLabel: categoryLabel,
        startedAt: result.startedAt,
        finishedAt: result.finishedAt,
        freedBytes: result.freedBytes,
        successCount: result.successCount,
        failedCount: result.failed.count
    )
    var line = try encoder.encode(entry)
    line.append(UInt8(ascii: "\n"))

    try FileManager.default.createDirectory(at: historyDirectory, withIntermediateDirectories: true)
    guard let handle = try? FileHandle(forWritingTo: historyFile) else {
        try line.write(to: historyFile)
        return
    }
    defer { try? handle.close() }
    try handle.seekToEnd()
    try handle.write(contentsOf: line)
}

func readHistory() -> [HistoryEntry] {
    guard let raw = try? String(contentsOf: historyFile, encoding: .utf8) else { return [] }
    let entries = raw.split(separator: "\n").compactMap { line in
        // a malformed line is skipped instead of hiding the whole history
        try? decoder.decode(HistoryEntry.self, from: Data(line.utf8))
    }
    return Array(entries.reversed().prefix(maxEntriesReturned))
}
