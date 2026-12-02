import Observation

@MainActor
@Observable
final class SelectionStore {
    private(set) var selection: [String: Set<String>] = [:]

    func selected(in categoryId: String) -> Set<String> {
        selection[categoryId] ?? []
    }

    func toggle(_ categoryId: String, _ itemId: String) {
        var current = selected(in: categoryId)
        if current.remove(itemId) == nil { current.insert(itemId) }
        selection[categoryId] = current
    }

    func setMany(_ categoryId: String, _ itemIds: [String], selected: Bool) {
        var current = self.selected(in: categoryId)
        if selected {
            current.formUnion(itemIds)
        } else {
            current.subtract(itemIds)
        }
        selection[categoryId] = current
    }

    func clear(_ categoryId: String) {
        selection[categoryId] = nil
    }

    func selectedCount(_ categoryId: String, in scan: ScanResult?) -> Int {
        guard let ids = selection[categoryId], let scan else { return 0 }
        return scan.items.filter { $0.cleanable && ids.contains($0.id) }.count
    }

    func selectedBytes(in scans: [String: ScanResult]) -> Int {
        selection.reduce(0) { sum, entry in
            let items = scans[entry.key]?.items ?? []
            return sum + items.filter { $0.cleanable && entry.value.contains($0.id) }.reduce(0) { $0 + $1.bytes }
        }
    }
}
