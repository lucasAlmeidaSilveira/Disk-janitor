import Foundation

struct DockerState: Sendable {
    let raw: PathSize
    let daemonRunning: Bool
    let reclaimableBytes: Int?
}

func dockerRawPath() -> String {
    NSHomeDirectory() + "/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"
}

func readDockerState() async -> DockerState {
    let raw = await measurePath(dockerRawPath())
    guard let output = await tryRun("docker", ["system", "df", "--format", "{{json .}}"], timeout: 5) else {
        return DockerState(raw: raw, daemonRunning: false, reclaimableBytes: nil)
    }
    return DockerState(raw: raw, daemonRunning: true, reclaimableBytes: parseReclaimable(output.stdout))
}

private func parseReclaimable(_ stdout: String) -> Int {
    stdout.split(separator: "\n").reduce(0) { total, line in
        guard let row = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] else { return total }
        return total + parseHumanSize(row["Reclaimable"] as? String ?? "0B")
    }
}

private let unitMultiplier: [String: Double] = [
    "B": 1,
    "KB": 1e3,
    "MB": 1e6,
    "GB": 1e9,
    "TB": 1e12,
    "KIB": 1024,
    "MIB": 1_048_576,
    "GIB": 1_073_741_824,
    "TIB": 1_099_511_627_776,
]

private func parseHumanSize(_ input: String) -> Int {
    let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let match = trimmed.firstMatch(of: /^([\d.]+)\s*([KMGT]?i?B)/.ignoresCase()),
          let number = Double(match.output.1)
    else { return 0 }
    return Int((number * (unitMultiplier[match.output.2.uppercased()] ?? 1)).rounded())
}

private func parseDockerReclaimed(_ stdout: String) -> Int {
    guard let match = stdout.firstMatch(of: /Total reclaimed space:\s*([\d.]+\s*[KMGT]?i?B)/.ignoresCase()) else { return 0 }
    return parseHumanSize(String(match.output.1))
}

func pruneDocker() async -> Int {
    guard let result = await tryRun("docker", ["system", "prune", "-a", "--volumes", "-f"], timeout: 120) else { return 0 }
    return parseDockerReclaimed(result.stdout)
}
