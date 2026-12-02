import AppKit
import SwiftUI

private let automationSettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!

enum EmptyTrashPhase {
    case loading
    case ready(TrashContents)
    case emptying(TrashContents)
    case failed(message: String, needsPermission: Bool)
}

struct EmptyTrashSheet: View {
    @Environment(ScanStore.self) private var store
    @Environment(ToastCenter.self) private var toasts

    @State private var phase = EmptyTrashPhase.loading
    @State private var changedSinceOpened = false

    var body: some View {
        let emptying = if case .emptying = phase { true } else { false }
        EmptyTrashForm(
            phase: phase,
            changedSinceOpened: changedSinceOpened,
            cleaningInProgress: !store.cleaningIds.isEmpty,
            onCancel: { store.emptyTrashOpen = false },
            onRetry: { Task { await load() } },
            onConfirm: { contents in Task { await empty(contents) } }
        )
        .interactiveDismissDisabled(emptying)
        .task { await load() }
    }

    private func load() async {
        phase = .loading
        do {
            phase = .ready(try await store.loadTrash())
        } catch {
            let needsPermission = if case .automationDenied? = error as? TrashBinError { true } else { false }
            phase = .failed(message: error.localizedDescription, needsPermission: needsPermission)
        }
    }

    private func empty(_ contents: TrashContents) async {
        phase = .emptying(contents)
        do {
            let result = try await store.emptyTrash(confirmed: contents)
            store.emptyTrashOpen = false
            let deleted = result.freedBytes > 0 ? formatBytes(result.freedBytes) : formatItemCount(result.successCount)
            toasts.success("Lixeira esvaziada", description: "\(deleted) apagados permanentemente")
        } catch let changed as TrashChangedError {
            changedSinceOpened = true
            phase = .ready(changed.contents)
        } catch {
            store.emptyTrashOpen = false
            toasts.error("Falha ao esvaziar a Lixeira", description: error.localizedDescription)
        }
    }
}

struct EmptyTrashForm: View {
    let phase: EmptyTrashPhase
    let changedSinceOpened: Bool
    let cleaningInProgress: Bool
    let onCancel: () -> Void
    let onRetry: () -> Void
    let onConfirm: (TrashContents) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Esvaziar Lixeira").font(.title3.weight(.semibold))
                Text("Tudo o que está na Lixeira será apagado de vez. Depois disso não dá para restaurar.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            summary
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Inclui tudo o que está na Lixeira, até o que foi apagado fora do Disk Janitor. Quem apaga é o Finder, como em Finder › Esvaziar Lixeira.")
                    if changedSinceOpened {
                        Text("A Lixeira mudou enquanto esta janela estava aberta. Confira os números acima de novo.")
                            .fontWeight(.medium)
                    }
                    if cleaningInProgress {
                        Text("Há uma limpeza em andamento. Espere ela terminar para esvaziar.")
                            .fontWeight(.medium)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.red.opacity(0.4)))

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .disabled(emptyingContents != nil)
                Button(role: .destructive) {
                    if let confirmable { onConfirm(confirmable) }
                } label: {
                    HStack(spacing: 6) {
                        if emptyingContents != nil {
                            ProgressView().controlSize(.mini)
                            Text("Esvaziando")
                        } else {
                            Text("Esvaziar Lixeira")
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(confirmable == nil)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private var emptyingContents: TrashContents? {
        if case .emptying(let contents) = phase { contents } else { nil }
    }

    private var confirmable: TrashContents? {
        guard case .ready(let contents) = phase, contents.itemCount > 0, !cleaningInProgress else { return nil }
        return contents
    }

    @ViewBuilder
    private var summary: some View {
        switch phase {
        case .loading:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Consultando o Finder…").foregroundStyle(.secondary)
            }
        case .ready(let contents) where contents.itemCount == 0:
            Label("A Lixeira está vazia.", systemImage: "trash").foregroundStyle(.secondary)
        case .ready(let contents), .emptying(let contents):
            HStack {
                Label(formatItemCount(contents.itemCount), systemImage: "trash")
                Spacer()
                Text(verbatim: contents.bytes.map { formatBytes($0) } ?? "tamanho indisponível")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
            }
        case .failed(let message, let needsPermission):
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: message).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if needsPermission {
                        Button("Abrir Ajustes de Automação") { NSWorkspace.shared.open(automationSettings) }
                    }
                    Button("Tentar de novo", action: onRetry)
                }
            }
        }
    }
}
