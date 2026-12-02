import AppKit
import SwiftUI

private let reviewWarning = "Envolve arquivos pessoais ou apps. Confira cada linha antes de confirmar."
private let maxTargetNames = 4

private func describeTargets(_ item: ScanItem) -> String? {
    guard let targets = item.targets else { return nil }
    let names = targets.prefix(maxTargetNames).map(\.name)
    let rest = targets.count - names.count
    return "Remove só: \(names.joined(separator: ", "))\(rest > 0 ? " e mais \(rest)" : "")"
}

struct PreviewSheet: View {
    let items: [ScanItem]
    let tier: SafetyTier
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        let total = items.reduce(0) { $0 + $1.bytes }
        let runningApps = items.compactMap(\.runningApp).reduce(into: [String]()) { apps, app in
            if !apps.contains(app) { apps.append(app) }
        }
        let recentCount = items.filter { $0.runningApp == nil && isRecentlyActive($0) }.count
        let runsCommands = items.contains { $0.kind == .command }
        let countLabel = "\(items.count) \(items.count == 1 ? "item" : "itens")"

        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Confirmar limpeza").font(.title3.weight(.semibold))
                Text("Os itens abaixo serão enviados para a Lixeira. Você pode restaurar de lá enquanto ela não for esvaziada.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if tier == .review || runsCommands || recentCount > 0 || !runningApps.isEmpty {
                let tone: Color = tier == .review || runsCommands ? .red : .orange
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(tone)
                    VStack(alignment: .leading, spacing: 4) {
                        if tier == .review {
                            Text(verbatim: reviewWarning)
                        }
                        if runsCommands {
                            Text("Os comandos ($) apagam de vez: o que eles removem não passa pela Lixeira e não pode ser restaurado.")
                        }
                        if !runningApps.isEmpty {
                            Text(verbatim: "\(runningApps.count == 1 ? "App aberto" : "Apps abertos") usando estes itens: \(runningApps.joined(separator: ", ")). Feche antes de confirmar — com o app aberto ele pode falhar ou recriar os arquivos na hora.")
                        }
                        if recentCount > 0 {
                            Text(verbatim: "\(recentCount == 1 ? "1 item foi usado ou modificado" : "\(recentCount) itens foram usados ou modificados") nos últimos 7 dias — pode ainda estar em uso.")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .font(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(tone.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(tone.opacity(0.4)))
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        if item.id != items.first?.id { Divider() }
                        row(item)
                    }
                }
            }
            .frame(maxHeight: 340)
            .fixedSize(horizontal: false, vertical: true)
            .background(Color.primary.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor))
            )

            HStack {
                Text(verbatim: "Total · \(countLabel)").foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: formatBytes(total)).font(.system(size: 15, weight: .semibold, design: .monospaced))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack {
                Spacer()
                Button("Cancelar", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Enviar \(countLabel) para a Lixeira", action: onConfirm)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 640)
    }

    private func row(_ item: ScanItem) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(verbatim: item.label).fontWeight(.medium).lineLimit(1).help(item.label)
                    UsageBadge(item: item)
                }
                if let note = item.note {
                    Text(verbatim: note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if item.kind == .command {
                    Text(verbatim: "$ \(item.path)").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    PathText(path: item.path)
                }
                if let targets = describeTargets(item) {
                    Text(verbatim: targets).font(.caption).foregroundStyle(.primary.opacity(0.8)).padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: formatBytes(item.bytes)).font(.system(size: 13, design: .monospaced))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
