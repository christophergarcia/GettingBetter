import SwiftUI

struct AmbientBackdrop: View {
    var primary: Color = Color(hex: 0xFFE8CC)
    var secondary: Color = Color(hex: 0xD3F9D8)
    var accent: Color = Color(hex: 0xD0EBFF)
    var intensity: Double = 0.65

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let swayA = Float(sin(t * 0.28) * 0.08)
            let swayB = Float(cos(t * 0.22) * 0.08)

            ZStack {
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: [
                        [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                        [0.0, 0.5 + swayA], [0.5 + swayB, 0.5 - swayA], [1.0, 0.5 - swayB],
                        [0.0, 1.0], [0.5, 1.0], [1.0, 1.0]
                    ],
                    colors: [
                        PlayfulTheme.canvasWarm,
                        primary.opacity(intensity * 0.55),
                        accent.opacity(intensity * 0.55),
                        secondary.opacity(intensity * 0.45),
                        PlayfulTheme.canvasSoft,
                        primary.opacity(intensity * 0.40),
                        accent.opacity(intensity * 0.50),
                        secondary.opacity(intensity * 0.55),
                        PlayfulTheme.canvasWarm
                    ]
                )

                // Soft drifting sunlit bokeh bubbles
                Canvas { ctx, size in
                    let specs: [(Double, Double, CGFloat, Double, Double)] = [
                        (0.14, 0.18, 42, 0.19, 0.0),
                        (0.84, 0.16, 56, 0.15, 1.4),
                        (0.76, 0.72, 64, 0.13, 2.7),
                        (0.18, 0.78, 48, 0.17, 4.1),
                        (0.50, 0.11, 28, 0.24, 5.2),
                        (0.88, 0.45, 34, 0.21, 3.3),
                        (0.08, 0.48, 30, 0.23, 2.0)
                    ]
                    for (bx, by, r, speed, offset) in specs {
                        let cx = size.width * bx + CGFloat(sin(t * speed + offset) * 14)
                        let cy = size.height * by + CGFloat(cos(t * speed * 0.8 + offset) * 18)
                        let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                        ctx.fill(
                            Path(ellipseIn: rect),
                            with: .radialGradient(
                                Gradient(colors: [
                                    .white.opacity(0.42),
                                    primary.opacity(0.10),
                                    .clear
                                ]),
                                center: CGPoint(x: cx - r * 0.22, y: cy - r * 0.22),
                                startRadius: 2,
                                endRadius: r
                            )
                        )
                    }
                }
            }
            .animation(.easeInOut(duration: 1.2), value: primary)
            .animation(.easeInOut(duration: 1.2), value: secondary)
            .animation(.easeInOut(duration: 1.2), value: accent)
        }
        .ignoresSafeArea()
    }
}
