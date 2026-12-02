// The iPhone's WhatsApp backup lands in this iCloud Drive container and gets downloaded to the Mac
let whatsappContainerDir = "~/Library/Mobile Documents/57T9237FN3~net~whatsapp~WhatsApp"
private let accountsDir = "Accounts"
private let backupDir = "backup"

private struct LocalCopy: Sendable {
    let path: String
    let bytes: Int
}

struct WhatsAppBackup: Sendable {
    let account: String
    let path: String
    let bytes: Int
}

// An evicted file stays listed but holds no blocks, so only files with blocks are local copies
private func listLocalCopies(_ directory: String) -> [LocalCopy] {
    readDirectoryNames(directory).compactMap { name in
        let path = directory + "/" + name
        guard let status = fileStatus(path), status.isFile, status.allocatedBytes > 0 else { return nil }
        return LocalCopy(path: path, bytes: status.allocatedBytes)
    }
}

func listWhatsAppBackups() -> [WhatsAppBackup] {
    let root = expandPath(whatsappContainerDir) + "/" + accountsDir
    let accounts = (try? readDirectory(root)) ?? []
    return accounts.filter(\.isDirectory).compactMap { account in
        let path = root + "/" + account.name + "/" + backupDir
        let bytes = listLocalCopies(path).reduce(0) { $0 + $1.bytes }
        return bytes > 0 ? WhatsAppBackup(account: account.name, path: path, bytes: bytes) : nil
    }
}

// Eviction drops the downloaded bytes and keeps the file in iCloud; nothing is deleted
func evictWhatsAppBackup(_ directory: String) async throws -> Int {
    let container = try resolveRealPath(expandPath(whatsappContainerDir))
    let backup = try resolveRealPath(assertAllowed(directory))
    guard backup.hasPrefix(container + "/") else { throw JanitorError("não é uma pasta de backup do WhatsApp: \(backup)") }

    var freed = 0
    var failure: Error?
    for copy in listLocalCopies(backup) {
        do {
            _ = try await run("brctl", ["evict", copy.path], timeout: 60)
            freed += copy.bytes
        } catch {
            failure = error
        }
    }
    // a partial eviction still counts; reporting success when nothing was released would hide the error
    if freed == 0, let failure { throw failure }
    return freed
}
