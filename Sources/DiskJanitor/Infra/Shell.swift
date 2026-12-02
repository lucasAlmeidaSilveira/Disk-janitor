import Foundation

struct ShellResult: Sendable {
    let stdout: String
    let stderr: String
}

struct ShellError: LocalizedError {
    enum Reason: Sendable {
        case notFound
        case launchFailed(String)
        case exited(Int32)
        case timedOut
        case outputTooLarge
    }

    let command: String
    let reason: Reason
    let stdout: String
    let stderr: String

    var exitCode: Int32? {
        if case .exited(let code) = reason { return code }
        return nil
    }

    var errorDescription: String? {
        switch reason {
        case .notFound:
            return "\(command): comando não encontrado"
        case .launchFailed(let message):
            return "\(command): \(message)"
        case .exited(let code):
            let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return detail.isEmpty ? "\(command) saiu com código \(code)" : "\(command): \(detail)"
        case .timedOut:
            return "\(command) demorou demais para responder"
        case .outputTooLarge:
            return "\(command) produziu saída grande demais"
        }
    }
}

// System tools come first. An app opened from Finder gets a minimal PATH, so Homebrew and Docker are listed explicitly
private let searchPath = [
    "/usr/bin", "/bin", "/usr/sbin", "/sbin",
    "/opt/homebrew/bin", "/usr/local/bin",
    NSHomeDirectory() + "/.docker/bin",
    "/Applications/Docker.app/Contents/Resources/bin",
]

private let childEnvironment: [String: String] = {
    var environment = ProcessInfo.processInfo.environment
    environment["PATH"] = searchPath.joined(separator: ":")
    // lsof escapes non-ASCII bytes in file names under the C locale, which breaks path matching
    environment["LC_CTYPE"] = "UTF-8"
    return environment
}()

private func locate(_ command: String) -> String? {
    if command.contains("/") { return command }
    return searchPath.lazy
        .map { $0 + "/" + command }
        .first { FileManager.default.isExecutableFile(atPath: $0) }
}

private actor ProcessGate {
    private var available: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        available = limit
    }

    func acquire() async {
        if available > 0 {
            available -= 1
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty {
            available += 1
        } else {
            waiters.removeFirst().resume()
        }
    }
}

// "Escanear tudo" starts hundreds of du/git children at once; a GUI app's 256 file descriptor limit can't hold all their pipes
private let gate = ProcessGate(limit: max(8, ProcessInfo.processInfo.activeProcessorCount * 2))

func run(
    _ command: String,
    _ arguments: [String],
    timeout: TimeInterval = 30,
    maxOutputBytes: Int = 8 * 1024 * 1024
) async throws -> ShellResult {
    guard let executable = locate(command) else {
        throw ShellError(command: command, reason: .notFound, stdout: "", stderr: "")
    }
    await gate.acquire()
    do {
        let result = try await Execution(
            command: command,
            executable: executable,
            arguments: arguments,
            maxOutputBytes: maxOutputBytes
        ).start(timeout: timeout)
        await gate.release()
        return result
    } catch {
        await gate.release()
        throw error
    }
}

func tryRun(
    _ command: String,
    _ arguments: [String],
    timeout: TimeInterval = 30,
    maxOutputBytes: Int = 8 * 1024 * 1024
) async -> ShellResult? {
    try? await run(command, arguments, timeout: timeout, maxOutputBytes: maxOutputBytes)
}

private final class Execution: @unchecked Sendable {
    private enum Stream { case stdout, stderr }

    private let command: String
    private let process = Process()
    private let maxOutputBytes: Int
    private let lock = NSLock()
    private var stdout = Data()
    private var stderr = Data()
    private var openStreams = 2
    private var exited = false
    private var timedOut = false
    private var overflowed = false
    private var continuation: CheckedContinuation<ShellResult, Error>?

    init(command: String, executable: String, arguments: [String], maxOutputBytes: Int) {
        self.command = command
        self.maxOutputBytes = maxOutputBytes
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = childEnvironment
        process.standardInput = FileHandle.nullDevice
    }

    func start(timeout: TimeInterval) async throws -> ShellResult {
        try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            self.continuation = continuation
            lock.unlock()

            let output = Pipe()
            let errors = Pipe()
            process.standardOutput = output
            process.standardError = errors
            output.fileHandleForReading.readabilityHandler = { [self] in receive($0, .stdout) }
            errors.fileHandleForReading.readabilityHandler = { [self] in receive($0, .stderr) }
            process.terminationHandler = { [self] _ in markExited() }

            do {
                try process.run()
            } catch {
                output.fileHandleForReading.readabilityHandler = nil
                errors.fileHandleForReading.readabilityHandler = nil
                resume(.failure(ShellError(
                    command: command,
                    reason: .launchFailed(error.localizedDescription),
                    stdout: "",
                    stderr: ""
                )))
                return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [self] in expire() }
        }
    }

    private func receive(_ handle: FileHandle, _ stream: Stream) {
        let chunk = handle.availableData
        var shouldTerminate = false
        lock.lock()
        if chunk.isEmpty {
            handle.readabilityHandler = nil
            openStreams -= 1
        } else if stream == .stdout {
            stdout.append(chunk)
            if stdout.count > maxOutputBytes && !overflowed {
                overflowed = true
                shouldTerminate = true
            }
        } else {
            stderr.append(chunk)
        }
        lock.unlock()
        if shouldTerminate { process.terminate() }
        finishIfDone()
    }

    private func markExited() {
        process.terminationHandler = nil
        lock.lock()
        exited = true
        lock.unlock()
        finishIfDone()
    }

    private func expire() {
        lock.lock()
        let running = !exited
        if running { timedOut = true }
        lock.unlock()
        guard running else { return }
        process.terminate()
        // a grandchild can keep the pipes open after the child dies; don't wait on them forever
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { [self] in
            lock.lock()
            let result = continuation == nil ? nil : outcome()
            lock.unlock()
            if let result { resume(result) }
        }
    }

    private func finishIfDone() {
        lock.lock()
        let result = exited && openStreams == 0 && continuation != nil ? outcome() : nil
        lock.unlock()
        if let result { resume(result) }
    }

    private func resume(_ result: Result<ShellResult, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }

    private func outcome() -> Result<ShellResult, Error> {
        let out = String(decoding: stdout, as: UTF8.self)
        let err = String(decoding: stderr, as: UTF8.self)
        let fail = { (reason: ShellError.Reason) -> Result<ShellResult, Error> in
            .failure(ShellError(command: self.command, reason: reason, stdout: out, stderr: err))
        }
        if timedOut { return fail(.timedOut) }
        if overflowed { return fail(.outputTooLarge) }
        if process.terminationReason == .uncaughtSignal || process.terminationStatus != 0 {
            return fail(.exited(process.terminationStatus))
        }
        return .success(ShellResult(stdout: out, stderr: err))
    }
}
