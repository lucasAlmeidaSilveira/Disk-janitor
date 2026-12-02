import CoreServices
import Foundation

func readLastUsedDate(_ path: String) -> Date? {
    guard let item = MDItemCreateWithURL(kCFAllocatorDefault, URL(fileURLWithPath: path) as CFURL) else { return nil }
    return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
}

func spotlightFind(_ query: String, onlyIn directory: String? = nil) async -> [String]? {
    let scope = directory.map { ["-onlyin", $0] } ?? []
    guard let result = await tryRun("mdfind", scope + [query], timeout: 30) else { return nil }
    return result.stdout.split(separator: "\n").map(String.init)
}
