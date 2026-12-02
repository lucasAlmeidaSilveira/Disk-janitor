import SwiftUI

struct DiskBar: View {
    let disk: DiskUsage?
    var selectedBytes = 0

    var body: some View {
        let used = disk.map { min(1, Double($0.usedBytes) / Double($0.totalBytes)) } ?? 0
        let selected = disk.map { min(used, Double(selectedBytes) / Double($0.totalBytes)) } ?? 0
        let tone: Color = used > 0.85 ? .red : used > 0.7 ? .orange : .green

        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(tone.opacity(0.35))
                    .frame(width: geometry.size.width * used)
                    .help("Espaço ocupado pelos itens selecionados para limpeza")
                if selected > 0 {
                    Rectangle().fill(tone).frame(width: geometry.size.width * (used - selected))
                } else {
                    Capsule().fill(tone).frame(width: geometry.size.width * used)
                }
            }
            .clipShape(Capsule())
        }
        .animation(.easeOut(duration: 0.5), value: used)
        .animation(.easeOut(duration: 0.5), value: selected)
    }
}

struct DiskGauge: View {
    let disk: DiskUsage?
    let loading: Bool
    let selectedBytes: Int

    var body: some View {
        VStack(spacing: 22) {
            HStack(alignment: .top) {
                HStack(spacing: 12) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(.quaternary))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Volume principal").font(.callout.weight(.medium)).foregroundStyle(.secondary)
                        Text(verbatim: disk?.mountedOn ?? "—").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: disk.map { formatBytes($0.freeBytes) } ?? (loading ? "..." : "—"))
                        .font(.system(size: 24, weight: .semibold, design: .monospaced))
                    Text("livres").font(.caption).foregroundStyle(.secondary)
                    if let disk, selectedBytes > 0 {
                        HStack(spacing: 4) {
                            Text(verbatim: formatBytes(disk.freeBytes + selectedBytes)).monospaced()
                            Text("após limpar a seleção")
                        }
                        .font(.caption)
                        .foregroundStyle(.green)
                        .padding(.top, 4)
                    }
                }
            }

            VStack(spacing: 10) {
                DiskBar(disk: disk, selectedBytes: selectedBytes).frame(height: 12)
                HStack {
                    HStack(spacing: 4) {
                        Text(verbatim: disk.map { formatBytes($0.usedBytes) } ?? "—").monospaced().foregroundStyle(.primary)
                        Text(verbatim: disk.map { "usados · \(formatPercent($0.usedBytes, of: $0.totalBytes))" } ?? "usados")
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text("de")
                        Text(verbatim: disk.map { formatBytes($0.totalBytes) } ?? "—").monospaced().foregroundStyle(.primary)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .card(padding: EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24), cornerRadius: 16)
    }
}
