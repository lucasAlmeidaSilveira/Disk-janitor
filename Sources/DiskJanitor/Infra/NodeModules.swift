import Foundation

private let nodeModules = "node_modules"
private let staleAfter: TimeInterval = 14 * 86_400
private let maxDepth = 6

// No projects live here, and walking them is slow and triggers macOS permission prompts
private let skippedHomeDirs: Set<String> = ["Library", "Applications", "Pictures", "Music", "Movies", "Public"]

// git exits with this when there is no repository or no commit to read
private let gitFatalExit: Int32 = 128

// The directory entry type is not "directory" for symlinks, so a node_modules linked from another project is left alone
private func findProjects(_ directory: String, depth: Int) async -> [String] {
    let directories = ((try? readDirectory(directory)) ?? []).filter(\.isDirectory)
    let own = directories.contains { $0.name == nodeModules } ? [directory] : []
    if depth == maxDepth { return own }

    let children = directories.filter { entry in
        entry.name != nodeModules && !entry.name.hasPrefix(".") && (depth > 0 || !skippedHomeDirs.contains(entry.name))
    }
    let nested = await children.concurrentMap { await findProjects(directory + "/" + $0.name, depth: depth + 1) }
    return own + nested.flatMap { $0 }
}

// Only git's own "nothing here" answer becomes nil: a timeout or crash must not make a project look idle
private func git(_ project: String, _ arguments: [String]) async throws -> String? {
    do {
        let output = try await run("git", ["-C", project] + arguments, timeout: 5).stdout
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return output.isEmpty ? nil : output
    } catch let error as ShellError where error.exitCode == gitFatalExit {
        return nil
    }
}

// %cI is strict ISO 8601 with a colon in the offset (2026-11-20T14:03:12-03:00)
private let commitTimestamp = ISO8601DateFormatter()

private func lastCommitDate(_ project: String) async throws -> Date? {
    guard let output = try await git(project, ["log", "-1", "--no-show-signature", "--format=%cI"]) else { return nil }
    return commitTimestamp.date(from: output)
}

private func readStaleProject(home: String, project: String, cutoff: Date) async throws -> ScanItem? {
    let modules = project + "/" + nodeModules
    let repository = try await git(project, ["rev-parse", "--show-toplevel"])
    let commit = repository == nil ? nil : try await lastCommitDate(project)
    guard let installed = fileStatus(modules) else { return nil }

    // the folder's own mtime moves on every install, which covers projects that are not committed often
    let activity = commit.map { max($0, installed.modified) } ?? installed.modified
    if activity > cutoff { return nil }

    let size = await measurePath(modules)
    if size.bytes == 0 { return nil }

    let relative = project == home ? "" : String(project.dropFirst(home.count + 1))
    return ScanItem(
        id: "nm:\(modules)",
        label: relative.isEmpty ? "~" : relative,
        path: modules,
        kind: .directory,
        bytes: size.bytes,
        lastModified: activity,
        // workspace packages of a monorepo are listed together with the repository that holds them
        group: repository
    )
}

func scanStaleNodeModules() async -> [ScanItem] {
    let home = NSHomeDirectory()
    let cutoff = Date().addingTimeInterval(-staleAfter)

    let items = await findProjects(home, depth: 0).concurrentMap { project in
        // activity unknown (git failed): the project is not offered for cleanup
        try? await readStaleProject(home: home, project: project, cutoff: cutoff)
    }
    return items.compactMap { $0 }.sorted { $0.bytes > $1.bytes }
}
