import SwiftUI

struct ProgressOverlay: View {
    let progress: CleanupProgress

    var body: some View {
        let fraction = progress.total > 0 ? Double(progress.currentIndex) / Double(progress.total) : 0

        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enviando para Lixeira").font(.headline)
                        Text(verbatim: "\(progress.currentIndex) de \(progress.total) · \(progress.currentLabel)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                ProgressView(value: fraction)
                    .progressViewStyle(.linear)
                    .animation(.easeOut(duration: 0.2), value: fraction)
                Text(verbatim: "\(formatBytes(progress.freedBytes)) liberado")
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(24)
            .frame(width: 420)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 24, y: 8)
        }
    }
}
