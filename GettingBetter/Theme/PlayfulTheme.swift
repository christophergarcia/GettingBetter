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

enum Holiday: String {
    case ordinary, christmas, newYear, halloween, thanksgiving

    enum Visitor: String {
        case rabbit = "Rabbit", snowman = "Snowman", turkey = "Turkey"
    }

    var visitor: Visitor {
        switch self {
        case .christmas: .snowman
        case .thanksgiving: .turkey
        case .ordinary, .newYear, .halloween: .rabbit
        }
    }

    static func week(containing date: Date, calendar local: Calendar = .current) -> Holiday {
        // Gregorian holiday dates, with the user's time zone and first day of the week.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = local.timeZone
        calendar.firstWeekday = local.firstWeekday
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return .ordinary }

        // Walking calendar days handles December/January and daylight-saving boundaries.
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: week.start) else { continue }
            let parts = calendar.dateComponents([.month, .day, .weekday, .weekdayOrdinal], from: day)
            switch (parts.month, parts.day) {
            case (12, 25): return .christmas
            case (1, 1): return .newYear
            case (10, 31): return .halloween
            case (11, _) where parts.weekday == 5 && parts.weekdayOrdinal == 4: return .thanksgiving
            default: continue
            }
        }
        return .ordinary
    }

    struct Palette {
        let fern, berry, paper, card: UInt32
        static let practiceTint = 0.11
        static let bannerTint = 0.09

        func practiceInk(_ exercise: Exercise, dark: Bool) -> UInt32 {
            switch exercise {
            case .breathe, .mindful, .plan: fern
            case .urge, .reframe, .letter: dark ? 0x99CEFF : 0x245D94
            case .ground, .muscles: dark ? 0xCFB8FF : 0x6E4D98
            case .halt, .kind: berry
            case .activity, .gratitude: dark ? 0xFFD495 : 0x8E5112
            }
        }
    }

    func palette(dark: Bool) -> Palette? {
        switch self {
        case .ordinary: return nil
        case .christmas:
            return dark
                ? Palette(fern: 0x93D7A9, berry: 0xF29991, paper: 0x0D1817, card: 0x1C2D2B)
                : Palette(fern: 0x16634E, berry: 0x943952, paper: 0xF1F5F2, card: 0xFFFFFF)
        case .newYear:
            return dark
                ? Palette(fern: 0xB5C6F2, berry: 0xE9C584, paper: 0x191E30, card: 0x272E45)
                : Palette(fern: 0x455888, berry: 0x81511B, paper: 0xF2F4FC, card: 0xFDFDFF)
        case .halloween:
            return dark
                ? Palette(fern: 0xD5B0E0, berry: 0xF5AD79, paper: 0x281D30, card: 0x392C42)
                : Palette(fern: 0x694978, berry: 0x973F18, paper: 0xF8F0F5, card: 0xFFFCFA)
        case .thanksgiving:
            return dark
                ? Palette(fern: 0xC8CE92, berry: 0xEAAC85, paper: 0x282219, card: 0x3A3124)
                : Palette(fern: 0x59632F, berry: 0x91462C, paper: 0xFBF0DE, card: 0xFFFCF5)
        }
    }
}

enum HomeSpace: String, CaseIterable {
    case garden, wilderness, coastal, minimal

    var name: String {
        switch self {
        case .garden: "Garden"
        case .wilderness: "Wilderness"
        case .coastal: "Coastal"
        case .minimal: "Minimal"
        }
    }

    var tab: String {
        switch self {
        case .garden: "Garden"
        case .wilderness: "Retreat"
        case .coastal: "Coast"
        case .minimal: "Overview"
        }
    }

    var home: String {
        switch self {
        case .garden: "My garden"
        case .wilderness: "My retreat"
        case .coastal: "My coast"
        case .minimal: "Overview"
        }
    }

    var icon: String {
        switch self {
        case .garden: "leaf.fill"
        case .wilderness: "mountain.2"
        case .coastal: "water.waves"
        case .minimal: "rectangle.grid.1x2"
        }
    }

    var collection: String { self == .minimal ? "Milestones" : "Collection" }
    var supportIcon: String { "lifepreserver" }

    // All spaces use the existing preserved stages, including after a restart.
    static let coast = [
        "Lighthouse", "Tide pools", "Gulls", "Beach grass", "Starfish", "Shore crab", "Jetty",
        "Sailboat", "Harbor seal", "Keeper’s cottage", "Sea stacks", "Buoys", "Clifftop pines",
        "Fishing fleet", "Harbor lights",
    ]
    static let trail = [
        "Campfire", "Trail markers", "Pine sapling", "Firewood", "Porch lantern", "Deer",
        "Fishing dock", "Eagle", "Canoe", "Lakeside cabin", "Black bear", "Pine forest",
        "Lookout tower", "Northern lights", "Summit beacon",
    ]
    static let milestones = [
        "First step", "One hour", "One day", "Three days", "One week", "Two weeks", "One month",
        "Three months", "Six months", "One year", "Two years", "Three years", "Five years",
        "Ten years", "Twenty years",
    ]

    func labels(streakFree: Bool) -> [String] {
        switch self {
        case .garden: Growth.labels
        case .wilderness: Self.trail
        case .coastal: Self.coast
        case .minimal: streakFree ? ["Growing at my pace"] : Self.milestones
        }
    }

    func palette(holiday: Holiday, dark: Bool) -> Holiday.Palette {
        switch self {
        case .garden:
            holiday.palette(dark: dark) ?? (dark
                ? .init(fern: 0x82DDC3, berry: 0xF8A6B7, paper: 0x101B1A, card: 0x1C2B29)
                : .init(fern: 0x116553, berry: 0x973959, paper: 0xF3F6F1, card: 0xFFFFFF))
        case .wilderness:
            dark
                ? .init(fern: 0xA5D7C1, berry: 0xF3B377, paper: 0x101E21, card: 0x1C3032)
                : .init(fern: 0x1B5146, berry: 0x934520, paper: 0xF1F3EF, card: 0xFFFFFF)
        case .coastal:
            dark
                ? .init(fern: 0x83DFEB, berry: 0xFFB28F, paper: 0x0D1B29, card: 0x172C3C)
                : .init(fern: 0x07566B, berry: 0x953C27, paper: 0xEFF6F7, card: 0xFFFFFF)
        case .minimal:
            dark
                ? .init(fern: 0xB6CDF8, berry: 0xDEE4F0, paper: 0x101318, card: 0x1D2129)
                : .init(fern: 0x34598B, berry: 0x263245, paper: 0xF2F4F7, card: 0xFFFFFF)
        }
    }
}

struct AppClock: Equatable {
    let locale: Locale
    let time: Date.FormatStyle
    let dateAndTime: Date.FormatStyle

    init(locale: Locale) {
        var components = Locale.Components(locale: locale)
        components.hourCycle = .oneToTwelve
        self.locale = Locale(components: components)
        time = Date.FormatStyle(date: .omitted, time: .shortened, locale: self.locale)
        dateAndTime = Date.FormatStyle(date: .long, time: .shortened, locale: self.locale)
    }

    func reminderTime(hour: Int) -> String {
        // A repeating reminder is a wall-clock hour. Keep it independent of dates and time zone changes.
        var style = time
        style.timeZone = .gmt
        return Date(timeIntervalSinceReferenceDate: TimeInterval(hour * 3600)).formatted(style)
    }
}

#if canImport(UIKit)
    extension EnvironmentValues {
        @Entry var homeSpace = HomeSpace.garden
        @Entry var holiday = Holiday.ordinary
        var appClock: AppClock { AppClock(locale: locale) }
    }

    struct HolidayTheme: ViewModifier {
        let space: HomeSpace
        @Environment(\.calendar) private var calendar
        @Environment(\.colorScheme) private var scheme
        @Environment(\.scenePhase) private var phase
        @State private var today = Date()

        private var holiday: Holiday {
            #if targetEnvironment(simulator)
                if let preview = ProcessInfo.processInfo.environment["GARDEN_TEST_HOLIDAY"],
                    let holiday = Holiday(rawValue: preview)
                {
                    return holiday
                }
            #endif
            return Holiday.week(containing: today, calendar: calendar)
        }

        func body(content: Content) -> some View {
            let current = holiday
            let palette = space.palette(holiday: current, dark: scheme == .dark)
            content
                .tint(Color(hex: palette.fern))
                .fontDesign(space == .garden ? .rounded : .default)
                .environment(\.homeSpace, space)
                .environment(\.holiday, current)
                .onReceive(
                    NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
                ) { _ in
                    today = Date()
                }
                .onChange(of: phase) { _, phase in
                    if phase == .active { today = Date() }
                }
        }
    }

    private struct GardenColor: ShapeStyle, Hashable {
        let key: KeyPath<Holiday.Palette, UInt32> & Sendable
        func resolve(in environment: EnvironmentValues) -> Color.Resolved {
            let palette = environment.homeSpace.palette(
                holiday: environment.holiday, dark: environment.colorScheme == .dark)
            return Color(hex: palette[keyPath: key]).resolve(in: environment)
        }
    }

    extension Color {
        static let fern = Color(GardenColor(key: \.fern))
        static let paper = Color(GardenColor(key: \.paper))
        static let berry = Color(GardenColor(key: \.berry))
        static let cardSurface = Color(GardenColor(key: \.card))
    }
#else
    extension Color {
        static let cardSurface = Color.white
    }
#endif

#if canImport(UIKit)
    // Only the dedication observes this. If the modifier read it, reaching either end
    // of a list would update every visible row while the list is still moving.
    @MainActor @Observable private final class DedicationState {
        enum Position { case top, middle, lastItem, footer }
        var position = Position.middle
    }

    private struct Dedication: View {
        let state: DedicationState
        let settled: (DedicationState.Position) -> Void
        @ScaledMetric(relativeTo: .caption2) private var lineHeight: CGFloat = 14
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(Journal.self) private var journal

        var body: some View {
            let position = state.position
            let quiet = reduceMotion || journal.data.quiet
            let showFooter = position == .footer
            // Reserve a line without exposing invisible text to the accessibility inspector.
            Color.clear
                .frame(height: lineHeight + 16)
                .overlay {
                    if showFooter {
                        Text(verbatim: "♥︎ for mom and nick")
                            .font(.caption2).foregroundStyle(Color.fern)
                            .accessibilityLabel(Text(verbatim: "for mom and nick"))
                            .transition(.opacity)
                    }
                }
                .animation(quiet ? nil : .easeInOut(duration: 0.25), value: showFooter)
                .allowsHitTesting(false)
                .task(id: position) {
                    guard position == .lastItem || position == .top else { return }
                    try? await Task.sleep(for: .milliseconds(80))
                    if !Task.isCancelled { settled(position) }
                }
        }
    }

    private struct ScrollDedication: ViewModifier {
        private typealias Position = DedicationState.Position

        var isList = false
        var onPhaseChange: ((ScrollPhase) -> Void)?
        @State private var hasFooterSpace = false
        @State private var state = DedicationState()

        private func position(for geometry: ScrollGeometry) -> Position {
            let offset = geometry.contentOffset.y + geometry.contentInsets.top
            let visibleBottom = geometry.visibleRect.maxY - geometry.contentInsets.bottom
            let remaining = geometry.contentSize.height - visibleBottom
            // A page that fits can still bounce past its end.
            if offset <= 1 || offset + remaining <= 1 { return .top }
            if remaining > 1 { return .middle }
            if hasFooterSpace { return .footer }
            return remaining >= -1 ? .lastItem : .middle
        }

        @ViewBuilder private func scrollingContent(_ content: Content) -> some View {
            if !isList {
                content
                    .onScrollPhaseChange { _, phase, context in
                        onPhaseChange?(phase)
                        // Never change the scroll range during a drag, deceleration or bounce.
                        guard phase == .idle else { return }
                        switch position(for: context.geometry) {
                        case .top: hasFooterSpace = false
                        case .lastItem: hasFooterSpace = true
                        default: break
                        }
                    }
                    .onScrollGeometryChange(for: Bool.self) { geometry in
                        hasFooterSpace && position(for: geometry) == .footer
                    } action: { _, atFooter in
                        state.position = atFooter ? .footer : .middle
                    }
            } else {
                // Lists don't reliably report the idle phase. Wait for the last row to settle.
                content
                    .onScrollGeometryChange(for: Position.self) { geometry in
                        let next = position(for: geometry)
                        // Ignore ordinary scrolling between the top and the last row.
                        return next == .top && !hasFooterSpace ? .middle : next
                    } action: { _, next in
                        state.position = next
                    }
            }
        }

        func body(content: Content) -> some View {
            scrollingContent(content)
                .contentMargins(.bottom, hasFooterSpace ? 180 : nil, for: .scrollContent)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // Keep the scroll range stable when the dedication appears.
                    Dedication(state: state) { position in
                        // Changing this space lays out the list again, so only do it at rest.
                        hasFooterSpace = position == .lastItem
                    }
                }
        }
    }
#endif

extension View {
    /// Hardware-cached rounded-rect card surface. Applying shadow to the shape
    /// rather than the whole subtree avoids offscreen alpha-mask passes during
    /// sheet presentations and 120Hz ProMotion scrolling.
    func cardBackground(cornerRadius: CGFloat = 24, shadowRadius: CGFloat = 8, shadowY: CGFloat = 3) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    Color.cardSurface.shadow(
                        .drop(color: .black.opacity(0.035), radius: shadowRadius, x: 0, y: shadowY)))
        }
    }

    func panel() -> some View {
        self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground(cornerRadius: 24, shadowRadius: 5, shadowY: 2)
    }

    #if canImport(UIKit)
        func gardenProminentButton() -> some View {
            // The holiday accents become pale in dark mode, so use the paper color for contrast.
            foregroundStyle(Color.paper)
                .buttonStyle(.borderedProminent)
        }

        /// Shared multiline/single-line input styling outside native Form/List rows.
        func roundedInput() -> some View {
            self.textFieldStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    Color.fern.opacity(0.055),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }

        @ViewBuilder func fixedNavigationBar() -> some View {
            #if compiler(>=6.4)
                if #available(iOS 27, *) {
                    toolbarMinimizationBehavior(.never, for: .navigationBar)
                } else {
                    self
                }
            #else
                self
            #endif
        }

        func paperNavBar(onPhaseChange: ((ScrollPhase) -> Void)? = nil) -> some View {
            self.background(Color.paper.ignoresSafeArea())
                .modifier(ScrollDedication(onPhaseChange: onPhaseChange))
        }

        func paperList() -> some View {
            self.scrollContentBackground(.hidden)
                .background(Color.paper.ignoresSafeArea())
                .modifier(ScrollDedication(isList: true))
        }
    #endif
}

/// Local visual choices, independent of recovery dates and the synced journal.
struct Scenery: Codable, Equatable {
    enum Sky: String, CaseIterable, Codable {
        case automatic = "Automatic", dawn = "Sunrise", day = "Daylight", dusk = "Sunset", night = "Night"
    }
    enum Weather: String, CaseIterable, Codable {
        case automatic = "Automatic", clear = "Clear", rain = "Rain", fog = "Fog", wind = "Wind", rainbow = "Rainbow"
    }
    enum Flowers: String, CaseIterable, Codable {
        case mixed = "Wildflowers", sun = "Sunflowers", lavender = "Lavender"
    }
    enum Paint: String, CaseIterable, Codable {
        case honey = "Honey", mint = "Seafoam", blue = "Cornflower"
        var color: Int { self == .honey ? 0xFAD79B : self == .mint ? 0x80D6B5 : 0x87BAEF }
    }
    enum Furniture: String, CaseIterable, Codable {
        case none = "None", bench = "Bench", table = "Picnic table"
    }
    var sky = Sky.automatic
    var weather = Weather.automatic
    var flowers = Flowers.mixed
    var paint = Paint.honey
    var furniture = Furniture.none

    func resolved(hour: Int, day: Int) -> Self {
        var result = self
        if sky == .automatic {
            switch hour {
            case 5...6: result.sky = .dawn
            case 7...16: result.sky = .day
            case 17...18: result.sky = .dusk
            default: result.sky = .night
            }
        }
        if weather == .automatic {
            // A repeatable local forecast. A clearing shower can leave a daytime rainbow.
            switch (day * 5 + hour / 3) % 13 {
            case 0, 6: result.weather = .rain
            case 1: result.weather = result.sky == .night ? .clear : .rainbow
            case 3: result.weather = .fog
            case 5, 9: result.weather = .wind
            default: result.weather = .clear
            }
        }
        return result
    }
}

enum GardenAmbience: Equatable {
    case rainDay
    case rainNight
    case sunnyDay
    case autumnDay
    case winterDay
    case clearNight

    case surf, surfNight, wind, fog

    init(space: HomeSpace, season: Int, night: Bool, weather: Scenery.Weather) {
        if weather == .wind { self = .wind; return }
        if weather == .fog { self = .fog; return }
        if space == .coastal && weather != .rain {
            self = night ? .surfNight : .surf
            return
        }
        if weather == .rain {
            self = night ? .rainNight : .rainDay
        } else if night {
            self = .clearNight
        } else if season == 3 {
            self = .autumnDay
        } else if season == 0 {
            self = .winterDay
        } else {
            self = .sunnyDay
        }
    }
}
