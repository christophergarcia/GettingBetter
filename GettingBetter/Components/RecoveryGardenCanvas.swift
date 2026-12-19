import SwiftUI

struct RecoveryGardenCanvas: View {
    let bloomCount: Int
    let milestonesUnlocked: Int
    let accessory: BuddyAccessory
    let wateringBurst: Bool
    var height: CGFloat = 230
    var showBuddy: Bool = true

    private var visiblePlants: Int {
        max(2, min(18, bloomCount))
    }

    private struct PlantSlot {
        let x: CGFloat // 0...1
        let y: CGFloat // hill height ratio from top (0...1)
        let kind: Int  // 0=daisy, 1=tulip, 2=sunflower, 3=sprout, 4=blossom, 5=lantern
        let scale: CGFloat
        let colorHex: UInt32
    }

    private let slots: [PlantSlot] = [
        PlantSlot(x: 0.10, y: 0.72, kind: 3, scale: 0.92, colorHex: 0x51CF66),
        PlantSlot(x: 0.22, y: 0.68, kind: 0, scale: 1.0,  colorHex: 0xFFD43B),
        PlantSlot(x: 0.80, y: 0.69, kind: 1, scale: 0.95, colorHex: 0xFF6B8A),
        PlantSlot(x: 0.90, y: 0.74, kind: 3, scale: 0.88, colorHex: 0x38D9A9),
        PlantSlot(x: 0.15, y: 0.80, kind: 1, scale: 1.08, colorHex: 0x4CC9F0),
        PlantSlot(x: 0.73, y: 0.79, kind: 0, scale: 1.05, colorHex: 0xFFFFFF),
        PlantSlot(x: 0.30, y: 0.76, kind: 2, scale: 1.02, colorHex: 0xFAB005),
        PlantSlot(x: 0.65, y: 0.73, kind: 4, scale: 1.0,  colorHex: 0xB197FC),
        PlantSlot(x: 0.06, y: 0.84, kind: 0, scale: 0.90, colorHex: 0xFFC078),
        PlantSlot(x: 0.86, y: 0.84, kind: 2, scale: 1.08, colorHex: 0xFFD43B),
        PlantSlot(x: 0.37, y: 0.82, kind: 1, scale: 0.95, colorHex: 0xFF8787),
        PlantSlot(x: 0.61, y: 0.83, kind: 1, scale: 0.96, colorHex: 0x74C0FC),
        PlantSlot(x: 0.25, y: 0.87, kind: 4, scale: 1.12, colorHex: 0xF06595),
        PlantSlot(x: 0.76, y: 0.87, kind: 5, scale: 0.98, colorHex: 0xFFE066),
        PlantSlot(x: 0.44, y: 0.86, kind: 0, scale: 0.88, colorHex: 0xFFDEEB),
        PlantSlot(x: 0.54, y: 0.87, kind: 3, scale: 0.92, colorHex: 0x69DB7C),
        PlantSlot(x: 0.14, y: 0.64, kind: 4, scale: 1.18, colorHex: 0xFFA8A8),
        PlantSlot(x: 0.86, y: 0.63, kind: 4, scale: 1.16, colorHex: 0x63E6BE)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate

            ZStack {
                Canvas { ctx, size in
                    let w = size.width
                    let h = size.height

                    // Bright sky gradient
                    let sky = Path(CGRect(origin: .zero, size: size))
                    ctx.fill(sky, with: .linearGradient(
                        Gradient(colors: [
                            Color(hex: 0x99E9F2),
                            Color(hex: 0xD0EBFF),
                            Color(hex: 0xFFF9DB)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: 0),
                        endPoint: CGPoint(x: w * 0.5, y: h * 0.72)
                    ))

                    // Soft rainbow arch unlocked at 3+ blooms / milestone
                    if bloomCount >= 6 || milestonesUnlocked >= 2 {
                        let colors: [Color] = [
                            Color(hex: 0xFF8787), Color(hex: 0xFFD43B),
                            Color(hex: 0x69DB7C), Color(hex: 0x4CC9F0), Color(hex: 0xB197FC)
                        ]
                        let center = CGPoint(x: w * 0.5, y: h * 0.76)
                        for (i, c) in colors.enumerated() {
                            let r = min(w, h) * (0.64 - CGFloat(i) * 0.032)
                            var arc = Path()
                            arc.addArc(center: center, radius: r, startAngle: .degrees(185), endAngle: .degrees(355), clockwise: false)
                            ctx.stroke(arc, with: .color(c.opacity(0.32)), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                        }
                    }

                    // Warm glowing sun
                    let sunPos = CGPoint(x: w * 0.80, y: h * 0.24)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: sunPos.x - 42, y: sunPos.y - 42, width: 84, height: 84)),
                        with: .radialGradient(
                            Gradient(colors: [Color(hex: 0xFFE066).opacity(0.68), .clear]),
                            center: sunPos, startRadius: 6, endRadius: 42
                        )
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: sunPos.x - 20, y: sunPos.y - 20, width: 40, height: 40)),
                        with: .color(Color(hex: 0xFFF3BF))
                    )

                    // Gently drifting fluffy clouds
                    for i in 0..<2 {
                        let speed = i == 0 ? 7.0 : 4.5
                        let baseX = (CGFloat(t * speed) + CGFloat(i) * w * 0.58)
                            .truncatingRemainder(dividingBy: w + 120) - 60
                        let cy = i == 0 ? h * 0.20 : h * 0.34
                        drawCloud(ctx: &ctx, x: baseX, y: cy, scale: i == 0 ? 0.92 : 0.74)
                    }

                    // Back rolling pastel hill
                    var backHill = Path()
                    backHill.move(to: CGPoint(x: 0, y: h * 0.68))
                    backHill.addQuadCurve(to: CGPoint(x: w, y: h * 0.66), control: CGPoint(x: w * 0.50, y: h * 0.50))
                    backHill.addLine(to: CGPoint(x: w, y: h))
                    backHill.addLine(to: CGPoint(x: 0, y: h))
                    backHill.closeSubpath()
                    ctx.fill(backHill, with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xB2F2BB), Color(hex: 0x8CE99A)]),
                        startPoint: CGPoint(x: 0, y: h * 0.55), endPoint: CGPoint(x: 0, y: h)
                    ))

                    // Front sunny meadow hill
                    var frontHill = Path()
                    frontHill.move(to: CGPoint(x: 0, y: h * 0.72))
                    frontHill.addQuadCurve(to: CGPoint(x: w, y: h * 0.74), control: CGPoint(x: w * 0.45, y: h * 0.60))
                    frontHill.addLine(to: CGPoint(x: w, y: h))
                    frontHill.addLine(to: CGPoint(x: 0, y: h))
                    frontHill.closeSubpath()
                    ctx.fill(frontHill, with: .linearGradient(
                        Gradient(colors: [Color(hex: 0x8CE99A), Color(hex: 0x51CF66)]),
                        startPoint: CGPoint(x: 0, y: h * 0.66), endPoint: CGPoint(x: 0, y: h)
                    ))

                    // Subtle cobblestone stepping path
                    let stones: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                        (0.50, 0.80, 34, 10),
                        (0.50, 0.89, 44, 12),
                        (0.51, 0.97, 56, 14)
                    ]
                    for (sx, sy, sw, sh) in stones {
                        let r = CGRect(x: w * sx - sw / 2, y: h * sy - sh / 2, width: sw, height: sh)
                        ctx.fill(Path(ellipseIn: r), with: .color(.white.opacity(0.45)))
                    }

                    // Planted blooms & sprouts that sway gently!
                    for i in 0..<visiblePlants {
                        let slot = slots[i % slots.count]
                        let sway = CGFloat(sin(t * 1.9 + Double(i) * 1.1)) * 3.5
                        let px = w * slot.x
                        let py = h * slot.y
                        drawPlant(ctx: &ctx, x: px, y: py, sway: sway, kind: slot.kind, scale: slot.scale, color: Color(hex: slot.colorHex))
                    }

                    // Fluttering pastel butterflies for thriving meadows
                    let butterflies = min(3, max(1, bloomCount / 5))
                    for b in 0..<butterflies {
                        let bx = w * (0.25 + 0.5 * CGFloat((b + 1)) / CGFloat(butterflies + 1))
                            + CGFloat(sin(t * 0.9 + Double(b) * 2.1)) * 36
                        let by = h * 0.42 + CGFloat(cos(t * 1.4 + Double(b) * 1.7)) * 18
                        let wing = CGFloat(0.5 + 0.5 * abs(sin(t * 8.0 + Double(b)))) * 8
                        let bc = b.isMultiple(of: 2) ? Color(hex: 0xFF8787) : Color(hex: 0xFFD43B)
                        ctx.fill(Path(ellipseIn: CGRect(x: bx - wing, y: by - 4, width: wing, height: 8)), with: .color(bc))
                        ctx.fill(Path(ellipseIn: CGRect(x: bx, y: by - 4, width: wing, height: 8)), with: .color(bc.opacity(0.85)))
                    }

                    // Sparkling watering droplets!
                    if wateringBurst {
                        for d in 0..<16 {
                            let dx = w * (0.12 + CGFloat(d) * 0.052)
                            let fall = CGFloat((t * 160 + Double(d) * 23).truncatingRemainder(dividingBy: Double(h * 0.78)))
                            let drop = Path(ellipseIn: CGRect(x: dx - 3, y: fall, width: 6, height: 10))
                            ctx.fill(drop, with: .color(Color(hex: 0x4CC9F0).opacity(0.85)))
                        }
                    }
                }

                if showBuddy {
                    BreatheBuddyView(
                        phase: wateringBurst ? .topUpInhale : .holdFull,
                        fullness: wateringBurst ? 0.92 : 0.72,
                        primaryColor: Color(hex: 0x38D9A9),
                        secondaryColor: Color(hex: 0xFFE066),
                        accessory: accessory,
                        size: min(86, height * 0.39)
                    )
                    .offset(y: height * 0.14)
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(.white.opacity(0.85), lineWidth: 2)
            )
            .shadow(color: Color(hex: 0x2EC4B6).opacity(0.18), radius: 14, y: 7)
        }
    }

    private func drawCloud(ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale: CGFloat) {
        let color = Color.white.opacity(0.86)
        ctx.fill(Path(ellipseIn: CGRect(x: x - 22 * scale, y: y - 10 * scale, width: 32 * scale, height: 22 * scale)), with: .color(color))
        ctx.fill(Path(ellipseIn: CGRect(x: x - 8 * scale, y: y - 18 * scale, width: 34 * scale, height: 28 * scale)), with: .color(color))
        ctx.fill(Path(ellipseIn: CGRect(x: x + 12 * scale, y: y - 9 * scale, width: 28 * scale, height: 20 * scale)), with: .color(color))
    }

    private func drawPlant(ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, sway: CGFloat, kind: Int, scale: CGFloat, color: Color) {
        let s = scale
        let topX = x + sway
        let stemH: CGFloat = (kind == 4 ? 32 : (kind == 2 ? 28 : (kind == 3 ? 16 : 22))) * s

        // Stem
        var stem = Path()
        stem.move(to: CGPoint(x: x, y: y))
        stem.addQuadCurve(to: CGPoint(x: topX, y: y - stemH), control: CGPoint(x: x + sway * 0.4, y: y - stemH * 0.5))
        ctx.stroke(stem, with: .color(Color(hex: 0x2B8A3E)), style: StrokeStyle(lineWidth: 3.0 * s, lineCap: .round))

        switch kind {
        case 3: // Sprout
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 9 * s, y: y - stemH - 4 * s, width: 10 * s, height: 6 * s)), with: .color(color))
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 1 * s, y: y - stemH - 6 * s, width: 10 * s, height: 6 * s)), with: .color(Color(hex: 0x8CE99A)))
        case 1: // Tulip
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 8 * s, y: y - stemH - 11 * s, width: 16 * s, height: 15 * s)), with: .color(color))
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 5 * s, y: y - stemH - 12 * s, width: 10 * s, height: 10 * s)), with: .color(.white.opacity(0.28)))
        case 2: // Sunflower
            for p in 0..<8 {
                let a = Double(p) * .pi / 4.0
                let px = topX + CGFloat(cos(a)) * 8.5 * s
                let py = (y - stemH) + CGFloat(sin(a)) * 8.5 * s
                ctx.fill(Path(ellipseIn: CGRect(x: px - 4.5 * s, y: py - 4.5 * s, width: 9 * s, height: 9 * s)), with: .color(color))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 6 * s, y: y - stemH - 6 * s, width: 12 * s, height: 12 * s)), with: .color(Color(hex: 0x79501F)))
        case 4: // Blossom puff tree
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 14 * s, y: y - stemH - 15 * s, width: 28 * s, height: 22 * s)), with: .color(color.opacity(0.92)))
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 8 * s, y: y - stemH - 22 * s, width: 18 * s, height: 16 * s)), with: .color(color))
        case 5: // Cozy garden lantern
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 14 * s, y: y - stemH - 16 * s, width: 28 * s, height: 28 * s)), with: .radialGradient(
                Gradient(colors: [Color(hex: 0xFFE066).opacity(0.65), .clear]),
                center: CGPoint(x: topX, y: y - stemH - 2 * s), startRadius: 2, endRadius: 14 * s
            ))
            ctx.fill(Path(roundedRect: CGRect(x: topX - 6 * s, y: y - stemH - 9 * s, width: 12 * s, height: 13 * s), cornerRadius: 4), with: .color(Color(hex: 0xFFF3BF)))
        default: // Daisy
            for p in 0..<6 {
                let a = Double(p) * .pi / 3.0
                let px = topX + CGFloat(cos(a)) * 7 * s
                let py = (y - stemH) + CGFloat(sin(a)) * 7 * s
                ctx.fill(Path(ellipseIn: CGRect(x: px - 4 * s, y: py - 4 * s, width: 8 * s, height: 8 * s)), with: .color(.white.opacity(0.95)))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: topX - 4.5 * s, y: y - stemH - 4.5 * s, width: 9 * s, height: 9 * s)), with: .color(color))
        }
    }
}
