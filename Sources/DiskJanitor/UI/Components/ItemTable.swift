import AppKit
import SwiftUI

private enum SortKey {
    case size, activity, name

    var defaultAscending: Bool { self != .size }
}

private struct Sort: Equatable {
    var key: SortKey
    var ascending: Bool
}

private struct ItemSection: Identifiable {
    let id: String
    var title: String
    var items: [ScanItem]
    var bytes: Int
}

private enum Column {
    static let check: CGFloat = 44
    static let activity: CGFloat = 176
    static let size: CGFloat = 124
    static let actions: CGFloat = 100
}

private let searchThreshold = 8
private let ptBR = Locale(identifier: "pt_BR")

// Array.sorted is not documented as stable; ties keep their scan order like the JavaScript sort did
private func stableSorted<T>(_ values: [T], _ compare: (T, T) -> Int) -> [T] {
    values.enumerated()
        .sorted { lhs, rhs in
            let order = compare(lhs.element, rhs.element)
            return order != 0 ? order < 0 : lhs.offset < rhs.offset
        }
        .map(\.element)
}

private func ordering<T: Comparable>(_ a: T, _ b: T) -> Int {
    a < b ? -1 : a > b ? 1 : 0
}

private func sortItems(_ items: [ScanItem], _ sort: Sort) -> [ScanItem] {
    let direction = sort.ascending ? 1 : -1
    return stableSorted(items) { a, b in
        switch sort.key {
        case .name:
            return direction * a.label.compare(b.label, locale: ptBR).rawValue
        case .size:
            return direction * ordering(a.bytes, b.bytes)
        case .activity:
            guard let timeA = lastActivity(a), let timeB = lastActivity(b) else {
                let missingA = lastActivity(a) == nil
                let missingB = lastActivity(b) == nil
                return missingA == missingB ? 0 : missingA ? 1 : -1
            }
            return direction * ordering(timeA, timeB)
        }
    }
}

private func toSections(_ items: [ScanItem], _ sort: Sort) -> [ItemSection] {
    var order: [String] = []
    var byKey: [String: ItemSection] = [:]
    for item in items {
        let key = item.group.map { "group:\($0)" } ?? item.id
        guard var section = byKey[key] else {
            order.append(key)
            byKey[key] = ItemSection(id: key, title: item.label, items: [item], bytes: item.bytes)
            continue
        }
        section.items.append(item)
        section.bytes += item.bytes
        if item.label.utf16.count < section.title.utf16.count { section.title = item.label }
        byKey[key] = section
    }
    let sections = order.compactMap { byKey[$0] }
    guard sort.key == .size else { return sections }
    let direction = sort.ascending ? 1 : -1
    return stableSorted(sections) { direction * ordering($0.bytes, $1.bytes) }
}

private func matches(_ item: ScanItem, _ needle: String) -> Bool {
    [item.label, item.path, item.note].contains { $0?.lowercased().contains(needle) ?? false }
}

struct ItemTable: View {
    let scan: ScanResult
    let selected: Set<String>
    let onToggle: (String) -> Void
    let onSetMany: ([String], Bool) -> Void

    @State private var query = ""
    @State private var sort = Sort(key: .size, ascending: false)
    @State private var expandedIds: Set<String> = []

    var body: some View {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = needle.isEmpty ? scan.items : scan.items.filter { matches($0, needle) }
        let sections = toSections(sortItems(filtered, sort), sort)
        let visible = sections.flatMap(\.items)
        let showActivity = scan.items.contains { lastActivity($0) != nil }
        let layout = RowLayout(showActivity: showActivity, maxBytes: visible.map(\.bytes).max() ?? 0)

        VStack(alignment: .leading, spacing: 12) {
            if scan.items.count > searchThreshold {
                HStack {
                    SearchField(text: $query, prompt: "Filtrar por nome ou caminho").frame(width: 288)
                    Spacer()
                    Text(verbatim: needle.isEmpty ? "\(scan.items.count) itens" : "\(visible.count) de \(scan.items.count) itens")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 0) {
                header(visible: visible, layout: layout)
                Divider()

                if sections.isEmpty {
                    Text(verbatim: "Nenhum item corresponde a “\(query.trimmingCharacters(in: .whitespacesAndNewlines))”.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                }

                ForEach(sections) { section in
                    sectionView(section, layout: layout)
                    if section.id != sections.last?.id { Divider() }
                }

                Divider()
                footer
            }
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor))
            )

            if scan.hiddenCount > 0 {
                Text(verbatim: "Mostrando só os \(scan.items.count) maiores. Outros \(scan.hiddenCount) \(scan.hiddenCount == 1 ? "item ficou" : "itens ficaram") de fora — eles aparecem conforme você limpa e reescaneia.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func header(visible: [ScanItem], layout: RowLayout) -> some View {
        HStack(spacing: 0) {
            SelectionCheckbox(
                ids: visible.filter(\.cleanable).map(\.id),
                selected: selected,
                label: "Selecionar todos os itens visíveis",
                onSetMany: onSetMany
            )
            .frame(width: Column.check)
            sortHeader("Item", key: .name)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            if layout.showActivity {
                sortHeader("Atividade", key: .activity)
                    .padding(.horizontal, 12)
                    .frame(width: Column.activity, alignment: .leading)
            }
            sortHeader("Tamanho", key: .size)
                .padding(.horizontal, 12)
                .frame(width: Column.size, alignment: .trailing)
            Color.clear.frame(width: Column.actions, height: 1)
        }
        .padding(.vertical, 10)
    }

    private func sortHeader(_ label: String, key: SortKey) -> some View {
        let active = sort.key == key
        return Button {
            sort = active ? Sort(key: key, ascending: !sort.ascending) : Sort(key: key, ascending: key.defaultAscending)
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: label.uppercased()).tracking(0.6)
                if active {
                    Image(systemName: sort.ascending ? "arrow.up" : "arrow.down").font(.system(size: 9, weight: .bold))
                }
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(active ? .primary : .secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Ordenar por \(label.lowercased())")
    }

    @ViewBuilder
    private func sectionView(_ section: ItemSection, layout: RowLayout) -> some View {
        let grouped = section.items.count > 1
        VStack(spacing: 0) {
            if grouped {
                HStack(spacing: 0) {
                    SelectionCheckbox(
                        ids: section.items.filter(\.cleanable).map(\.id),
                        selected: selected,
                        label: "Selecionar tudo de \(section.title)",
                        onSetMany: onSetMany
                    )
                    .frame(width: Column.check)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: section.title).fontWeight(.medium).lineLimit(1).help(section.title)
                        Text(verbatim: "\(section.items.count) itens").font(.caption).foregroundStyle(.secondary).fixedSize()
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: formatBytes(section.bytes))
                        .font(.system(.body, design: .monospaced).weight(.medium))
                        .padding(.horizontal, 12)
                        .frame(width: Column.size, alignment: .trailing)
                    Color.clear.frame(width: Column.actions, height: 1)
                }
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.035))
            }

            ForEach(section.items) { item in
                if item.id != section.items.first?.id || grouped { Divider().opacity(0.6) }
                ItemRow(
                    item: item,
                    layout: layout,
                    grouped: grouped,
                    checked: item.cleanable && selected.contains(item.id),
                    expanded: expandedIds.contains(item.id),
                    onToggle: { onToggle(item.id) },
                    onExpand: {
                        if expandedIds.remove(item.id) == nil { expandedIds.insert(item.id) }
                    }
                )
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 0) {
            Text(verbatim: "Total removível · escaneado \(formatDate(scan.scannedAt))")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: formatBytes(scan.totalBytes))
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 12)
                .fixedSize()
                .frame(minWidth: Column.size, alignment: .trailing)
            Color.clear.frame(width: Column.actions, height: 1)
        }
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.035))
    }
}

private struct RowLayout {
    let showActivity: Bool
    let maxBytes: Int
}

private struct ItemRow: View {
    let item: ScanItem
    let layout: RowLayout
    let grouped: Bool
    let checked: Bool
    let expanded: Bool
    let onToggle: () -> Void
    let onExpand: () -> Void

    @State private var hovered = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Toggle(isOn: Binding(get: { checked }, set: { _ in onToggle() })) { EmptyView() }
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .disabled(!item.cleanable)
                    .accessibilityLabel("Selecionar \(item.label)")
                    .frame(width: Column.check)
                    .padding(.top, 1)

                // only the informational cells toggle the row; the checkbox and buttons handle their own clicks
                HStack(alignment: .top, spacing: 0) {
                    details
                        .padding(.leading, grouped ? 28 : 12)
                        .padding(.trailing, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if layout.showActivity {
                        ActivityCell(item: item)
                            .padding(.horizontal, 12)
                            .frame(width: Column.activity, alignment: .leading)
                    }
                    VStack(alignment: .trailing, spacing: 7) {
                        Text(verbatim: formatBytes(item.bytes))
                            .font(.system(.body, design: .monospaced).weight(.medium))
                            .lineLimit(1)
                        SizeBar(bytes: item.bytes, maxBytes: layout.maxBytes, muted: !item.cleanable)
                    }
                    .padding(.horizontal, 12)
                    .frame(width: Column.size)
                }
                .contentShape(Rectangle())
                .onTapGesture { if item.cleanable { onToggle() } }

                HStack(spacing: 0) {
                    if item.kind == .directory || item.targets != nil {
                        IconButton(
                            systemImage: expanded ? "chevron.down" : "chevron.right",
                            help: expanded ? "Ocultar conteúdo" : "Ver o que tem dentro",
                            action: onExpand
                        )
                    }
                    if item.kind != .command {
                        InspectButtons(path: item.path, quickLook: item.kind == .file)
                    }
                }
                .padding(.trailing, 8)
                .frame(width: Column.actions, alignment: .trailing)
                .padding(.top, -4)
            }
            .padding(.vertical, 10)
            .foregroundStyle(item.cleanable ? .primary : .secondary)
            .background(rowBackground)
            .onHover { hovered = $0 }

            if expanded {
                ItemContents(item: item)
                    .padding(.leading, Column.check + (grouped ? 28 : 12))
                    .padding(.trailing, 8)
                    .padding(.top, 2)
                    .padding(.bottom, 12)
                    .background(Color.primary.opacity(0.02))
            }
        }
    }

    private var rowBackground: Color {
        if checked { return Color.accentColor.opacity(0.07) }
        if hovered && item.cleanable { return Color.primary.opacity(0.03) }
        return .clear
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(verbatim: item.label).fontWeight(.medium).lineLimit(1).help(item.label)
                UsageBadge(item: item)
                if !item.cleanable {
                    Badge(text: "Só informativo", outlined: true)
                }
            }
            if let note = item.note {
                Text(verbatim: note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if item.kind == .command {
                Text(verbatim: "$ \(item.path)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                PathText(path: item.path, hideName: item.path.hasSuffix("/" + item.label))
            }
        }
    }
}

private struct ActivityCell: View {
    let item: ScanItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if item.lastUsed == nil && item.lastModified == nil {
                Text(verbatim: "—").foregroundStyle(.secondary)
            }
            if let used = item.lastUsed {
                Text(verbatim: "usado \(formatAge(used))").help(formatDate(used))
            }
            if let modified = item.lastModified {
                Text(verbatim: "modificado \(formatAge(modified))")
                    .foregroundStyle(item.lastUsed == nil ? .primary : .secondary)
                    .help(formatDate(modified))
            }
        }
        .font(.caption)
        .lineLimit(1)
    }
}

// The checkbox shows the mixed state natively when only part of its items is selected
struct SelectionCheckbox: View {
    let ids: [String]
    let selected: Set<String>
    let label: String
    let onSetMany: ([String], Bool) -> Void

    var body: some View {
        // with no sources at all the toggle would read as "everything selected"
        let sources = ids.isEmpty ? [.constant(false)] : ids.map { id in
            Binding(get: { selected.contains(id) }, set: { onSetMany([id], $0) })
        }
        Toggle(sources: sources, isOn: \.self) { EmptyView() }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(ids.isEmpty)
            .accessibilityLabel(label)
    }
}
