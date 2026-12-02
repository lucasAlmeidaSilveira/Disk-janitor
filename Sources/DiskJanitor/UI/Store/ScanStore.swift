import Foundation
import Observation

enum SidebarSelection: Hashable {
    case overview
    case category(String)
}

@MainActor
@Observable
final class ScanStore {
    let categories = listCategories()
    private(set) var disk: DiskUsage?
    private(set) var diskLoading = false
    private(set) var scans: [String: ScanResult] = [:]
    private(set) var loadingIds: Set<String> = []
    private(set) var cleaningIds: Set<String> = []
    private(set) var cleanupProgress: CleanupProgress?
    private(set) var history: [HistoryEntry] = []
    private(set) var orderedCategories: [CategoryMeta]
    private(set) var trash: TrashContents?
    private(set) var emptyingTrash = false
    var selection: SidebarSelection? = .overview
    var historyOpen = false
    var emptyTrashOpen = false
    var quickLookURL: URL?

    private let toasts: ToastCenter

    init(toasts: ToastCenter) {
        self.toasts = toasts
        orderedCategories = categories
    }

    var anyLoading: Bool { !loadingIds.isEmpty }

    func bootstrap() async {
        history = readHistory()
        async let diskRefresh: Void = refreshDisk()
        async let trashRefresh: Void = refreshTrashSilently()
        _ = await (diskRefresh, trashRefresh)
    }

    func refreshDisk() async {
        diskLoading = true
        defer { diskLoading = false }
        do {
            disk = try await readDiskUsage()
        } catch {
            toasts.error("Falha ao ler o disco", description: error.localizedDescription)
        }
    }

    func refreshHistory() {
        history = readHistory()
    }

    // Only asks Finder once the person has allowed it, so no permission dialog shows up on its own
    func refreshTrashSilently() async {
        guard await finderAutomationAllowed(), let contents = try? await readTrashContents() else { return }
        trash = contents
    }

    func loadTrash() async throws -> TrashContents {
        let contents = try await readTrashContents()
        trash = contents
        return contents
    }

    func emptyTrash(confirmed: TrashContents) async throws -> CleanupResult {
        emptyingTrash = true
        defer { emptyingTrash = false }

        let result: CleanupResult
        do {
            result = try await permanentlyEmptyTrash(confirmed: confirmed)
        } catch let changed as TrashChangedError {
            trash = changed.contents
            throw changed
        }
        refreshHistory()
        async let diskRefresh: Void = refreshDisk()
        async let trashRefresh: Void = refreshTrashSilently()
        _ = await (diskRefresh, trashRefresh)
        return result
    }

    func scan(_ categoryId: String) async {
        loadingIds.insert(categoryId)
        do {
            scans[categoryId] = try await scanCategory(categoryId)
        } catch {
            toasts.error("Falha ao escanear", description: error.localizedDescription)
        }
        loadingIds.remove(categoryId)
        if loadingIds.isEmpty { reorderCategories() }
    }

    func scanAll() async {
        await withTaskGroup(of: Void.self) { group in
            for category in categories {
                group.addTask { await self.scan(category.id) }
            }
        }
    }

    func clean(_ categoryId: String, itemIds: Set<String>) async throws -> CleanupResult {
        cleaningIds.insert(categoryId)
        cleanupProgress = nil
        defer {
            cleaningIds.remove(categoryId)
            cleanupProgress = nil
        }

        let result = try await cleanCategory(CleanupRequest(categoryId: categoryId, itemIds: itemIds)) { progress in
            self.cleanupProgress = progress
        }
        refreshHistory()
        async let diskRefresh: Void = refreshDisk()
        async let rescan: Void = scan(categoryId)
        async let trashRefresh: Void = refreshTrashSilently()
        _ = await (diskRefresh, rescan, trashRefresh)
        return result
    }

    // Heaviest categories first, but only once scans settle so rows don't jump mid-scan
    private func reorderCategories() {
        let position = Dictionary(uniqueKeysWithValues: categories.enumerated().map { ($1.id, $0) })
        orderedCategories = categories.sorted { a, b in
            let bytesA = scans[a.id]?.totalBytes ?? -1
            let bytesB = scans[b.id]?.totalBytes ?? -1
            return bytesA != bytesB ? bytesA > bytesB : position[a.id]! < position[b.id]!
        }
    }
}
