import AppKit
import SwiftUI

struct ToastOverlay: View {
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        VStack(spacing: 8) {
            ForEach(toasts.toasts) { toast in
                ToastView(toast: toast) { toasts.dismiss(toast.id) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, 24)
        .animation(.spring(duration: 0.3), value: toasts.toasts)
    }
}

private struct ToastView: View {
    let toast: Toast
    let onClose: () -> Void

    var body: some View {
        let tone = toast.kind.tone
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: toast.kind.symbol).foregroundStyle(tone).font(.system(size: 15))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: toast.title).fontWeight(.semibold)
                if let description = toast.description {
                    Text(verbatim: description)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Fechar")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 380, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .background(tone.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(tone.opacity(0.35)))
        .shadow(color: .black.opacity(0.2), radius: 14, y: 4)
    }
}

private extension Toast.Kind {
    var tone: Color {
        switch self {
        case .success: .green
        case .error: .red
        case .info: .accentColor
        }
    }

    var symbol: String {
        switch self {
        case .success: "checkmark.circle.fill"
        case .error: "xmark.octagon.fill"
        case .info: "info.circle.fill"
        }
    }
}
