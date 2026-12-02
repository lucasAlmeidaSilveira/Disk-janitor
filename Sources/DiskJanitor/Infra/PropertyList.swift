import Foundation

func readPropertyList(_ path: String) -> Any? {
    guard let data = FileManager.default.contents(atPath: path) else { return nil }
    return try? PropertyListSerialization.propertyList(from: data, format: nil)
}

func plistString(_ plist: [String: Any], _ key: String) -> String? {
    nonEmpty(plist[key] as? String)
}

func plistFirstArrayString(_ plist: [String: Any], _ key: String) -> String? {
    nonEmpty((plist[key] as? [Any])?.first as? String)
}

private func nonEmpty(_ value: String?) -> String? {
    guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
    return trimmed
}
