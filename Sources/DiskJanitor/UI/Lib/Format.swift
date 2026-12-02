import Foundation

private let units = ["B", "KB", "MB", "GB", "TB"]

func formatBytes(_ bytes: Int, fractionDigits: Int = 1) -> String {
    guard bytes > 0 else { return "0 B" }
    let value = Double(bytes)
    let exponent = min(Int((log10(value) / 3).rounded(.down)), units.count - 1)
    let scaled = value / pow(10, Double(exponent * 3))
    let digits = exponent == 0 ? 0 : fractionDigits
    return String(format: "%.\(digits)f %@", scaled, units[exponent])
}

func formatItemCount(_ count: Int) -> String {
    "\(count) \(count == 1 ? "item" : "itens")"
}

func formatPercent(_ value: Int, of total: Int) -> String {
    guard total > 0 else { return "0%" }
    return "\(Int((Double(value) / Double(total) * 100).rounded()))%"
}

func formatPath(_ path: String) -> String {
    path.replacing(/^\/Users\/[^\/]+(?=\/|$)/, with: "~", maxReplacements: 1)
}

private let ptBR = Locale(identifier: "pt_BR")

private let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = ptBR
    formatter.dateStyle = .short
    formatter.timeStyle = .short
    return formatter
}()

func formatDate(_ date: Date?) -> String {
    date.map(dateFormatter.string(from:)) ?? "—"
}

private let relativeFormatter: RelativeDateTimeFormatter = {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = ptBR
    formatter.dateTimeStyle = .named
    return formatter
}()

func formatAge(_ date: Date) -> String {
    let days = Int((Date().timeIntervalSince(date) / 86_400).rounded(.down))
    if days < 30 { return relativeFormatter.localizedString(from: DateComponents(day: -days)) }
    if days < 365 { return relativeFormatter.localizedString(from: DateComponents(month: -(days / 30))) }
    return relativeFormatter.localizedString(from: DateComponents(year: -(days / 365)))
}
