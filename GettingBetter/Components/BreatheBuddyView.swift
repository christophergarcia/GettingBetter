import SwiftUI

struct BreatheBuddyView: View {
    var phase: BreathPhaseKind = .inhale
    var fullness: CGFloat = 0.35 // 0...1
    var primaryColor: Color = Color(hex: 0x22B8CF)
    var secondaryColor: Color = Color(hex: 0x74C0FC)
    var accessory: BuddyAccessory = .sprout
    var size: CGFloat = 128

    @State private var blink = false

    private var scaleX: CGFloat {
        switch phase {
        case .inhale: return 0.92 + fullness * 0.18
        case .topUpInhale: return 1.10 + (fullness - 0.75) * 0.14
        case .holdFull: return 1.12
        case .exhale: return 0.90 + fullness * 0.20
        case .holdEmpty: return 0.90
        }
    }

    private var scaleY: CGFloat {
        switch phase {
        case .inhale: return 0.90 + fullness * 0.22
        case .topUpInhale: return 1.12 + (fullness - 0.75) * 0.18
        case .holdFull: return 1.10
        case .exhale: return 0.92 + fullness * 0.18
        case .holdEmpty: return 0.88
        }
    }

    var body: some View {
        // Main plump cloud/blob body (halo sits in background so it never inflates layout bounds)
        ZStack {
            PuffBodyShape()
                .fill(
                    LinearGradient(
                        colors: [.white, primaryColor.mix(with: .white, by: 0.58)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    PuffBodyShape()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white, primaryColor.opacity(0.55)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: max(2.5, size * 0.032)
                        )
                )
                .shadow(color: primaryColor.opacity(0.32), radius: size * 0.16, x: 0, y: size * 0.08)

            // Glossy top-left candy highlight
            Capsule()
                .fill(.white.opacity(0.75))
                .frame(width: size * 0.24, height: size * 0.09)
                .rotationEffect(.degrees(-28))
                .offset(x: -size * 0.20, y: -size * 0.24)

            // Face
            VStack(spacing: size * 0.065) {
                HStack(spacing: size * 0.20) {
                    eyeView
                    eyeView
                }

                mouthView
            }
            .offset(y: size * 0.04)

            // Rosy cheeks
            HStack(spacing: size * 0.42) {
                Circle()
                    .fill(Color(hex: 0xFF8FA3).opacity(phase == .exhale ? 0.65 : 0.45))
                    .frame(width: size * 0.14, height: size * 0.09)
                Circle()
                    .fill(Color(hex: 0xFF8FA3).opacity(phase == .exhale ? 0.65 : 0.45))
                    .frame(width: size * 0.14, height: size * 0.09)
            }
            .offset(y: size * 0.09)

            // Unlockable cute accessory perched on top!
            accessoryView
                .offset(y: -size * 0.45)
        }
        .frame(width: size * 0.92, height: size * 0.84)
        .scaleEffect(x: scaleX, y: scaleY)
        .animation(.spring(response: 0.42, dampingFraction: 0.68), value: phase)
        .background {
            // Soft warm halo glow behind buddy
            Circle()
                .fill(
                    RadialGradient(
                        colors: [primaryColor.opacity(0.32), secondaryColor.opacity(0.08), .clear],
                        center: .center,
                        startRadius: size * 0.15,
                        endRadius: size * 0.72
                    )
                )
                .frame(width: size * 1.38, height: size * 1.38)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 2.8...5.0)))
                withAnimation(.easeInOut(duration: 0.09)) { blink = true }
                try? await Task.sleep(for: .milliseconds(140))
                withAnimation(.easeInOut(duration: 0.11)) { blink = false }
            }
        }
    }

    @ViewBuilder
    private var eyeView: some View {
        if phase == .holdFull || phase == .holdEmpty || blink {
            // Cozy happy squinting arc
            HappyArcShape()
                .stroke(PlayfulTheme.ink, style: StrokeStyle(lineWidth: max(2.2, size * 0.032), lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.08)
        } else {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(PlayfulTheme.ink)
                    .frame(width: size * 0.12, height: size * 0.13)
                Circle()
                    .fill(.white)
                    .frame(width: size * 0.045, height: size * 0.045)
                    .offset(x: -size * 0.02, y: size * 0.02)
            }
        }
    }

    @ViewBuilder
    private var mouthView: some View {
        switch phase {
        case .inhale, .topUpInhale:
            // Excited little "o" sip mouth
            Circle()
                .fill(Color(hex: 0xFF758F).opacity(0.85))
                .overlay(
                    Circle().stroke(PlayfulTheme.ink, lineWidth: max(1.8, size * 0.024))
                )
                .frame(width: size * 0.095, height: size * 0.095)
        case .exhale:
            // Gentle whistling/blowing oval
            Capsule()
                .fill(Color(hex: 0xFF758F).opacity(0.7))
                .overlay(
                    Capsule().stroke(PlayfulTheme.ink, lineWidth: max(1.8, size * 0.024))
                )
                .frame(width: size * 0.13, height: size * 0.075)
        case .holdFull, .holdEmpty:
            // Soft warm smile
            SmileArcShape()
                .stroke(PlayfulTheme.ink, style: StrokeStyle(lineWidth: max(2.2, size * 0.028), lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.08)
        }
    }

    @ViewBuilder
    private var accessoryView: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .sprout:
            ZStack {
                Capsule()
                    .fill(Color(hex: 0x40C057))
                    .frame(width: size * 0.04, height: size * 0.14)
                    .offset(y: size * 0.02)
                Ellipse()
                    .fill(Color(hex: 0x69DB7C))
                    .frame(width: size * 0.16, height: size * 0.085)
                    .rotationEffect(.degrees(-28))
                    .offset(x: -size * 0.07, y: -size * 0.03)
                Ellipse()
                    .fill(Color(hex: 0x8CE99A))
                    .frame(width: size * 0.15, height: size * 0.08)
                    .rotationEffect(.degrees(26))
                    .offset(x: size * 0.07, y: -size * 0.04)
            }
        case .flower:
            ZStack {
                ForEach(0..<6, id: \.self) { i in
                    Circle()
                        .fill(i.isMultiple(of: 2) ? Color(hex: 0xFF8787) : Color(hex: 0xFFC078))
                        .frame(width: size * 0.10, height: size * 0.10)
                        .offset(y: -size * 0.065)
                        .rotationEffect(.degrees(Double(i) * 60))
                }
                Circle()
                    .fill(Color(hex: 0xFFD43B))
                    .frame(width: size * 0.095, height: size * 0.095)
            }
            .offset(x: size * 0.14, y: size * 0.04)
            .rotationEffect(.degrees(14))
        case .gardenerHat:
            ZStack {
                // Cozy straw sunhat
                Ellipse()
                    .fill(Color(hex: 0xFFD43B))
                    .overlay(Ellipse().stroke(Color(hex: 0xF08C00).opacity(0.45), lineWidth: 2))
                    .frame(width: size * 0.56, height: size * 0.17)
                    .offset(y: size * 0.04)
                RoundedRectangle(cornerRadius: size * 0.09, style: .continuous)
                    .fill(Color(hex: 0xFFE066))
                    .frame(width: size * 0.34, height: size * 0.18)
                    .offset(y: -size * 0.03)
                Capsule()
                    .fill(Color(hex: 0xFF6B8A))
                    .frame(width: size * 0.35, height: size * 0.048)
                    .offset(y: size * 0.01)
            }
            .rotationEffect(.degrees(-5))
        case .crown:
            Image(systemName: "crown.fill")
                .font(.system(size: size * 0.28, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: 0xFFE066), Color(hex: 0xFFA94D)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color(hex: 0xF59F00).opacity(0.45), radius: 5, y: 2)
                .offset(y: -size * 0.02)
        case .halo:
            Ellipse()
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: 0xFFE066), Color(hex: 0xFFD43B), Color(hex: 0xFFFFFF)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    lineWidth: max(4, size * 0.05)
                )
                .frame(width: size * 0.44, height: size * 0.14)
                .shadow(color: Color(hex: 0xFFD43B).opacity(0.7), radius: 8)
                .offset(y: -size * 0.06)
        }
    }
}

struct PuffBodyShape: InsettableShape {
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        return Path(roundedRect: r, cornerRadius: min(r.width, r.height) * 0.44, style: .continuous)
    }

    func inset(by amount: CGFloat) -> PuffBodyShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

struct HappyArcShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.2)
        )
        return path
    }
}

struct SmileArcShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.35)
        )
        return path
    }
}
