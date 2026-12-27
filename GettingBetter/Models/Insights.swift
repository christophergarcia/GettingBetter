import Foundation

/// An immutable snapshot for the chart, comparisons and day picker.
struct Insights {
    enum Trend: Equatable {
        case brighter, steady, heavier
    }

    struct Comparison: Equatable {
        let recent: Double
        let previous: Double
        let recentInterval: Range<Date>
        let previousInterval: Range<Date>
    }

    let entries: [DailyCheckIn]
    let recentMoods: [DailyCheckIn]
    let moodCount: Int
    let hasMood: Bool
    let recentMood: MoodRating?
    let comparison: Comparison?
    let trend: Trend?
    let association: HALTFlag?
    var latestEntryDate: Date? { entries.first?.date }
    private let calendar: Calendar

    init(entries: [DailyCheckIn], now: Date = Date(), calendar: Calendar = .current) {
        self.calendar = calendar
        let sorted = entries.sorted { $0.date > $1.date }
        self.entries = sorted

        let today = calendar.startOfDay(for: now)
        let recentStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let previousStart = calendar.date(byAdding: .day, value: -13, to: today) ?? recentStart
        let previousEnd = recentStart.addingTimeInterval(-1)

        var moods: [DailyCheckIn] = []
        moods.reserveCapacity(min(sorted.count, 60))
        var totalMoods = 0
        var recentTotal = 0, recentCount = 0
        var previousTotal = 0, previousCount = 0
        for entry in sorted {
            guard let mood = entry.mood else { continue }
            totalMoods += 1
            if moods.count < 60 { moods.append(entry) }
            if entry.date >= recentStart && entry.date <= now {
                recentTotal += mood.rawValue
                recentCount += 1
            } else if entry.date >= previousStart && entry.date < recentStart {
                previousTotal += mood.rawValue
                previousCount += 1
            }
        }
        self.recentMoods = moods
        self.moodCount = totalMoods
        self.hasMood = totalMoods > 0

        if recentCount > 0 {
            let average = Double(recentTotal) / Double(recentCount)
            self.recentMood = MoodRating(rawValue: max(1, min(5, Int(average.rounded()))))
        } else if !moods.isEmpty {
            let latest = moods.prefix(5).compactMap { $0.mood.map { Double($0.rawValue) } }
            let average = latest.reduce(0, +) / Double(latest.count)
            self.recentMood = MoodRating(rawValue: max(1, min(5, Int(average.rounded()))))
        } else {
            self.recentMood = nil
        }

        if recentCount > 0 && previousCount > 0 {
            let recent = Double(recentTotal) / Double(recentCount)
            let previous = Double(previousTotal) / Double(previousCount)
            let recentInterval = recentStart < now ? recentStart..<now : recentStart..<recentStart
            let previousInterval = previousStart < previousEnd ? previousStart..<previousEnd : previousStart..<previousStart
            self.comparison = Comparison(
                recent: recent,
                previous: previous,
                recentInterval: recentInterval,
                previousInterval: previousInterval)
            let delta = recent - previous
            if delta >= 0.4 {
                self.trend = .brighter
            } else if delta <= -0.4 {
                self.trend = .heavier
            } else {
                self.trend = .steady
            }
        } else {
            self.comparison = nil
            self.trend = nil
        }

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
