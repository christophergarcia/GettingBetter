import SwiftUI

struct SpacePicker: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Choose your space")).font(.title.bold())
                .accessibilityAddTraits(.isHeader)
            Text(L("Switch anytime in Settings. Your progress stays with you."))
                .foregroundStyle(Color.primary.opacity(contrast == .increased ? 1 : 0.78)).font(.subheadline)
            ForEach(HomeSpace.allCases, id: \.self) { space in
                choice(space)
            }
        }
    }

    private func choice(_ space: HomeSpace) -> some View {
        let selected = journal.space == space
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return Button {
            journal.space = space
        } label: {
            layout {
                SpaceArt(space: space)
                    .frame(width: 93, height: 76)
                    .background(space == .garden ? Color(hex: 0xFFF4E3) : Color.clear)
                    .clipShape(.rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L(space.name)).font(.headline)
                        Text(L(space.summary)).font(.subheadline)
                            .foregroundStyle(Color.primary.opacity(contrast == .increased ? 1 : 0.78))
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Color.fern : Color.secondary)
                        .font(.title3)
                        .accessibilityHidden(true)
                }
            }
            .padding(11)
            .background(Color.cardSurface, in: .rect(cornerRadius: 19))
            .overlay {
                RoundedRectangle(cornerRadius: 19)
                    .strokeBorder(
                        selected ? Color.fern : Color.primary.opacity(contrast == .increased ? 0.55 : 0.1),
                        lineWidth: selected ? 2 : 1)
            }
            .contentShape(.rect(cornerRadius: 19))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L(space.name))
        .accessibilityValue(L(space.summary))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("space-" + space.rawValue)
    }
}

private extension HomeSpace {
    var summary: String {
        switch self {
        case .garden: "Grow flowers and meet seasonal visitors."
        case .wilderness: "Tend a fire and build a lakeside retreat."
        case .coastal: "Light a lighthouse and watch the tide roll in."
        case .minimal: "See your time and milestones at a glance."
        }
    }
}

/// Static illustrations keep the picker lightweight. A share card uses this same
/// artwork, never a snapshot of a private journal or its keepsakes.
struct SpaceArt: View {
    let space: HomeSpace

    var body: some View {
        switch space {
        case .garden: GardenArt()
        case .wilderness: mountainLake
        case .coastal: coastline
        case .minimal: marker
        }
    }

    private var coastline: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            let sky = Gradient(colors: [Color(hex: 0x649CBF), Color(hex: 0xFFD7A4)])
            c.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.64)))
            c.fill(
                Path(ellipseIn: CGRect(x: w * 0.59, y: h * 0.23, width: h * 0.28, height: h * 0.28)),
                with: .color(Color(hex: 0xFFF2BC)))
            func shape(_ color: UInt32, _ points: [(CGFloat, CGFloat)]) {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0 * w, y: $0.1 * h) })
                path.closeSubpath()
                c.fill(path, with: .color(Color(hex: color)))
            }
            shape(0x207E94, [(0, 0.61), (1, 0.61), (1, 1), (0, 1)])
            shape(0x244859, [(0, 0.57), (0.34, 0.52), (0.52, 0.58), (0.65, 0.78), (0, 0.86)])
            shape(0xFFF8DF, [(0.21, 0.58), (0.26, 0.19), (0.36, 0.19), (0.41, 0.58)])
            shape(0xD7523D, [(0.227, 0.45), (0.24, 0.34), (0.38, 0.34), (0.393, 0.45)])
            shape(0x1B394C, [(0.2, 0.21), (0.31, 0.09), (0.42, 0.21)])
            shape(0xF6AC4E, [(0.26, 0.22), (0.36, 0.22), (0.36, 0.29), (0.26, 0.29)])
            shape(0x5FD0CB, [(0, 0.76), (0.34, 0.72), (0.74, 0.82), (1, 0.74), (1, 1), (0, 1)])
            shape(0xF9F6DB, [(0.42, 0.87), (0.72, 0.91), (1, 0.82), (0.75, 0.95)])
        }
    }

    private var mountainLake: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            let sky = Gradient(colors: [Color(hex: 0x396381), Color(hex: 0xF7B476), Color(hex: 0xFFF2B9)])
            c.fill(Path(CGRect(origin: .zero, size: size)),
                   with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.62)))
            let radius = min(w, h) * 0.117
            c.fill(Path(ellipseIn: CGRect(x: w * 0.68 - radius, y: h * 0.32 - radius,
                                           width: radius * 2, height: radius * 2)), with: .color(Color(hex: 0xFFEBAD)))
            func polygon(_ color: UInt32, _ points: [(CGFloat, CGFloat)]) {
                var shape = Path()
                shape.addLines(points.map { CGPoint(x: $0.0 * w, y: $0.1 * h) })
                shape.closeSubpath()
                c.fill(shape, with: .color(Color(hex: color)))
            }
            polygon(0x587187, [(0,0.47),(0.33,0.2),(0.58,0.45),(0.81,0.31),(1,0.48),(1,0.7),(0,0.7)])
            polygon(0x37566A, [(0.33,0.2),(0.59,0.45),(0.45,0.52),(0.39,0.37)])
            polygon(0xFFE5C3, [(0.19,0.315),(0.33,0.2),(0.47,0.335),(0.35,0.29),(0.32,0.335),(0.29,0.28)])
            polygon(0x264857, [(0,0.35),(0.59,0.59),(1,0.39),(1,0.7),(0,0.7)])
            let water = Gradient(colors: [Color(hex: 0x8BABB0), Color(hex: 0x275064)])
            c.fill(Path(CGRect(x: 0, y: h * 0.61, width: w, height: h * 0.39)),
                   with: .linearGradient(water, startPoint: CGPoint(x: 0, y: h * 0.61), endPoint: CGPoint(x: 0, y: h)))
            for i in 0..<13 {
                let x = 0.68 + 0.04 * sin(CGFloat(i) * 3)
                let y = 0.63 + CGFloat(i) * 0.025
                let length = 0.065 - CGFloat(i) * 0.003
                polygon(0xF6CB90, [(x-length,y),(x+length,y),(x,y+0.012)])
            }
            polygon(0x122F35, [(0,0.48),(0.45,0.67),(0.58,0.73),(0,0.9)])
            polygon(0x122F35, [(1,0.47),(0.77,0.64),(1,0.68)])
            polygon(0x102933, [(0,0.81),(0.31,0.92),(0.65,0.98),(1,0.79),(1,1),(0,1)])
            for (x, y, height) in [(0.04, 0.86, 0.77), (0.16, 0.81, 0.5), (0.29, 0.79, 0.34),
                                    (0.93, 0.92, 0.7), (0.8, 0.96, 0.34), (0.43, 0.74, 0.22)] as [(CGFloat, CGFloat, CGFloat)] {
                for i in 0..<4 {
                    let top = y - height * (1 - CGFloat(i) * 0.2)
                    let half = (0.08 + CGFloat(i) * 0.035) * height * h / w
                    polygon(0x102933, [(x,top),(x-half,top+height*0.4),(x+half,top+height*0.4)])
                }
            }
        }
    }

    private var marker: some View {
        Canvas { c, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(center.x, center.y) * 0.73
            c.translateBy(x: center.x, y: center.y)
            for i in 0..<48 {
                var mark = Path()
                mark.move(to: CGPoint(x: 0, y: -r))
                mark.addLine(to: CGPoint(x: 0, y: -r * (i % 4 == 0 ? 0.78 : 0.88)))
                c.stroke(mark, with: .color(Color(hex: i < 34 ? 0xE3EDFF : 0x637894)), lineWidth: r * 0.048)
                c.rotate(by: .degrees(7.5))
            }
            var tick = Path()
            tick.addLines([CGPoint(x: -r*0.32, y: 0), CGPoint(x: -r*0.09, y: r*0.23),
                           CGPoint(x: r*0.36, y: -r*0.22)])
            c.stroke(tick, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.1, lineCap: .round, lineJoin: .round))
        }
        .background(Color(hex: 0x25364D))
    }
}
