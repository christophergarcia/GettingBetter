import Foundation

struct RecoveryClock: Codable, Equatable {
    static let kind = "RecoveryTime"
    let start: Date
    let includesTime: Bool

    enum Unit { case minutes, hours, days }

    func reading(at date: Date, calendar: Calendar = .current) -> (value: Int, unit: Unit, next: Date) {
        let elapsed = max(0, date.timeIntervalSince(start))
        if includesTime && date < (calendar.date(byAdding: .day, value: 1, to: start) ?? start) {
            let step: TimeInterval = elapsed < 3600 ? 60 : 3600
            let count = Int(elapsed / step)
            return (count, step == 60 ? .minutes : .hours, start.addingTimeInterval(Double(count + 1) * step))
        }
        let base = includesTime ? start : calendar.startOfDay(for: start)
        let days = max(0, calendar.dateComponents([.day], from: base, to: date).day ?? 0)
        let next = calendar.date(byAdding: .day, value: days + 1, to: base) ?? date.addingTimeInterval(3600)
        return (days, .days, next)
    }

    #if os(iOS)
    static var file: URL? {
        #if LOCAL_ONLY
        return nil
        #else
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.cmgarcia.gettingbetter")?
            .appendingPathComponent("RecoveryClock.json")
        #endif
    }

    static func load() -> Self? {
        guard let file, let bytes = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: bytes)
    }
    #endif
}
