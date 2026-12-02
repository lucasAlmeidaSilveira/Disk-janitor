import SwiftUI

struct SizeBar: View {
    let bytes: Int
    let maxBytes: Int
    var muted = false

    var body: some View {
        let fraction = maxBytes > 0 ? max(0.02, Double(bytes) / Double(maxBytes)) : 0
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(muted ? Color.secondary.opacity(0.4) : Color.accentColor.opacity(0.7))
                    .frame(width: geometry.size.width * min(1, fraction))
            }
        }
        .frame(height: 4)
    }
}
