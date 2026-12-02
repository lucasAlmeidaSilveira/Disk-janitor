import SwiftUI

struct Badge: View {
    let text: String
    var systemImage: String?
    var color: Color = .secondary
    var outlined = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 9, weight: .bold))
            }
            Text(verbatim: text).lineLimit(1)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .foregroundStyle(color)
        .background {
            if outlined {
                Capsule().strokeBorder(Color(nsColor: .separatorColor))
            } else {
                Capsule().fill(color.opacity(0.15))
            }
        }
        .fixedSize()
    }
}

extension SafetyTier {
    var label: String {
        switch self {
        case .safe: "Seguro"
        case .caution: "Cuidado"
        case .review: "Revisar"
        }
    }

    var symbol: String {
        switch self {
        case .safe: "checkmark.shield.fill"
        case .caution: "exclamationmark.triangle.fill"
        case .review: "eye.fill"
        }
    }

    var color: Color {
        switch self {
        case .safe: .green
        case .caution: .orange
        case .review: .red
        }
    }

    var explanation: String {
        switch self {
        case .safe: "Baixo risco: caches ou dados regeneráveis. Nenhum login é perdido."
        case .caution: "Risco médio: pode invalidar sessões locais ou cache offline dos apps."
        case .review: "Alto risco: envolve arquivos pessoais. Revise item por item."
        }
    }
}

struct SafetyBadge: View {
    let tier: SafetyTier

    var body: some View {
        Badge(text: tier.label, systemImage: tier.symbol, color: tier.color)
    }
}

struct UsageBadge: View {
    let item: ScanItem

    var body: some View {
        if let app = item.runningApp {
            Badge(text: "Aberto: \(app)", systemImage: "record.circle", color: .red)
                .help("\(app) está com arquivos abertos aqui. Feche antes de limpar.")
        } else if isRecentlyActive(item) {
            Badge(text: "Em uso?", systemImage: "exclamationmark.triangle.fill", color: .orange)
                .help("Usado ou modificado nos últimos 7 dias — pode ainda estar em uso")
        }
    }
}
