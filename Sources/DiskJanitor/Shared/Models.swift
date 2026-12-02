import Foundation

enum SafetyTier: String, CaseIterable, Sendable {
    case safe, caution, review
}

struct DiskUsage: Sendable {
    let totalBytes: Int
    let usedBytes: Int
    let freeBytes: Int
    let mountedOn: String
}

struct CategoryMeta: Identifiable, Sendable {
    let id: String
    let label: String
    let description: String
    let tier: SafetyTier
    let icon: String
}

enum ItemKind: String, Sendable {
    case file, directory, command
}

struct ChildEntry: Hashable, Sendable {
    let name: String
    let path: String
    let bytes: Int
    let isDirectory: Bool
}

struct ScanItem: Identifiable, Sendable {
    let id: String
    var label: String
    var path: String
    var kind: ItemKind
    var bytes: Int
    var lastModified: Date?
    var lastUsed: Date?
    var group: String?
    var targets: [ChildEntry]?
    var note: String?
    var runningApp: String?
    var cleanable = true
}

struct ScanIssue: Sendable {
    let path: String
    let message: String
}

struct ScanResult: Sendable {
    let categoryId: String
    let scannedAt: Date
    let totalBytes: Int
    let items: [ScanItem]
    let hiddenCount: Int
    let errors: [ScanIssue]
}

struct ChildrenResult: Sendable {
    let entries: [ChildEntry]
    let hiddenCount: Int
}

struct CleanupFailure: Sendable {
    let itemId: String
    let path: String
    let message: String
}

struct CleanupResult: Sendable {
    let categoryId: String
    let startedAt: Date
    let finishedAt: Date
    let freedBytes: Int
    let successCount: Int
    let failed: [CleanupFailure]
}

struct CleanupProgress: Equatable, Sendable {
    let categoryId: String
    let currentIndex: Int
    let total: Int
    let currentLabel: String
    let freedBytes: Int
}

struct HistoryEntry: Codable, Identifiable, Sendable {
    let id: String
    let categoryId: String
    let categoryLabel: String
    let startedAt: Date
    let finishedAt: Date
    let freedBytes: Int
    let successCount: Int
    let failedCount: Int
}

struct JanitorError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}
