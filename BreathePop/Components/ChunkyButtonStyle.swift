import SwiftUI

struct ChunkyButtonStyle: ButtonStyle {
    var topColor: Color
    var bottomColor: Color
    var textColor: Color = .white
    var cornerRadius: CGFloat = 20
    var verticalPadding: CGFloat = 14
    var horizontalPadding: CGFloat = 22
    var lipHeight: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(textColor)
            .padding(.vertical, verticalPadding)
            .padding(.horizontal, horizontalPadding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(bottomColor)
                        .offset(y: lipHeight)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [topColor.opacity(1.0), topColor.mix(with: bottomColor, by: 0.16)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                        )
                        .offset(y: configuration.isPressed ? lipHeight - 1 : 0)
                }
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.65), value: configuration.isPressed)
            .padding(.bottom, lipHeight)
    }
}

struct SquishCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.68), value: configuration.isPressed)
    }
}
