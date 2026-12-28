import SwiftUI
import WidgetKit

private struct GardenEntry: TimelineEntry {
    let date = Date()
}

private struct GardenProvider: TimelineProvider {
    func placeholder(in context: Context) -> GardenEntry { GardenEntry() }

    func getSnapshot(in context: Context, completion: @escaping (GardenEntry) -> Void) {
        completion(GardenEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GardenEntry>) -> Void) {
        completion(Timeline(entries: [GardenEntry()], policy: .never))
    }
}

private enum Shortcut: String, CaseIterable {
    case relax, checkin, memory

    var url: URL { URL(string: "gettingbetter://\(rawValue)")! }

    var symbol: String {
        switch self {
        case .relax: "leaf.fill"
        case .checkin: "checkmark.circle.fill"
        case .memory: "mic.fill"
        }
    }

    func title(spanish: Bool) -> String {
        switch self {
        case .relax: spanish ? "Relájate" : "Relax"
        case .checkin: spanish ? "Registro" : "Check in"
        case .memory: spanish ? "Recuerdo" : "Memory"
        }
    }
}

private struct GardenShortcuts: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.locale) private var locale

    var body: some View {
        let spanish = locale.language.languageCode?.identifier == "es"
        Group {
            switch family {
            case .accessoryCircular:
                Image(systemName: Shortcut.relax.symbol)
                    .font(.title2)
                    .accessibilityLabel(Shortcut.relax.title(spanish: spanish))
                    .widgetURL(Shortcut.relax.url)
            case .accessoryRectangular:
                HStack {
                    ForEach(Shortcut.allCases, id: \.self) { action in
                        Link(destination: action.url) {
                            Image(systemName: action.symbol)
                                .font(.title3)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .accessibilityLabel(action.title(spanish: spanish))
                        }
                    }
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    Label(spanish ? "Un momento para ti" : "A moment for you", systemImage: "sun.max.fill")
                        .font(.headline)
                    HStack(spacing: 6) {
                        ForEach(Shortcut.allCases, id: \.self) { action in
                            Link(destination: action.url) {
                                VStack(spacing: 6) {
                                    Image(systemName: action.symbol).font(.title2)
                                    Text(action.title(spanish: spanish)).font(.caption.bold())
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(.primary.opacity(0.07), in: .rect(cornerRadius: 16))
                            }
                        }
                    }
                }
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(colors: [.green.opacity(0.2), .yellow.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct GardenWidget: Widget {
    var body: some WidgetConfiguration {
        let spanish = Locale.current.language.languageCode?.identifier == "es"
        return StaticConfiguration(kind: "GardenShortcuts", provider: GardenProvider()) { _ in
            GardenShortcuts()
        }
        .configurationDisplayName(Text(spanish ? "Una pausa" : "Take a pause"))
        .description(Text(spanish ? "Relájate, haz un registro o guarda un recuerdo." : "Relax, check in or save a memory."))
        .supportedFamilies([.systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct RecoveryEntry: TimelineEntry {
    let date: Date
    let clock: RecoveryClock?

    static var sample: Self {
        let now = Date()
        return Self(date: now, clock: RecoveryClock(start: now.addingTimeInterval(-28 * 86400), includesTime: false))
    }
}

private struct RecoveryProvider: TimelineProvider {
    func placeholder(in context: Context) -> RecoveryEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (RecoveryEntry) -> Void) {
        completion(context.isPreview ? .sample : RecoveryEntry(date: Date(), clock: RecoveryClock.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RecoveryEntry>) -> Void) {
        var date = Date()
        guard let clock = RecoveryClock.load() else {
            completion(Timeline(entries: [RecoveryEntry(date: date, clock: nil)], policy: .after(date.addingTimeInterval(1800))))
            return
        }
        var entries: [RecoveryEntry] = []
        repeat {
            entries.append(RecoveryEntry(date: date, clock: clock))
            let reading = clock.reading(at: date)
            if reading.unit == .days || reading.next <= date { break }
            date = reading.next
        } while entries.count < 90
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private struct RecoveryView: View {
    let entry: RecoveryEntry
    @Environment(\.locale) private var locale

    var body: some View {
        let spanish = locale.language.languageCode?.identifier == "es"
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: "leaf.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .widgetAccentable()
                .accessibilityHidden(true)
            Spacer(minLength: 2)
            if let clock = entry.clock {
                let reading = clock.reading(at: entry.date)
                if reading.value == 0 {
                    Text(spanish ? "Empezando" : "Just beginning").font(.title3.bold())
                } else {
                    Text(reading.value, format: .number)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .lineLimit(1)
                    Text(unit(reading.unit, singular: reading.value == 1, spanish: spanish))
                        .font(.headline)
                }
            } else {
                Text(spanish ? "Un día a la vez" : "One day at a time").font(.headline)
            }
        }
        .minimumScaleFactor(0.65)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .privacySensitive()
        .containerBackground(for: .widget) {
            LinearGradient(colors: [.green.opacity(0.2), .yellow.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private func unit(_ unit: RecoveryClock.Unit, singular: Bool, spanish: Bool) -> String {
        switch unit {
        case .days: spanish ? (singular ? "día" : "días") : (singular ? "day" : "days")
        case .hours: spanish ? (singular ? "hora" : "horas") : (singular ? "hour" : "hours")
        case .minutes: spanish ? (singular ? "minuto" : "minutos") : (singular ? "minute" : "minutes")
        }
    }
}

private struct RecoveryWidget: Widget {
    var body: some WidgetConfiguration {
        let spanish = Locale.current.language.languageCode?.identifier == "es"
        return StaticConfiguration(kind: RecoveryClock.kind, provider: RecoveryProvider()) { entry in
            RecoveryView(entry: entry)
        }
        .configurationDisplayName(Text(spanish ? "Tiempo de recuperación" : "Recovery time"))
        .description(Text(spanish ? "Muestra el tiempo de tu proceso activo." : "See time on your active journey."))
        .supportedFamilies([.systemSmall])
    }
}

@main
struct GardenWidgets: WidgetBundle {
    var body: some Widget {
        GardenWidget()
        #if !LOCAL_ONLY
        RecoveryWidget()
        #endif
    }
}
