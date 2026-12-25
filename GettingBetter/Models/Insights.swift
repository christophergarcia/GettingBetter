import Foundation

/// An immutable snapshot for the chart, comparisons and day picker.
struct Insights {
    let entries: [DailyCheckIn]
    let hasMood: Bool
    let comparison: (recent: Double, previous: Double)?
    let association: HALTFlag?
    private let calendar: Calendar

    init(entries: [DailyCheckIn], calendar: Calendar = .current) {
        self.calendar = calendar
        let sorted = entries.sorted { $0.date > $1.date }
        self.entries = sorted
        let ratings: [Double] = sorted.lazy.compactMap(\.mood).prefix(10).map { Double($0.rawValue) }
        hasMood = !ratings.isEmpty
        comparison = ratings.count == 10
            ? (ratings.prefix(5).reduce(0, +) / 5, ratings.suffix(5).reduce(0, +) / 5)
            : nil
        association = Self.association(in: sorted, calendar: calendar)
    }

    func entries(on date: Date) -> ArraySlice<DailyCheckIn> {
        guard let day = calendar.dateInterval(of: .day, for: date) else { return [] }
        // Newest first. Include local midnight and exclude the next day's midnight.
        func firstBefore(_ boundary: Date) -> Int {
            var low = 0
            var high = entries.count
            while low < high {
                let mid = (low + high) / 2
                if entries[mid].date >= boundary { low = mid + 1 } else { high = mid }
            }
            return low
        }
        return entries[firstBefore(day.end)..<firstBefore(day.start)]
    }

    private static func association(in entries: [DailyCheckIn], calendar: Calendar) -> HALTFlag? {
        guard entries.count >= 10 else { return nil }
        var days = Set<Date>()
        var total = 0, count = 0
        var groups: [HALTFlag: (total: Int, count: Int)] = [:]
        for entry in entries {
            guard let level = entry.urgeLevel else { continue }
            if days.count < 5 { days.insert(calendar.startOfDay(for: entry.date)) }
            count += 1
            total += level
            for flag in HALTFlag.allCases where entry.haltFlags.contains(flag) {
                groups[flag, default: (0, 0)].count += 1
                groups[flag, default: (0, 0)].total += level
            }
        }
        guard days.count >= 5 else { return nil }
        return HALTFlag.allCases.first { flag in
            guard let group = groups[flag], group.count >= 5, count - group.count >= 5 else { return false }
            // Deduct one point per rating before division. Adding 1 to an already
            // rounded mean can put an exact one-point difference below the cutoff.
            let adjustedWithFlag = Double(group.total - group.count) / Double(group.count)
            let withoutFlag = Double(total - group.total) / Double(count - group.count)
            return adjustedWithFlag >= withoutFlag
        }
    }
}
