import SwiftUI

#if canImport(UIKit)
    import UIKit
#endif

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

extension Color {
    #if canImport(UIKit)
        static let fern = Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.45, green: 0.91, blue: 0.75, alpha: 1)
                    : UIColor(red: 0.06, green: 0.36, blue: 0.30, alpha: 1)
            })
        static let paper = Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.062, green: 0.12, blue: 0.13, alpha: 1)
                    : UIColor(red: 1, green: 0.977, blue: 0.92, alpha: 1)
            })
        static let berry = Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.94, green: 0.56, blue: 0.65, alpha: 1)
                    : UIColor(red: 0.60, green: 0.24, blue: 0.33, alpha: 1)
            })
    #endif
}

extension Color {
    #if canImport(UIKit)
        static let cardSurface = Color(uiColor: .secondarySystemGroupedBackground)
    #else
        static let cardSurface = Color.white
    #endif
}

extension View {
    /// Hardware-cached rounded-rect card surface. Applying shadow to the shape
    /// rather than the whole subtree avoids offscreen alpha-mask passes during
    /// sheet presentations and 120Hz ProMotion scrolling.
    func cardBackground(cornerRadius: CGFloat = 24, shadowRadius: CGFloat = 8, shadowY: CGFloat = 3) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    Color.cardSurface.shadow(
                        .drop(color: .black.opacity(0.045), radius: shadowRadius, x: 0, y: shadowY)))
        }
    }

    func panel() -> some View {
        self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground(cornerRadius: 24, shadowRadius: 9, shadowY: 4)
    }

    #if canImport(UIKit)
        /// Shared multiline/single-line input styling outside native Form/List rows.
        func roundedInput() -> some View {
            self.textFieldStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    Color.fern.opacity(0.055),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }

        func paperNavBar() -> some View {
            self.background(Color.paper.ignoresSafeArea())
                .toolbarBackground(Color.paper, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }

        func paperList() -> some View {
            self.scrollContentBackground(.hidden)
                .background(Color.paper.ignoresSafeArea())
                .toolbarBackground(Color.paper, for: .navigationBar)
        }
    #endif
}
