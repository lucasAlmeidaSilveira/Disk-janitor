import SwiftUI

struct SidebarView: View {
    @Environment(ScanStore.self) private var store
    @Environment(SelectionStore.self) private var selection

    var body: some View {
        @Bindable var store = store
        let maxBytes = store.categories.map { store.scans[$0.id]?.totalBytes ?? 0 }.max() ?? 0

        List(selection: $store.selection) {
            OverviewRow(disk: store.disk, selectedBytes: selection.selectedBytes(in: store.scans))
                .tag(SidebarSelection.overview)

            Section("Categorias") {
                ForEach(store.orderedCategories) { category in
                    let scan = store.scans[category.id]
                    CategoryRow(
                        category: category,
                        scan: scan,
                        loading: store.loadingIds.contains(category.id),
                        maxBytes: maxBytes,
                        selectedCount: selection.selectedCount(category.id, in: scan)
                    )
                    .tag(SidebarSelection.category(category.id))
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider()
                HStack(spacing: 8) {
                    Button {
                        Task { await store.scanAll() }
                    } label: {
                        HStack(spacing: 6) {
                            if store.anyLoading {
                                ProgressView().controlSize(.mini)
                                Text("Escaneando")
                            } else {
                                Image(systemName: "sparkles")
                                Text("Escanear tudo")
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .controlSize(.large)
                    .disabled(store.anyLoading)

                    Button {
                        store.historyOpen.toggle()
                    } label: {
                        Image(systemName: "clock")
                    }
                    .controlSize(.large)
                    .help("Histórico de limpezas")
                    .accessibilityLabel("Histórico de limpezas")
                }
                .padding(12)
            }
        }
    }
}

private struct OverviewRow: View {
    let disk: DiskUsage?
    let selectedBytes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Visão geral").fontWeight(.medium).foregroundStyle(.primary)
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: disk.map { formatBytes($0.freeBytes) } ?? "—")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                    Text("livres").font(.caption).foregroundStyle(.secondary)
                }
            }
            DiskBar(disk: disk, selectedBytes: selectedBytes).frame(height: 6)
            if selectedBytes > 0 {
                Text(verbatim: "+\(formatBytes(selectedBytes)) ao limpar a seleção")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 6)
    }
}
