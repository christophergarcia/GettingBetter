import Foundation

enum Tracking: String, Codable, CaseIterable {
    case consecutive = "Consecutive time"
    case cumulative = "Cumulative time"
    case gentle = "Streak-free"
}

struct Memory: Codable, Equatable, Identifiable {
    var id = UUID()
    var date = Date()
    var text: String
}

enum Growth {
    static let labels = [
        "Seed", "Sprout", "Daisy", "Tulips", "Butterflies", "Stone path", "Young tree",
        "Bird pond", "Wildflower meadow", "Blossom tree", "Footbridge", "Woodland",
        "Lily garden", "Crystal spring", "Anniversary grove",
    ]
    static let steps: [(Calendar.Component, Int)] = [
        (.hour, 1), (.day, 1), (.day, 3), (.day, 7), (.day, 14), (.month, 1), (.month, 3), (.month, 6),
        (.year, 1), (.year, 2), (.year, 3), (.year, 5), (.year, 10), (.year, 20),
    ]
    static func stage(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        steps.prefix { part, value in
            (calendar.date(byAdding: part, value: value, to: start) ?? .distantFuture) <= end
        }.count
    }
}

extension RecoveryGoal {
    var tracking: Tracking { mode ?? (category.sensitive ? .gentle : .consecutive) }
    var accumulated: TimeInterval { bankedSeconds ?? Double(bankedDays) * 86400 }
    func gardenStart(calendar: Calendar = .current) -> Date {
        if includesTime { return startDate.addingTimeInterval(-accumulated) }
        let bank = Int(accumulated / 86400)
        let day = calendar.date(byAdding: .day, value: -bank, to: startDate) ?? startDate
        return day.addingTimeInterval(-accumulated.truncatingRemainder(dividingBy: 86400))
    }
    func stage(at now: Date) -> Int {
        let legacy = Growth.steps.enumerated().filter { i, _ in
            [1, 1, 3, 7, 14, 30, 90, 180, 365, 730, 1095, 1825, 3650, 7300][i] <= longestRunDays
        }.count
        return max(preservedStage ?? legacy, Growth.stage(from: gardenStart(), to: now))
    }
    func years(at now: Date) -> Int {
        max(preservedYears ?? 0, Calendar.current.dateComponents([.year], from: gardenStart(), to: now).year ?? 0)
    }
    mutating func preserve(at now: Date) {
        preservedStage = stage(at: now)
        preservedYears = years(at: now)
    }
    mutating func restart(at date: Date, trigger: String, kindness: String) {
        guard date >= startDate else { return }
        preserve(at: date)
        let days = currentDays(now: date)
        bankedSeconds = accumulated + elapsedInterval(now: date)
        bankedDays += days
        longestRunDays = max(days, longestRunDays)
        slips.insert(
            SlipReflection(
                id: UUID(), date: date, daysBeforeSlip: days, triggerNote: trigger,
                compassionateNote: kindness, previousStart: startDate, previousIncludedTime: includesTime), at: 0)
        startDate = date
        includesTime = true
    }
}
