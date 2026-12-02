import SwiftUI

struct PathText: View {
    let path: String
    var hideName = false

    var body: some View {
        let pretty = formatPath(path)
        let cut = pretty.lastIndex(of: "/").flatMap { $0 > pretty.startIndex ? $0 : nil }
        let directory = cut.map { String(pretty[..<$0]) } ?? pretty
        let name = cut.map { String(pretty[$0...]) } ?? ""

        HStack(spacing: 0) {
            Text(verbatim: directory).lineLimit(1).truncationMode(.tail)
            if !hideName && !name.isEmpty {
                Text(verbatim: name).lineLimit(1).layoutPriority(1)
            }
        }
        .font(.system(size: 11, design: .monospaced))
        .foregroundStyle(.secondary)
        .help(pretty)
    }
}
