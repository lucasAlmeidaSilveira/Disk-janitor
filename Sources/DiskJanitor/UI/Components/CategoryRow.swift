import SwiftUI

// SF Symbols for the icon keys categories declare in Domain/Categories.swift
private let icons = [
    "globe": "globe",
    "terminal": "terminal",
    "container": "shippingbox",
    "image": "photo",
    "layers": "square.3.layers.3d",
    "download": "arrow.down.circle",
    "app": "macwindow",
    "file": "doc.text.magnifyingglass",
    "ghost": "app.dashed",
    "bug": "ladybug",
    "server": "server.rack",
    "cloud": "icloud",
    "package": "cube",
]

struct CategoryRow: View {
    let category: CategoryMeta
    let scan: ScanResult?
    let loading: Bool
    let maxBytes: Int
    let selectedCount: Int

    var body: some View {
        let bytes = scan?.totalBytes ?? 0
        let fraction = bytes > 0 && maxBytes > 0 ? max(0.02, Double(bytes) / Double(maxBytes)) : 0

        HStack(spacing: 10) {
            Image(systemName: icons[category.icon] ?? "globe")
                .frame(width: 18)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(verbatim: category.label)
                        .lineLimit(1)
                        .foregroundStyle(scan != nil && bytes == 0 ? .secondary : .primary)
                    Spacer(minLength: 4)
                    if let scan, !scan.errors.isEmpty {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                            .help("Scan incompleto")
                    }
                    if selectedCount > 0 {
                        Text(verbatim: "\(selectedCount)")
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .padding(.horizontal, 6)
                            .foregroundStyle(Color.accentColor)
                            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                            .help("\(selectedCount) \(selectedCount == 1 ? "item selecionado" : "itens selecionados") para limpeza")
                    }
                    if loading {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text(verbatim: scan == nil ? "—" : formatBytes(bytes))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(bytes == 0 ? .secondary : .primary)
                    }
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary)
                        Capsule().fill(category.tier.color).frame(width: geometry.size.width * fraction)
                    }
                }
                .frame(height: 2)
                .animation(.easeOut(duration: 0.5), value: fraction)
            }
        }
        .padding(.vertical, 4)
        .help("\(category.label)\n\(category.description)")
    }
}
