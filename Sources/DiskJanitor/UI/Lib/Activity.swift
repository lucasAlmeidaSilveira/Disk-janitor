import Foundation

private let recentInterval: TimeInterval = 7 * 86_400

func lastActivity(_ item: ScanItem) -> Date? {
    [item.lastUsed, item.lastModified].compactMap { $0 }.max()
}

func isRecentlyActive(_ item: ScanItem) -> Bool {
    guard let time = lastActivity(item) else { return false }
    return Date().timeIntervalSince(time) < recentInterval
}
