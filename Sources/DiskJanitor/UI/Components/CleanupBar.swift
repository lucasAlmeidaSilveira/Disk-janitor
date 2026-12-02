import AppKit
import SwiftUI

struct CleanupBar: View {
    let selectedCount: Int
    let selectedBytes: Int
    let cleaning: Bool
    let onClear: () -> Void
    let onPreview: () -> Void

    var body: some View {
        let disabled = selectedCount == 0

        HStack {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: disabled ? "Nenhum item selecionado" : "\(selectedCount) selecionado\(selectedCount == 1 ? "" : "s")")
                    .foregroundStyle(.secondary)
                if !disabled {
                    Text(verbatim: formatBytes(selectedBytes)).font(.system(size: 15, weight: .semibold, design: .monospaced))
                }
            }
            Spacer()
            Button("Limpar seleção", action: onClear)
                .buttonStyle(.borderless)
                .disabled(disabled || cleaning)
            Button(action: onPreview) {
                HStack(spacing: 6) {
                    if cleaning {
                        ProgressView().controlSize(.mini)
                        Text("Limpando")
                    } else {
                        Image(systemName: "trash")
                        Text("Enviar para Lixeira")
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(disabled || cleaning)
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor)))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .frame(maxWidth: 1024)
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
