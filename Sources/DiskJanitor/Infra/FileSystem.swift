import Darwin
import Foundation

// Foundation reports logical sizes and hides the directory entry type, while the scans need allocated
// blocks (what a delete actually frees) and must tell a real folder from a symlink pointing to one
struct FileStatus: Sendable {
    let isFile: Bool
    let isDirectory: Bool
    let allocatedBytes: Int
    let modified: Date
}

enum EntryType: Sendable {
    case file, directory, symlink, other
}

struct DirectoryEntry: Sendable {
    let name: String
    let type: EntryType

    var isDirectory: Bool { type == .directory }
    var isFile: Bool { type == .file }
}

struct FileSystemError: LocalizedError {
    let path: String
    let code: Int32

    var errorDescription: String? { "\(String(cString: strerror(code))): \(path)" }
}

func fileStatus(_ path: String) -> FileStatus? {
    var info = stat()
    guard stat(path, &info) == 0 else { return nil }
    return FileStatus(info)
}

func linkStatus(_ path: String) -> FileStatus? {
    var info = stat()
    guard lstat(path, &info) == 0 else { return nil }
    return FileStatus(info)
}

func pathExists(_ path: String) -> Bool {
    access(path, F_OK) == 0
}

func resolveRealPath(_ path: String) throws -> String {
    guard let resolved = realpath(path, nil) else { throw FileSystemError(path: path, code: errno) }
    defer { free(resolved) }
    return String(cString: resolved)
}

func readDirectory(_ path: String) throws -> [DirectoryEntry] {
    guard let directory = opendir(path) else { throw FileSystemError(path: path, code: errno) }
    defer { closedir(directory) }

    var entries: [DirectoryEntry] = []
    while let entry = readdir(directory) {
        let length = Int(entry.pointee.d_namlen)
        let name = withUnsafeBytes(of: entry.pointee.d_name) { raw in
            String(decoding: raw.prefix(length), as: UTF8.self)
        }
        if name == "." || name == ".." { continue }
        entries.append(DirectoryEntry(name: name, type: entryType(Int32(entry.pointee.d_type), path + "/" + name)))
    }
    return entries
}

func readDirectoryNames(_ path: String) -> [String] {
    ((try? readDirectory(path)) ?? []).map(\.name)
}

private func entryType(_ type: Int32, _ path: String) -> EntryType {
    switch type {
    case DT_DIR: return .directory
    case DT_REG: return .file
    case DT_LNK: return .symlink
    case DT_UNKNOWN:
        guard let status = linkStatus(path) else { return .other }
        return status.isDirectory ? .directory : status.isFile ? .file : .other
    default: return .other
    }
}

private extension FileStatus {
    init(_ info: stat) {
        let type = info.st_mode & S_IFMT
        isFile = type == S_IFREG
        isDirectory = type == S_IFDIR
        allocatedBytes = Int(info.st_blocks) * 512
        modified = Date(
            timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec)
                + TimeInterval(info.st_mtimespec.tv_nsec) / 1_000_000_000
        )
    }
}
