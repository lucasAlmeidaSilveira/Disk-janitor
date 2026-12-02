import SwiftUI

struct ItemContents: View {
    let item: ScanItem

    @State private var loaded: Result<ChildrenResult, Error>?

    var body: some View {
        Group {
            if let targets = item.targets {
                entries(ChildrenResult(entries: targets, hiddenCount: 0))
            } else {
                switch loaded {
                case nil:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Medindo o conteúdo…").foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                case .failure(let error):
                    Text(verbatim: "Falha ao ler o conteúdo: \(error.localizedDescription)")
                        .foregroundStyle(.red)
                        .padding(.vertical, 6)
                case .success(let result):
                    entries(result)
                }
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: item.path) {
            guard item.targets == nil else { return }
            do {
                loaded = .success(try await listChildren(resolveAllowed(item.path)))
            } catch {
                loaded = .failure(error)
            }
        }
    }

    @ViewBuilder
    private func entries(_ result: ChildrenResult) -> some View {
        if let largest = result.entries.first {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: item.targets == nil
                    ? "Maiores itens dentro da pasta"
                    : "Só estes caminhos vão para a Lixeira — o restante da pasta é preservado")
                    .font(.system(size: 10, weight: .medium))
                    .textCase(.uppercase)
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 4)

                ForEach(result.entries, id: \.path) { entry in
                    HStack(spacing: 12) {
                        Image(systemName: entry.isDirectory ? "folder" : "doc")
                            .foregroundStyle(.secondary)
                            .frame(width: 14)
                        Text(verbatim: entry.name)
                            .font(.system(size: 11, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(entry.name)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        SizeBar(bytes: entry.bytes, maxBytes: largest.bytes, muted: true).frame(width: 96)
                        Text(verbatim: formatBytes(entry.bytes))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 80, alignment: .trailing)
                        InspectButtons(path: entry.path, quickLook: !entry.isDirectory)
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                if result.hiddenCount > 0 {
                    Text(verbatim: "+ \(result.hiddenCount) \(result.hiddenCount == 1 ? "item menor" : "itens menores")")
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
            }
        } else {
            Text("Pasta vazia.").foregroundStyle(.secondary).padding(.vertical, 6)
        }
    }
}
