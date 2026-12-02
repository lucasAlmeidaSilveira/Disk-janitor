import AppKit
import SwiftUI

struct InspectButtons: View {
    let path: String
    let quickLook: Bool

    @Environment(ScanStore.self) private var store
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        HStack(spacing: 2) {
            if quickLook {
                IconButton(systemImage: "eye", help: "Pré-visualizar (Quick Look)") {
                    open { store.quickLookURL = $0 }
                }
            }
            IconButton(systemImage: "folder", help: "Mostrar no Finder") {
                open { NSWorkspace.shared.activateFileViewerSelecting([$0]) }
            }
        }
    }

    private func open(_ action: (URL) -> Void) {
        do {
            action(URL(fileURLWithPath: try resolveAllowed(path)))
        } catch {
            toasts.error("Não foi possível abrir", description: error.localizedDescription)
        }
    }
}

struct IconButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(help)
        .accessibilityLabel(help)
    }
}
