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

extension View {
    func panel() -> some View {
        self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: .rect(cornerRadius: 24))
            .shadow(color: .black.opacity(0.045), radius: 9, y: 4)
    }
}
