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
    var revisitOnThisDay: Bool?
    var voiceNote: Data?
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

struct ReminderScheduleKey: Equatable {
    let id: UUID
    let startDate: Date
    let includesTime: Bool
    let tracking: Tracking
    let bankedSeconds: Double?
    let bankedDays: Int

    init(_ goal: RecoveryGoal) {
        id = goal.id
        startDate = goal.startDate
        includesTime = goal.includesTime
        tracking = goal.tracking
        bankedSeconds = goal.bankedSeconds
        bankedDays = goal.bankedDays
    }
}

extension Growth {
    static func milestoneDates(
        for goals: [RecoveryGoal], after now: Date = Date(), calendar: Calendar = .current
    ) -> [Date] {
        let dates = goals.filter { $0.tracking != .gentle }.flatMap { goal in
            steps.compactMap { part, value -> Date? in
                let raw = calendar.date(byAdding: part, value: value, to: goal.gardenStart(calendar: calendar))
                guard let raw else { return nil }
                if !goal.includesTime {
                    // Schedule date-only milestones at 10:00 local time instead of midnight.
                    var parts = calendar.dateComponents([.year, .month, .day], from: raw)
                    parts.hour = 10
                    parts.minute = 0
                    parts.second = 0
                    return calendar.date(from: parts) ?? raw
                }
                return raw
            }
        }.filter { $0 > now }
        return Array(Set(dates).sorted().prefix(60))
    }
}

private enum DurationFormatters {
    private static let lock = NSLock()
    private static var cachedLocaleID = Locale.current.identifier
    private static var cachedCalendarID = ""
    private static var cachedDay: DateComponentsFormatter?
    private static var cachedTime: DateComponentsFormatter?

    private static func make(units: NSCalendar.Unit, calendar: Calendar) -> DateComponentsFormatter {
        let format = DateComponentsFormatter()
        format.unitsStyle = .full
        format.maximumUnitCount = 3
        format.zeroFormattingBehavior = .dropAll
        format.allowedUnits = units
        format.calendar = calendar
        return format
    }

    static func format(from start: Date, to end: Date, includeTime: Bool, calendar: Calendar) -> String? {
        lock.lock()
        defer { lock.unlock() }
        let localeID = Locale.current.identifier
        let calID = calendar.identifier.debugDescription + calendar.timeZone.identifier
        if cachedLocaleID != localeID || cachedCalendarID != calID {
            cachedLocaleID = localeID
            cachedCalendarID = calID
            cachedDay = nil
            cachedTime = nil
        }
        let formatter: DateComponentsFormatter
        if includeTime {
            let f = cachedTime ?? make(units: [.year, .month, .day, .hour, .minute], calendar: calendar)
            f.calendar = calendar
            cachedTime = f
            formatter = f
        } else {
            let f = cachedDay ?? make(units: [.year, .month, .day], calendar: calendar)
            f.calendar = calendar
            cachedDay = f
            formatter = f
        }
        return formatter.string(from: start, to: end)
    }
}

extension RecoveryGoal {
    func recoveryClock(calendar: Calendar = .current) -> RecoveryClock? {
        guard tracking != .gentle else { return nil }
        let start: Date
        if includesTime {
            start = tracking == .cumulative ? gardenStart(calendar: calendar) : startDate
        } else {
            let base = calendar.startOfDay(for: startDate)
            let days = tracking == .cumulative ? Int(accumulated / 86_400) : 0
            start = calendar.date(byAdding: .day, value: -days, to: base) ?? base
        }
        return RecoveryClock(start: start, includesTime: includesTime)
    }

    func duration(_ now: Date, calendar: Calendar = .current) -> String {
        guard let clock = recoveryClock(calendar: calendar) else { return L("Growing at my pace") }
        if now.timeIntervalSince(clock.start) < 60 || (!includesTime && calendar.isDate(clock.start, inSameDayAs: now)) {
            return L("Just beginning")
        }
        return DurationFormatters.format(from: clock.start, to: now, includeTime: includesTime, calendar: calendar)
            ?? L("Just beginning")
    }
}

extension SafeContact {
    static func dialableNumber(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasLeadingPlus = trimmed.hasPrefix("+")
        let digits = trimmed.filter { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty else { return "" }
        return (hasLeadingPlus ? "+" : "") + digits
    }
}

extension RecoveryGoal {
    private static let maxAccumulated = Date.distantFuture.timeIntervalSince(.distantPast)
    var tracking: Tracking { mode ?? (category.sensitive ? .gentle : .consecutive) }
    var accumulated: TimeInterval {
        // Old records only banked whole days. Reject unrepresentable durations before
        // converting to Int or adding calendar components, leaving the record intact.
        let seconds = bankedSeconds ?? Double(bankedDays) * 86400
        guard (0...Self.maxAccumulated).contains(seconds) else { return 0 }
        return seconds
    }
    func gardenStart(calendar: Calendar = .current) -> Date {
        if includesTime { return startDate.addingTimeInterval(-accumulated) }
        let base = calendar.startOfDay(for: startDate)
        let bank = Int(accumulated / 86400)
        let day = calendar.date(byAdding: .day, value: -bank, to: base) ?? base
        return day.addingTimeInterval(-accumulated.truncatingRemainder(dividingBy: 86400))
    }
    func stage(at now: Date, calendar: Calendar = .current) -> Int {
        let legacy = [1, 1, 3, 7, 14, 30, 90, 180, 365, 730, 1095, 1825, 3650, 7300]
            .prefix { $0 <= longestRunDays }.count
        let stage = max(preservedStage ?? legacy, Growth.stage(from: gardenStart(calendar: calendar), to: now, calendar: calendar))
        return min(stage, Growth.labels.count - 1)
    }
    func years(at now: Date, calendar: Calendar = .current) -> Int {
        let years = calendar.dateComponents([.year], from: gardenStart(calendar: calendar), to: now).year ?? 0
        return max(Int(UInt32(clamping: preservedYears ?? 0)), years)
    }
    mutating func preserve(at now: Date) {
        preservedStage = stage(at: now)
        preservedYears = years(at: now)
    }
    mutating func restart(at date: Date, trigger: String, kindness: String) {
        let effectiveStart = includesTime ? startDate : Calendar.current.startOfDay(for: startDate)
        guard date >= effectiveStart else { return }
        preserve(at: date)
        let days = currentDays(now: date)
        bankedSeconds = min(Self.maxAccumulated, accumulated + elapsedInterval(now: date))
        let (combinedDays, overflow) = bankedDays.addingReportingOverflow(days)
        bankedDays = overflow ? Int.max : combinedDays
        longestRunDays = max(days, longestRunDays)
        slips.insert(
            SlipReflection(
                id: UUID(), date: date, daysBeforeSlip: days, triggerNote: trigger,
                compassionateNote: kindness, previousStart: startDate, previousIncludedTime: includesTime), at: 0)
        startDate = date
        includesTime = true
    }
}
