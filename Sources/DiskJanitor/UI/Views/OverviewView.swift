import SwiftUI

struct OverviewView: View {
    @Environment(ScanStore.self) private var store
    @Environment(SelectionStore.self) private var selection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Visão geral").font(.title2.weight(.semibold))
                        Text("Diagnóstico e limpeza do disco, por categorias.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Task {
                            async let diskRefresh: Void = store.refreshDisk()
                            async let trashRefresh: Void = store.refreshTrashSilently()
                            _ = await (diskRefresh, trashRefresh)
                        }
                    } label: {
                        Label("Atualizar disco", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.diskLoading)
                }

                DiskGauge(
                    disk: store.disk,
                    loading: store.diskLoading,
                    selectedBytes: selection.selectedBytes(in: store.scans)
                )

                TrashCard()

                if store.scans.isEmpty {
                    VStack(spacing: 4) {
                        Text("Nenhuma categoria escaneada ainda").fontWeight(.medium)
                        Text("O scan só mede. Nada vai para a Lixeira sem você revisar e confirmar.")
                            .foregroundStyle(.secondary)
                        ScanAllButton().padding(.top, 12)
                    }
                    .multilineTextAlignment(.center)
                    .dashedCard()
                } else {
                    PotentialBar(categories: store.categories, scans: store.scans)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Níveis de risco das categorias").font(.callout).foregroundStyle(.secondary)
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        ForEach(SafetyTier.allCases, id: \.self) { tier in
                            GridRow {
                                SafetyBadge(tier: tier).frame(width: 84, alignment: .leading)
                                Text(verbatim: tier.explanation).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .card()
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(maxWidth: 1080, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct TrashCard: View {
    @Environment(ScanStore.self) private var store

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .font(.system(size: 18))
                .foregroundStyle(.secondary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(.quaternary))
            VStack(alignment: .leading, spacing: 2) {
                Text("Lixeira").font(.callout.weight(.medium))
                Text("O que vai para a Lixeira continua ocupando espaço até ela ser esvaziada.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 16)
            if let trash = store.trash {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: trash.bytes.map { formatBytes($0) } ?? "—")
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    Text(verbatim: formatItemCount(trash.itemCount)).font(.caption).foregroundStyle(.secondary)
                }
            }
            Button("Esvaziar Lixeira…") { store.emptyTrashOpen = true }
                .disabled(store.emptyingTrash || store.trash?.itemCount == 0)
        }
        .card()
    }
}

private struct ScanAllButton: View {
    @Environment(ScanStore.self) private var store

    var body: some View {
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
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(store.anyLoading)
    }
}
