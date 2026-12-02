import SwiftUI

struct CategoryView: View {
    let category: CategoryMeta

    @Environment(ScanStore.self) private var store
    @Environment(SelectionStore.self) private var selection
    @Environment(ToastCenter.self) private var toasts

    @State private var previewOpen = false

    var body: some View {
        let scan = store.scans[category.id]
        let loading = store.loadingIds.contains(category.id)
        let cleaning = store.cleaningIds.contains(category.id)
        let selectedIds = selection.selected(in: category.id)
        let cleanableItems = scan?.items.filter(\.cleanable) ?? []
        let selectedItems = cleanableItems.filter { selectedIds.contains($0.id) }

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header(loading: loading, cleaning: cleaning)

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle")
                    Text(verbatim: category.tier.explanation)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                if let scan, !scan.errors.isEmpty {
                    ScanErrors(errors: scan.errors)
                }

                if let scan {
                    if !scan.items.isEmpty {
                        ItemTable(
                            scan: scan,
                            selected: selectedIds,
                            onToggle: { selection.toggle(category.id, $0) },
                            onSetMany: { selection.setMany(category.id, $0, selected: $1) }
                        )
                    } else if scan.errors.isEmpty {
                        Text("Nada encontrado nesta categoria.").foregroundStyle(.secondary).dashedCard()
                    }
                } else {
                    VStack(spacing: 14) {
                        Text("Ainda não escaneado.").foregroundStyle(.secondary)
                        Button {
                            Task { await store.scan(category.id) }
                        } label: {
                            HStack(spacing: 6) {
                                if loading {
                                    ProgressView().controlSize(.mini)
                                    Text("Escaneando")
                                } else {
                                    Text("Escanear agora")
                                }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(loading)
                    }
                    .dashedCard()
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .padding(.bottom, 16)
            .frame(maxWidth: 1080, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if scan != nil && !cleanableItems.isEmpty {
                CleanupBar(
                    selectedCount: selectedItems.count,
                    selectedBytes: selectedItems.reduce(0) { $0 + $1.bytes },
                    cleaning: cleaning,
                    onClear: { selection.clear(category.id) },
                    onPreview: { previewOpen = true }
                )
            }
        }
        .sheet(isPresented: $previewOpen) {
            PreviewSheet(
                items: selectedItems,
                tier: category.tier,
                onCancel: { previewOpen = false },
                onConfirm: { clean(selectedItems) }
            )
        }
    }

    private func header(loading: Bool, cleaning: Bool) -> some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(verbatim: category.label).font(.title2.weight(.semibold)).lineLimit(1)
                    SafetyBadge(tier: category.tier)
                }
                Text(verbatim: category.description)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button {
                Task { await store.scan(category.id) }
            } label: {
                HStack(spacing: 6) {
                    if loading {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text("Reescanear")
                }
            }
            .disabled(loading || cleaning)
        }
    }

    private func clean(_ items: [ScanItem]) {
        previewOpen = false
        let ids = Set(items.map(\.id))
        if ids.isEmpty { return }
        Task {
            do {
                let result = try await store.clean(category.id, itemIds: ids)
                selection.clear(category.id)
                let failures = result.failed.isEmpty ? "" : " · \(result.failed.count) falharam"
                toasts.success(
                    "Liberado \(formatBytes(result.freedBytes))",
                    description: "\(result.successCount) de \(ids.count) itens enviados para a Lixeira\(failures)"
                )
            } catch {
                toasts.error("Falha ao limpar", description: error.localizedDescription)
            }
        }
    }
}

private struct ScanErrors: View {
    let errors: [ScanIssue]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("O scan não conseguiu ler tudo — a lista abaixo pode estar incompleta.").fontWeight(.medium)
                ForEach(errors, id: \.path) { error in
                    let path = Text(verbatim: formatPath(error.path)).font(.system(size: 11, design: .monospaced))
                    // one Text, so a long path wraps with the message instead of widening the window
                    Text("\(path) · \(error.message)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.callout)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.orange.opacity(0.4)))
    }
}
