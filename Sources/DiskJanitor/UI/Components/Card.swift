import AppKit
import SwiftUI

private struct CardModifier: ViewModifier {
    let padding: EdgeInsets
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: shape)
            .overlay(shape.strokeBorder(Color(nsColor: .separatorColor)))
    }
}

private struct DashedCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(36)
            .frame(maxWidth: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .foregroundStyle(Color(nsColor: .separatorColor))
            )
    }
}

extension View {
    func card(
        padding: EdgeInsets = EdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 20),
        cornerRadius: CGFloat = 12
    ) -> some View {
        modifier(CardModifier(padding: padding, cornerRadius: cornerRadius))
    }

    func dashedCard() -> some View {
        modifier(DashedCardModifier())
    }
}
