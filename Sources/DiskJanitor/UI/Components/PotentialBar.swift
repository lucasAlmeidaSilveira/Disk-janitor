import SwiftUI

struct PotentialBar: View {
    let categories: [CategoryMeta]
    let scans: [String: ScanResult]

    var body: some View {
        let bytesByTier = categories.reduce(into: [SafetyTier: Int]()) { totals, category in
            totals[category.tier, default: 0] += scans[category.id]?.totalBytes ?? 0
        }
        let total = bytesByTier.values.reduce(0, +)

        if total > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Potencial identificado nas categorias escaneadas")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(verbatim: formatBytes(total)).font(.system(size: 17, weight: .semibold, design: .monospaced))
                }

                GeometryReader { geometry in
                    let visible = SafetyTier.allCases.filter { (bytesByTier[$0] ?? 0) > 0 }
                    let available = geometry.size.width - CGFloat(visible.count - 1) * 2
                    HStack(spacing: 2) {
                        ForEach(visible, id: \.self) { tier in
                            Rectangle()
                                .fill(tier.color)
                                .frame(width: max(4, available * Double(bytesByTier[tier] ?? 0) / Double(total)))
                        }
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())

                HStack(spacing: 24) {
                    ForEach(SafetyTier.allCases, id: \.self) { tier in
                        HStack(spacing: 8) {
                            Circle().fill(tier.color).frame(width: 8, height: 8)
                            Text(verbatim: tier.label).foregroundStyle(.secondary)
                            Text(verbatim: formatBytes(bytesByTier[tier] ?? 0)).monospaced()
                        }
                    }
                }
                .font(.caption)
            }
            .card()
        }
    }
}
