import SwiftUI

struct BoxBreathingVisualizer: View {
    let phaseIndex: Int // 0=inhale, 1=holdFull, 2=exhale, 3=holdEmpty
    let phaseProgress: CGFloat // 0...1
    let phase: BreathPhaseKind
    let accessory: BuddyAccessory
    let side: CGFloat

    private var fullness: CGFloat {
        switch phase {
        case .inhale: return phaseProgress
        case .holdFull: return 1.0
        case .exhale: return 1.0 - phaseProgress
        case .holdEmpty: return 0.0
        case .topUpInhale: return 1.0
        }
    }

    private func edgeColor(_ index: Int) -> Color {
        switch index {
        case 0: return Color(hex: 0x22B8CF) // Inhale ↑
        case 1: return Color(hex: 0xFAB005) // Hold →
        case 2: return Color(hex: 0xFF6B8A) // Exhale ↓
        default: return Color(hex: 0x9775FA) // Rest ←
        }
    }

    private func orbPosition(in size: CGSize) -> CGPoint {
        let pad: CGFloat = 18
        let minX = pad
        let maxX = size.width - pad
        let minY = pad
        let maxY = size.height - pad
        let p = max(0, min(1, phaseProgress))

        switch phaseIndex % 4 {
        case 0: // Left edge going UP
            return CGPoint(x: minX, y: maxY - (maxY - minY) * p)
        case 1: // Top edge going RIGHT
            return CGPoint(x: minX + (maxX - minX) * p, y: minY)
        case 2: // Right edge going DOWN
            return CGPoint(x: maxX, y: minY + (maxY - minY) * p)
        default: // Bottom edge going LEFT
            return CGPoint(x: maxX - (maxX - minX) * p, y: maxY)
        }
    }

    var body: some View {
        ZStack {
            // Track canvas
            Canvas { ctx, size in
                let pad: CGFloat = 18
                let cornerR: CGFloat = 28
                let rect = CGRect(x: pad, y: pad, width: size.width - pad * 2, height: size.height - pad * 2)

                // Soft filled cushion background
                let bgPath = Path(roundedRect: rect, cornerRadius: cornerR, style: .continuous)
                ctx.fill(bgPath, with: .color(.white.opacity(0.68)))
                ctx.stroke(bgPath, with: .color(Color(hex: 0x2B2542).opacity(0.08)), lineWidth: 16)

                // Draw each colored edge progress segment
                let p = max(0, min(1, phaseProgress))
                let corners = [
                    CGPoint(x: rect.minX, y: rect.maxY), // bottom-left (0)
                    CGPoint(x: rect.minX, y: rect.minY), // top-left (1)
                    CGPoint(x: rect.maxX, y: rect.minY), // top-right (2)
                    CGPoint(x: rect.maxX, y: rect.maxY)  // bottom-right (3)
                ]

                for edge in 0..<4 {
                    let from = corners[edge]
                    let to = corners[(edge + 1) % 4]
                    let segFraction: CGFloat
                    if edge < phaseIndex % 4 {
                        segFraction = 1.0
                    } else if edge == phaseIndex % 4 {
                        segFraction = p
                    } else {
                        segFraction = 0.0
                    }
                    guard segFraction > 0.005 else { continue }
                    let end = CGPoint(
                        x: from.x + (to.x - from.x) * segFraction,
                        y: from.y + (to.y - from.y) * segFraction
                    )
                    var path = Path()
                    path.move(to: from)
                    path.addLine(to: end)
                    ctx.stroke(
                        path,
                        with: .color(edgeColor(edge)),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round)
                    )
                }

                // Corner milestone dots
                for i in 0..<4 {
                    let pt = corners[i]
                    let active = i <= phaseIndex % 4
                    let dotR: CGFloat = active ? 10 : 7
                    let dotRect = CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(active ? edgeColor(i) : .white))
                    ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 2.5)
                }

                // Gliding glowing star-orb
                let orb = orbPosition(in: size)
                let glowRect = CGRect(x: orb.x - 24, y: orb.y - 24, width: 48, height: 48)
                ctx.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [edgeColor(phaseIndex % 4).opacity(0.65), .clear]),
                        center: orb,
                        startRadius: 2,
                        endRadius: 24
                    )
                )
                let orbRect = CGRect(x: orb.x - 13, y: orb.y - 13, width: 26, height: 26)
                ctx.fill(Path(ellipseIn: orbRect), with: .color(.white))
                ctx.stroke(Path(ellipseIn: orbRect), with: .color(edgeColor(phaseIndex % 4)), lineWidth: 5)
            }

            // Friendly edge mini-labels
            VStack {
                Text("HOLD")
                    .playfulFont(11, .heavy)
                    .foregroundStyle(phaseIndex % 4 == 1 ? edgeColor(1) : PlayfulTheme.mutedInk.opacity(0.45))
                    .padding(.top, 32)
                Spacer()
                Text("REST")
                    .playfulFont(11, .heavy)
                    .foregroundStyle(phaseIndex % 4 == 3 ? edgeColor(3) : PlayfulTheme.mutedInk.opacity(0.45))
                    .padding(.bottom, 32)
            }
            HStack {
                Text("IN")
                    .playfulFont(11, .heavy)
                    .foregroundStyle(phaseIndex % 4 == 0 ? edgeColor(0) : PlayfulTheme.mutedInk.opacity(0.45))
                    .rotationEffect(.degrees(-90))
                    .padding(.leading, 30)
                Spacer()
                Text("OUT")
                    .playfulFont(11, .heavy)
                    .foregroundStyle(phaseIndex % 4 == 2 ? edgeColor(2) : PlayfulTheme.mutedInk.opacity(0.45))
                    .rotationEffect(.degrees(90))
                    .padding(.trailing, 28)
            }

            BreatheBuddyView(
                phase: phase,
                fullness: fullness,
                primaryColor: edgeColor(phaseIndex % 4),
                secondaryColor: phase.secondaryColor,
                accessory: accessory,
                size: side * 0.42
            )
        }
        .frame(width: side, height: side)
    }
}

struct PhysiologicalSighVisualizer: View {
    let phase: BreathPhaseKind
    let phaseProgress: CGFloat
    let accessory: BuddyAccessory
    let side: CGFloat

    private var fullness: CGFloat {
        switch phase {
        case .inhale: return phaseProgress * 0.76
        case .topUpInhale: return 0.76 + phaseProgress * 0.24
        case .exhale: return 1.0 - phaseProgress
        default: return 0.2
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                // Outer dual-stage puff meter ring
                Circle()
                    .stroke(Color.white.opacity(0.75), lineWidth: 16)
                    .frame(width: side * 0.88, height: side * 0.88)

                // Stage 1: Big sip (0 -> 75%)
                Circle()
                    .trim(from: 0, to: min(0.75, fullness * 0.75))
                    .stroke(
                        LinearGradient(
                            colors: [Color(hex: 0x4CC9F0), Color(hex: 0x38D9A9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: side * 0.88, height: side * 0.88)

                // Stage 2: Top-up sip sparkle segment (75% -> 100%)
                if fullness > 0.75 {
                    Circle()
                        .trim(from: 0.75, to: min(1.0, fullness))
                        .stroke(
                            LinearGradient(
                                colors: [Color(hex: 0xFFD43B), Color(hex: 0xFF6B8A)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            style: StrokeStyle(lineWidth: 18, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: side * 0.88, height: side * 0.88)
                        .shadow(color: Color(hex: 0xFFD43B).opacity(0.65), radius: 8)
                }

                // Floating exhale soap bubbles!
                if phase == .exhale {
                    Canvas { ctx, size in
                        let colors: [Color] = [
                            Color(hex: 0xFF6B8A),
                            Color(hex: 0xFFC078),
                            Color(hex: 0x74C0FC),
                            Color(hex: 0xB197FC),
                            Color(hex: 0x63E6BE)
                        ]
                        for i in 0..<10 {
                            let seed = Double(i) * 0.67
                            let p = (phaseProgress * 1.15 + seed).truncatingRemainder(dividingBy: 1.0)
                            let angle = (Double(i) / 10.0) * 2.0 * Double.pi + sin(t * 1.5 + seed) * 0.25
                            let dist = side * 0.20 + CGFloat(p) * side * 0.30
                            let cx = size.width / 2 + CGFloat(cos(angle)) * dist
                            let cy = size.height / 2 + CGFloat(sin(angle)) * dist - CGFloat(p) * 18
                            let r = (6.0 + CGFloat(i % 4) * 3.5) * (1.0 - CGFloat(p) * 0.55)
                            let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                            ctx.fill(Path(ellipseIn: rect), with: .color(colors[i % colors.count].opacity(0.55 * (1.0 - p))))
                            ctx.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.8 * (1.0 - p))), lineWidth: 1.5)
                        }
                    }
                }

                // Extra "Sip!" pop badge on double inhale
                if phase == .topUpInhale {
                    Text("+ SIP!")
                        .playfulFont(14, .heavy)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(hex: 0xFF6B8A)))
                        .shadow(color: Color(hex: 0xFF6B8A).opacity(0.45), radius: 8, y: 3)
                        .offset(y: -side * 0.34)
                        .transition(.scale.combined(with: .opacity))
                }

                BreatheBuddyView(
                    phase: phase,
                    fullness: fullness,
                    primaryColor: phase.accentColor,
                    secondaryColor: phase.secondaryColor,
                    accessory: accessory,
                    size: side * 0.44 + fullness * side * 0.08
                )
            }
            .frame(width: side, height: side)
            .animation(.easeOut(duration: 0.25), value: phase)
        }
    }
}

struct FourSevenEightVisualizer: View {
    let phase: BreathPhaseKind
    let phaseProgress: CGFloat
    let accessory: BuddyAccessory
    let side: CGFloat

    private var fullness: CGFloat {
        switch phase {
        case .inhale: return phaseProgress
        case .holdFull: return 1.0
        case .exhale: return 1.0 - phaseProgress
        default: return 0.1
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                // Expanding concentric sunlit lantern rings
                ForEach(0..<4, id: \.self) { idx in
                    let ringScale = 0.48 + fullness * 0.42 + CGFloat(idx) * 0.055 * (0.4 + fullness * 0.6)
                    Circle()
                        .fill(
                            phase.accentColor.opacity(0.10 + Double(3 - idx) * 0.035)
                        )
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.55), lineWidth: 1.5)
                        )
                        .frame(width: side * ringScale, height: side * ringScale)
                }

                // Orbiting twinkling fireflies during the gentle hold!
                Canvas { ctx, size in
                    let count = phase == .holdFull ? 10 : 6
                    for i in 0..<count {
                        let baseAngle = (Double(i) / Double(count)) * 2.0 * Double.pi
                        let speed = phase == .holdFull ? 0.8 : 0.35
                        let angle = baseAngle + t * speed
                        let radius = side * (0.31 + fullness * 0.10) + CGFloat(sin(t * 2.2 + Double(i))) * 6
                        let cx = size.width / 2 + CGFloat(cos(angle)) * radius
                        let cy = size.height / 2 + CGFloat(sin(angle)) * radius
                        let twinkle = 0.55 + 0.45 * sin(t * 4.5 + Double(i) * 1.3)
                        let r: CGFloat = (phase == .holdFull ? 6.5 : 4.5) * CGFloat(twinkle)
                        let glow = CGRect(x: cx - r * 2.2, y: cy - r * 2.2, width: r * 4.4, height: r * 4.4)
                        ctx.fill(
                            Path(ellipseIn: glow),
                            with: .radialGradient(
                                Gradient(colors: [Color(hex: 0xFFE066).opacity(0.85 * twinkle), .clear]),
                                center: CGPoint(x: cx, y: cy),
                                startRadius: 1,
                                endRadius: r * 2.2
                            )
                        )
                        let dot = CGRect(x: cx - r * 0.7, y: cy - r * 0.7, width: r * 1.4, height: r * 1.4)
                        ctx.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.95)))
                    }
                }

                BreatheBuddyView(
                    phase: phase,
                    fullness: fullness,
                    primaryColor: phase == .holdFull ? Color(hex: 0xFFD43B) : Color(hex: 0x9775FA),
                    secondaryColor: phase.secondaryColor,
                    accessory: accessory,
                    size: side * 0.41
                )
                .offset(y: (0.5 - fullness) * side * 0.12)
            }
            .frame(width: side, height: side)
        }
    }
}

struct CoherentBloomVisualizer: View {
    let phase: BreathPhaseKind
    let phaseProgress: CGFloat
    let accessory: BuddyAccessory
    let side: CGFloat

    private var bloom: CGFloat {
        // Smooth cosine easing for hypnotic no-hold flow
        let eased = 0.5 - 0.5 * cos(Double(phaseProgress) * Double.pi)
        return phase == .inhale ? CGFloat(eased) : CGFloat(1.0 - eased)
    }

    private let petalColors: [Color] = [
        Color(hex: 0x38D9A9),
        Color(hex: 0x4CC9F0),
        Color(hex: 0x74C0FC),
        Color(hex: 0xB197FC),
        Color(hex: 0xFF8787),
        Color(hex: 0xFFC078),
        Color(hex: 0xFFE066),
        Color(hex: 0x8CE99A)
    ]

    var body: some View {
        ZStack {
            // Soft outer halo plate
            Circle()
                .fill(Color.white.opacity(0.55))
                .frame(width: side * 0.88, height: side * 0.88)
                .scaleEffect(0.84 + bloom * 0.16)

            // Rotating rainbow lotus petals
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [petalColors[i].opacity(0.92), petalColors[i].opacity(0.45)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.65), lineWidth: 1.5)
                        )
                        .frame(
                            width: side * (0.20 + bloom * 0.08),
                            height: side * (0.34 + bloom * 0.14)
                        )
                        .offset(y: -side * (0.11 + bloom * 0.15))
                        .rotationEffect(.degrees(Double(i) * 45 + Double(bloom) * 22))
                }
            }

            BreatheBuddyView(
                phase: phase,
                fullness: bloom,
                primaryColor: phase == .inhale ? Color(hex: 0x2EC4B6) : Color(hex: 0x4CC9F0),
                secondaryColor: Color(hex: 0x96F2D7),
                accessory: accessory,
                size: side * 0.36
            )
        }
        .frame(width: side, height: side)
    }
}
