import AppKit
import SwiftUI

// An overlay rather than an inspector: a hidden inspector still adds its width to the window's minimum
struct HistoryDrawer: View {
    @Environment(ScanStore.self) private var store

    var body: some View {
        ZStack(alignment: .trailing) {
            if store.historyOpen {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { store.historyOpen = false }
                    .transition(.opacity)

                HistoryPanel()
                    .frame(width: 380)
                    .frame(maxHeight: .infinity)
                    .background(Color(nsColor: .windowBackgroundColor))
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Color(nsColor: .separatorColor)).frame(width: 1)
                    }
                    .shadow(color: .black.opacity(0.3), radius: 24)
                    .ignoresSafeArea()
                    .transition(.move(edge: .trailing))
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.historyOpen)
    }
}

private struct HistoryPanel: View {
    @Environment(ScanStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Histórico de limpezas", systemImage: "clock").font(.headline)
                Spacer()
                IconButton(systemImage: "xmark", help: "Fechar") { store.historyOpen = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.leading, 20)
            .padding(.trailing, 12)
            .padding(.top, 14)
            .padding(.bottom, 12)
            Divider()

            if store.history.isEmpty {
                Text("Nenhuma limpeza realizada ainda.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(store.history) { entry in
                            HistoryRow(entry: entry)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry

    @State private var hovered = false

    var body: some View {
        let failures = entry.failedCount > 0 ? " · \(entry.failedCount) falhou" : ""
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: entry.categoryLabel).fontWeight(.medium).lineLimit(1)
                Spacer()
                Text(verbatim: formatBytes(entry.freedBytes))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.green)
            }
            Text(verbatim: "\(formatDate(entry.finishedAt)) · \(entry.successCount) item\(entry.successCount == 1 ? "" : "ns")\(failures)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(hovered ? Color.primary.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onHover { hovered = $0 }
    }
}
