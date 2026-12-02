import CoreServices
import Foundation

struct TrashContents: Equatable, Sendable {
    let itemCount: Int
    let bytes: Int?
}

enum TrashBinError: LocalizedError {
    case automationDenied
    case unexpectedReply(String)

    var errorDescription: String? {
        switch self {
        case .automationDenied:
            return "O Disk Janitor não tem permissão para controlar o Finder. Ative em Ajustes do Sistema › Privacidade e Segurança › Automação."
        case .unexpectedReply(let reply):
            return "resposta inesperada do Finder: \(reply)"
        }
    }
}

private let finderBundleId = "com.apple.finder"
private let consentErrors = ["(-1743)", "(-1744)"]

// Finder sizes folders lazily and answers "missing value" until it has added the trash up
private let readScript = """
tell application "Finder"
	set itemCount to count items of trash
	set totalSize to missing value
	repeat 40 times
		set totalSize to physical size of trash
		if totalSize is not missing value then exit repeat
		delay 0.25
	end repeat
	return {itemCount, totalSize}
end tell
"""

// A scripted empty still shows Finder's own warning when it is on; the app already asked, so the
// warning is off only while emptying and restored even when emptying fails
private let emptyScript = """
tell application "Finder"
	set warned to warns before emptying of trash
	set warns before emptying of trash to false
	try
		with timeout of 3600 seconds
			empty trash
		end timeout
	on error message number code
		set warns before emptying of trash to warned
		error message number code
	end try
	set warns before emptying of trash to warned
end tell
"""

// Never prompts: a permission dialog should only follow the person asking to empty the trash
func finderAutomationAllowed() async -> Bool {
    let finder = NSAppleEventDescriptor(bundleIdentifier: finderBundleId)
    return AEDeterminePermissionToAutomateTarget(finder.aeDesc, typeWildCard, typeWildCard, false) == noErr
}

func readTrashContents() async throws -> TrashContents {
    // -s s prints numbers as AppleScript source, so the pt-BR decimal comma never reaches the parser
    let reply = try await askFinder(["-s", "s", "-e", readScript], timeout: 60).stdout
    let fields = reply.trimmingCharacters(in: CharacterSet(charactersIn: "{}").union(.whitespacesAndNewlines))
        .components(separatedBy: ", ")
    guard fields.count == 2, let itemCount = Int(fields[0]) else {
        throw TrashBinError.unexpectedReply(reply)
    }
    return TrashContents(itemCount: itemCount, bytes: Double(fields[1]).map { Int($0) })
}

func finderEmptyTrash() async throws {
    _ = try await askFinder(["-e", emptyScript], timeout: 3_700)
}

private func askFinder(_ arguments: [String], timeout: TimeInterval) async throws -> ShellResult {
    do {
        return try await run("osascript", arguments, timeout: timeout)
    } catch let error as ShellError where consentErrors.contains(where: error.stderr.contains) {
        throw TrashBinError.automationDenied
    }
}
