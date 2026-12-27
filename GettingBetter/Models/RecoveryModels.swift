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
    case spending = "Compulsive spending"
    case sexual = "Compulsive sexual behavior"
    case depression = "Depression"
    case anxiety = "Anxiety"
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
        case .spending: return "wallet.bifold.fill"
        case .sexual: return "figure.mind.and.body"
        case .depression: return "sunrise.fill"
        case .anxiety: return "cloud.sun.fill"
        case .custom: return "star.fill"
        }
    }

    var sensitive: Bool { [.depression, .anxiety, .eating, .selfHarm].contains(self) }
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
    var bankedDays: Int  // Preserved days from before any slip so progress is never erased!
    var longestRunDays: Int
    var slips: [SlipReflection]
    var note: String
    var mode: Tracking?
    var memories: [Memory]?
    var preservedStage: Int?
    var preservedYears: Int?
    var bankedSeconds: Double?

    enum CodingKeys: String, CodingKey {
        case id, title, category, startDate, includesTime, bankedDays, longestRunDays, slips, note, mode, memories,
            preservedStage, preservedYears, bankedSeconds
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

    var anchorDate: Date {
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

    func currentMinutesRemainder(now: Date = Date()) -> Int {
        Int(elapsedInterval(now: now).truncatingRemainder(dividingBy: 3_600) / 60)
    }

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

}

struct DailyCheckIn: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let mood: MoodRating?
    let urgeLevel: Int?  // 0...10
    let haltFlags: [HALTFlag]
    let gratitudeNote: String
    var emotions: [String]?
    var influence: String?
}

struct UrgeSurfLog: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let durationSeconds: Int
    let intensityBefore: Int?  // 0...10
    let intensityAfter: Int?  // 0...10
    let bodySensation: String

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
    var messageDraft: String?

    init(id: UUID = UUID(), name: String, relation: String, phone: String) {
        self.id = id
        self.name = name
        self.relation = relation
        self.phone = phone
    }
}

struct SupportNote: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case setback, difficultDate }

    var id = UUID()
    let kind: Kind
    var day: DateComponents
    var subject = ""
    var response = ""

    init(kind: Kind, date: Date = Date()) {
        self.kind = kind
        day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    }

    var date: Date {
        get { Calendar(identifier: .gregorian).date(from: day) ?? .now }
        set { day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: newValue) }
    }
}
