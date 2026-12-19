import Foundation
import SwiftUI

enum RecoveryCategory: String, CaseIterable, Identifiable, Codable {
    case substances = "Substances"
    case alcohol = "Alcohol"
    case nicotine = "Nicotine / Vaping"
    case selfHarm = "Self-Harm"
    case gambling = "Gambling"
    case screens = "Social Media / Screens"
    case eating = "Disordered Eating"
    case habits = "Unhelpful Habit"
    case custom = "Personal Goal"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .substances: return "leaf.fill"
        case .alcohol: return "drop.fill"
        case .nicotine: return "wind"
        case .selfHarm: return "heart.fill"
        case .gambling: return "sparkles"
        case .screens: return "iphone.slash"
        case .eating: return "sun.max.fill"
        case .habits: return "arrow.uturn.up"
        case .custom: return "star.fill"
        }
    }

    var primaryHex: UInt32 {
        switch self {
        case .substances: return 0x2EC4B6
        case .alcohol: return 0x22B8CF
        case .nicotine: return 0x51CF66
        case .selfHarm: return 0xFF6B8A
        case .gambling: return 0xFFA94D
        case .screens: return 0x9775FA
        case .eating: return 0xFAB005
        case .habits: return 0x4DABF7
        case .custom: return 0xF06595
        }
    }

    var secondaryHex: UInt32 {
        switch self {
        case .substances: return 0x8CE99A
        case .alcohol: return 0x74C0FC
        case .nicotine: return 0xB2F2BB
        case .selfHarm: return 0xFFC078
        case .gambling: return 0xFFE066
        case .screens: return 0xD0BFFF
        case .eating: return 0xFFE066
        case .habits: return 0xA5D8FF
        case .custom: return 0xFFDEEB
        }
    }

    var primaryColor: Color { Color(hex: primaryHex) }
    var secondaryColor: Color { Color(hex: secondaryHex) }
    var cardTint: Color { primaryColor.opacity(0.12) }
    var deepTint: Color { primaryColor.mix(with: Color(hex: 0x1E1A32), by: 0.34) }

    var suggestedTitle: String {
        switch self {
        case .substances: return "Substance-free"
        case .alcohol: return "Alcohol-free"
        case .nicotine: return "Nicotine-free"
        case .selfHarm: return "Self-harm free"
        case .gambling: return "Gambling-free"
        case .screens: return "Mindful scrolling"
        case .eating: return "Steady nourishment"
        case .habits: return "Breaking a tough habit"
        case .custom: return "Getting better"
        }
    }
}

struct SlipReflection: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let daysBeforeSlip: Int
    let triggerNote: String
    let compassionateNote: String
    var previousStart: Date?
    var previousIncludedTime: Bool?
}

struct RecoveryGoal: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var category: RecoveryCategory
    var startDate: Date
    var includesTime: Bool
    var bankedDays: Int // Preserved days from before any slip so progress is never erased!
    var longestRunDays: Int
    var slips: [SlipReflection]
    var note: String
    var mode: Tracking?
    var memories: [Memory]?
    var preservedStage: Int?
    var preservedYears: Int?
    var bankedSeconds: Double?

    enum CodingKeys: String, CodingKey {
        case id, title, category, startDate, includesTime, bankedDays, longestRunDays, slips, note, mode, memories, preservedStage, preservedYears, bankedSeconds
    }

    init(
        id: UUID = UUID(),
        title: String,
        category: RecoveryCategory,
        startDate: Date = Date(),
        includesTime: Bool = false,
        bankedDays: Int = 0,
        longestRunDays: Int = 0,
        slips: [SlipReflection] = [],
        note: String = ""
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.startDate = includesTime ? startDate : Calendar.current.startOfDay(for: startDate)
        self.includesTime = includesTime
        self.bankedDays = bankedDays
        self.longestRunDays = longestRunDays
        self.slips = slips
        self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        category = try c.decode(RecoveryCategory.self, forKey: .category)
        startDate = try c.decode(Date.self, forKey: .startDate)
        includesTime = try c.decodeIfPresent(Bool.self, forKey: .includesTime) ?? false
        bankedDays = try c.decodeIfPresent(Int.self, forKey: .bankedDays) ?? 0
        longestRunDays = try c.decodeIfPresent(Int.self, forKey: .longestRunDays) ?? 0
        slips = try c.decodeIfPresent([SlipReflection].self, forKey: .slips) ?? []
        mode = try c.decodeIfPresent(Tracking.self, forKey: .mode)
        memories = try c.decodeIfPresent([Memory].self, forKey: .memories)
        preservedStage = try c.decodeIfPresent(Int.self, forKey: .preservedStage)
        preservedYears = try c.decodeIfPresent(Int.self, forKey: .preservedYears)
        bankedSeconds = try c.decodeIfPresent(Double.self, forKey: .bankedSeconds)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }

    private var anchorDate: Date {
        includesTime ? startDate : Calendar.current.startOfDay(for: startDate)
    }

    func elapsedInterval(now: Date = Date()) -> TimeInterval {
        max(0, now.timeIntervalSince(anchorDate))
    }

    func currentDays(now: Date = Date()) -> Int {
        if includesTime {
            return Int(elapsedInterval(now: now) / 86_400)
        }
        let cal = Calendar.current
        let fromDay = cal.startOfDay(for: startDate)
        let toDay = cal.startOfDay(for: now)
        return max(0, cal.dateComponents([.day], from: fromDay, to: toDay).day ?? 0)
    }

    func calendarParts(now: Date = Date()) -> (years: Int, months: Int, days: Int) {
        let cal = Calendar.current
        let fromDay = cal.startOfDay(for: anchorDate)
        let toDay = cal.startOfDay(for: now)
        guard toDay >= fromDay else { return (0, 0, 0) }
        let comps = cal.dateComponents([.year, .month, .day], from: fromDay, to: toDay)
        return (comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    func ringDisplay(now: Date = Date()) -> (value: String, unit: String) {
        let totalDays = currentDays(now: now)
        let parts = calendarParts(now: now)
        if parts.years >= 1 {
            return ("\(parts.years)", parts.years == 1 ? "YEAR" : "YEARS")
        }
        if parts.months >= 1 {
            return ("\(parts.months)", parts.months == 1 ? "MONTH" : "MONTHS")
        }
        return ("\(totalDays)", totalDays == 1 ? "DAY" : "DAYS")
    }

    func smartDurationText(now: Date = Date(), compact: Bool = false) -> String {
        let parts = calendarParts(now: now)
        let totalDays = currentDays(now: now)
        if totalDays == 0 {
            if includesTime {
                return "\(currentHoursRemainder(now: now))h \(currentMinutesRemainder(now: now))m"
            }
            return "Day 0"
        }
        if parts.years == 0 && parts.months == 0 {
            if includesTime {
                return "\(totalDays)d \(currentHoursRemainder(now: now))h"
            }
            return totalDays == 1 ? "1 day" : "\(totalDays) days"
        }

        if compact {
            var tokens: [String] = []
            if parts.years > 0 { tokens.append("\(parts.years)y") }
            if parts.months > 0 { tokens.append("\(parts.months)m") }
            if parts.days > 0 { tokens.append("\(parts.days)d") }
            return tokens.joined(separator: " ")
        } else {
            var tokens: [String] = []
            if parts.years > 0 { tokens.append(parts.years == 1 ? "1 yr" : "\(parts.years) yrs") }
            if parts.months > 0 { tokens.append(parts.months == 1 ? "1 mo" : "\(parts.months) mos") }
            if parts.days > 0 { tokens.append(parts.days == 1 ? "1 day" : "\(parts.days) days") }
            return tokens.joined(separator: ", ")
        }
    }

    func runSummaryText(now: Date = Date()) -> String {
        let formatted = smartDurationText(now: now)
        if includesTime && currentDays(now: now) < 30 {
            return "\(formatted) on current run"
        }
        let df = DateFormatter()
        df.dateFormat = "MMM d, yyyy"
        return "\(formatted) · since \(df.string(from: startDate))"
    }

    func shortSummaryText(now: Date = Date()) -> String {
        let totalDays = currentDays(now: now)
        if totalDays >= 30 {
            return smartDurationText(now: now, compact: true)
        }
        if includesTime {
            return "\(totalDays)d \(currentHoursRemainder(now: now))h"
        }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return "Since \(df.string(from: startDate))"
    }

    func currentHoursRemainder(now: Date = Date()) -> Int {
        Int(elapsedInterval(now: now).truncatingRemainder(dividingBy: 86_400) / 3_600)
    }

    func currentMinutesRemainder(now: Date = Date()) -> Int {
        Int(elapsedInterval(now: now).truncatingRemainder(dividingBy: 3_600) / 60)
    }

    func totalRecoveryDays(now: Date = Date()) -> Int {
        bankedDays + currentDays(now: now)
    }

    func effectiveLongestDays(now: Date = Date()) -> Int {
        max(longestRunDays, currentDays(now: now))
    }

    func nextMilestone(now: Date = Date()) -> RecoveryMilestone {
        let days = currentDays(now: now)
        let hours = elapsedInterval(now: now) / 3_600
        return RecoveryMilestone.all.first { hours < Double($0.days * 24) && days < $0.days }
            ?? RecoveryMilestone.all.last!
    }

    func milestoneProgress(now: Date = Date()) -> Double {
        let hours = elapsedInterval(now: now) / 3_600
        let target = nextMilestone(now: now)
        let prev = RecoveryMilestone.all.last { $0.days < target.days }?.days ?? 0
        let span = max(1.0, Double(target.days - prev) * 24.0)
        return min(1.0, max(0.0, (hours - Double(prev) * 24.0) / span))
    }
}

struct RecoveryMilestone: Identifiable, Equatable {
    let days: Int
    let title: String
    let bloomName: String
    let icon: String
    let colorHex: UInt32

    var id: Int { days }
    var color: Color { Color(hex: colorHex) }

    var badgeLabel: String {
        if days == 1 { return "24 Hours" }
        if days == 180 { return "6 Months" }
        if days == 365 { return "1 Year" }
        if days % 365 == 0 { return "\(days / 365) Years" }
        return "\(days.formatted()) Days"
    }

    static let all: [RecoveryMilestone] = [
        RecoveryMilestone(days: 1, title: "First Brave Day", bloomName: "Dawn Sprout", icon: "leaf.fill", colorHex: 0x69DB7C),
        RecoveryMilestone(days: 3, title: "Three-Day Spark", bloomName: "Buttercup Daisy", icon: "sun.max.fill", colorHex: 0xFFD43B),
        RecoveryMilestone(days: 7, title: "One Full Week", bloomName: "Sky Tulip", icon: "camera.macro", colorHex: 0x4CC9F0),
        RecoveryMilestone(days: 14, title: "Two Steady Weeks", bloomName: "Coral Poppy", icon: "heart.fill", colorHex: 0xFF6B8A),
        RecoveryMilestone(days: 30, title: "One Month Strong", bloomName: "Blossom Tree", icon: "tree.fill", colorHex: 0xF06595),
        RecoveryMilestone(days: 60, title: "Two Months Growing", bloomName: "Lavender Arch", icon: "sparkles", colorHex: 0x9775FA),
        RecoveryMilestone(days: 90, title: "90-Day Season", bloomName: "Rainbow Willow", icon: "rainbow", colorHex: 0x2EC4B6),
        RecoveryMilestone(days: 180, title: "Half a Year", bloomName: "Golden Lantern", icon: "lamp.desk.fill", colorHex: 0xFFA94D),
        RecoveryMilestone(days: 365, title: "One Full Year", bloomName: "Sunlit Orchard", icon: "crown.fill", colorHex: 0xFAB005),
        RecoveryMilestone(days: 730, title: "Two Years Strong", bloomName: "Silver Birch", icon: "sparkles", colorHex: 0x4DABF7),
        RecoveryMilestone(days: 1095, title: "Three Years Deep", bloomName: "Cedar Grove", icon: "tree.fill", colorHex: 0x2EC4B6),
        RecoveryMilestone(days: 1825, title: "Five Years Bright", bloomName: "Emerald Oak", icon: "star.fill", colorHex: 0x51CF66)
    ]
}

enum MoodRating: Int, CaseIterable, Identifiable, Codable {
    case rough = 1
    case heavy = 2
    case okay = 3
    case steady = 4
    case bright = 5

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .rough: return "Rough"
        case .heavy: return "Heavy"
        case .okay: return "Okay"
        case .steady: return "Steady"
        case .bright: return "Bright"
        }
    }

    var icon: String {
        switch self {
        case .rough: return "cloud.rain.fill"
        case .heavy: return "cloud.fill"
        case .okay: return "cloud.sun.fill"
        case .steady: return "sun.min.fill"
        case .bright: return "sun.max.fill"
        }
    }

    var color: Color {
        switch self {
        case .rough: return Color(hex: 0x9775FA)
        case .heavy: return Color(hex: 0x74C0FC)
        case .okay: return Color(hex: 0xFFD43B)
        case .steady: return Color(hex: 0x63E6BE)
        case .bright: return Color(hex: 0xFFA94D)
        }
    }
}

enum HALTFlag: String, CaseIterable, Identifiable, Codable {
    case hungry = "Hungry"
    case angry = "Angry"
    case lonely = "Lonely"
    case tired = "Tired"
    case stressed = "Stressed"
    case bored = "Bored"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .hungry: return "fork.knife"
        case .angry: return "flame.fill"
        case .lonely: return "person.2.fill"
        case .tired: return "moon.zzz.fill"
        case .stressed: return "bolt.heart.fill"
        case .bored: return "puzzlepiece.fill"
        }
    }

    var suggestion: String {
        switch self {
        case .hungry: return "Have a snack and a glass of water first."
        case .angry: return "Try Cloud Sigh or a 2-minute brisk walk."
        case .lonely: return "Send one short text to someone safe."
        case .tired: return "Lower expectations and rest if you can."
        case .stressed: return "One round of Box Breathing helps reset cortisol."
        case .bored: return "Switch rooms or try a 5-4-3-2-1 sensory hunt."
        }
    }
}

struct DailyCheckIn: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let mood: MoodRating
    let urgeLevel: Int // 0...10
    let haltFlags: [HALTFlag]
    let gratitudeNote: String
}

struct UrgeSurfLog: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let durationSeconds: Int
    let intensityBefore: Int // 1...10
    let intensityAfter: Int // 1...10
    let bodySensation: String

    var drop: Int { intensityBefore - intensityAfter }
}

struct IfThenPlan: Codable, Identifiable, Equatable {
    let id: UUID
    var cue: String
    var action: String
    var timesUsed: Int

    init(id: UUID = UUID(), cue: String, action: String, timesUsed: Int = 0) {
        self.id = id
        self.cue = cue
        self.action = action
        self.timesUsed = timesUsed
    }
}

struct SafeContact: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var relation: String
    var phone: String

    init(id: UUID = UUID(), name: String, relation: String, phone: String) {
        self.id = id
        self.name = name
        self.relation = relation
        self.phone = phone
    }
}

struct CopingTip: Identifiable {
    let id: String
    let framework: String
    let title: String
    let body: String
    let icon: String
    let colorHex: UInt32
    var linkedTechnique: TechniqueKind? = nil

    var color: Color { Color(hex: colorHex) }

    static let library: [CopingTip] = [
        CopingTip(
            id: "tipp_temp",
            framework: "DBT · TIPP",
            title: "Cool Water Reset",
            body: "Splash cold water on your face or hold an ice pack to your cheeks for 30 seconds to activate the mammalian dive reflex and slow your heart rate.",
            icon: "snowflake",
            colorHex: 0x22B8CF
        ),
        CopingTip(
            id: "delay_15",
            framework: "CBT · Delay",
            title: "Wait 15 Minutes",
            body: "Tell yourself you can decide again in 15 minutes—not 'never'. Urges peak fast and lose intensity when given space.",
            icon: "timer",
            colorHex: 0xFFA94D,
            linkedTechnique: .urgeSurf
        ),
        CopingTip(
            id: "phys_sigh",
            framework: "Breathwork",
            title: "Double Inhale, Long Exhale",
            body: "Two quick inhales through your nose and one long slow exhale trigger immediate parasympathetic calming.",
            icon: "cloud.fill",
            colorHex: 0xFF6B8A,
            linkedTechnique: .physiologicalSigh
        ),
        CopingTip(
            id: "ground_54321",
            framework: "Grounding",
            title: "5-4-3-2-1 Senses",
            body: "Naming concrete things around you shifts brain activity from emotional threat loops back to present-moment awareness.",
            icon: "hand.tap.fill",
            colorHex: 0xFAB005,
            linkedTechnique: .grounding
        ),
        CopingTip(
            id: "play_tape",
            framework: "SMART / CBT",
            title: "Play the Tape Forward",
            body: "Picture how you'll feel 1 hour after acting on the urge versus 1 hour after riding it out. Choose the version you want to wake up as.",
            icon: "film",
            colorHex: 0x9775FA
        ),
        CopingTip(
            id: "move_body",
            framework: "DBT · TIPP",
            title: "5 Minutes of Movement",
            body: "Do jumping jacks, stretch, or walk around the block. Brief movement metabolizes adrenaline faster than sitting still.",
            icon: "figure.walk",
            colorHex: 0x38D9A9
        )
    ]
}
