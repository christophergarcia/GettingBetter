import Foundation

struct Practice: Codable, Identifiable, Equatable {
    var id = UUID()
    var techniqueRaw: String
    var date = Date()
    var cyclesCompleted: Int
    var durationSeconds: Int
    var reflections: [String]?
    var helped: Bool?
}

struct Keepsake: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var object = "Rose"
    var note = ""
    var photo: Data?
    var memorial = false
    var goal: UUID?
    var showInPause = true
    var createdAt: Date?
    var revisitOnThisDay: Bool?
}

struct TimeCapsule: Codable, Identifiable, Equatable, Hashable, Sendable {
    static let maxVoiceBytes = 2 * 1024 * 1024
    static let maxVoiceSeconds = 120

    var id = UUID()
    var createdAt = Date()
    var unlockDate: Date
    var title: String
    var letter: String
    var photo: Data?
    var voiceNote: Data?
    var voiceDurationSeconds: Int?
    var goalID: UUID?
    var openedAt: Date?

    func isUnlocked(at now: Date) -> Bool {
        openedAt != nil || unlockDate <= now
    }
}

struct Archive: Codable, Equatable {
    var version = 1
    var supportPins: Set<SupportPin>?
    var revision = UUID()
    var goals: [RecoveryGoal] = []
    var checkIns: [DailyCheckIn] = []
    var urgeLogs: [UrgeSurfLog] = []
    var recentSessions: [Practice] = []
    var reasonsWhy: [String] = []
    var warningSigns: [String] = []
    var ifThenPlans: [IfThenPlan] = []
    var safeContacts: [SafeContact] = []
    var keepsakes: [Keepsake] = []
    var supportNotes: [SupportNote]?
    var timeCapsules: [TimeCapsule]?
    var onThisDayEnabled: Bool?
    var soundEnabled = false
    var hapticsEnabled = true
    var quiet = false
    var discreet = false
    var welcomed = false
    var celebrated: [UUID]?
    var calmDrops = 0
    var selectedAccessory = ""
    var discoveries: [String] = []
    var totalCycles = 0
    var totalMinutes = 0
    var sessionCount = 0
    var waterCount = 0
    var countsByTechnique: [String: Int] = [:]

    static let oldKeys = [
        "goals", "checkIns", "urgeLogs", "recentSessions", "reasonsWhy", "warningSigns", "ifThenPlans",
        "safeContacts", "soundEnabled", "hapticsEnabled", "calmDrops", "selectedAccessory", "totalCycles",
        "totalMinutes", "sessionCount", "waterCount", "countsByTechnique",
    ]

    static func legacy(_ defaults: UserDefaults) throws -> Self {
        var archive = Self()
        func field<T: Decodable>(_ key: String, _ value: inout T) throws {
            guard let stored = defaults.object(forKey: "gb_" + key) else { return }
            if let bytes = stored as? Data {
                value = try JSONDecoder().decode(T.self, from: bytes)
            } else if let typed = stored as? T {
                value = typed
            } else {
                throw CocoaError(.coderReadCorrupt)
            }

        }
        try field("goals", &archive.goals)
        try field("checkIns", &archive.checkIns)
        try field("urgeLogs", &archive.urgeLogs)
        try field("recentSessions", &archive.recentSessions)
        try field("reasonsWhy", &archive.reasonsWhy)
        try field("warningSigns", &archive.warningSigns)
        try field("ifThenPlans", &archive.ifThenPlans)
        try field("safeContacts", &archive.safeContacts)
        try field("soundEnabled", &archive.soundEnabled)
        try field("hapticsEnabled", &archive.hapticsEnabled)
        try field("calmDrops", &archive.calmDrops)
        try field("selectedAccessory", &archive.selectedAccessory)
        try field("totalCycles", &archive.totalCycles)
        try field("totalMinutes", &archive.totalMinutes)
        try field("sessionCount", &archive.sessionCount)
        try field("waterCount", &archive.waterCount)
        try field("countsByTechnique", &archive.countsByTechnique)
        archive.welcomed = !archive.goals.isEmpty
        if archive.calmDrops > 0 { archive.discoveries.append("Dew lantern") }
        for item in BuddyAccessory.allCases where item != .none {
            if item.requiredDrops <= archive.calmDrops || item.rawValue == archive.selectedAccessory {
                archive.discoveries.append(item.title)
            }
        }
        try archive.validate()
        return archive
    }

    // Loading an unsupported or malformed journal must not replace the source
    // or allow invalid counters into view updates, charts and calendar arithmetic.
    static let maxCounter = Int(UInt32.max)

    static func increment(_ current: Int, by amount: Int = 1) -> Int {
        let clampedAmount = max(0, min(maxCounter, amount))
        let base = max(0, min(maxCounter, current))
        return min(maxCounter - base, clampedAmount) + base
    }

    fileprivate func validate() throws {
        let counters = [totalCycles, totalMinutes, sessionCount, waterCount, calmDrops]
        let dateRange = Date.distantPast...Date.distantFuture
        guard version == 1,
            counters.allSatisfy({ UInt32(exactly: $0) != nil }),
            countsByTechnique.values.allSatisfy({ UInt32(exactly: $0) != nil }),
            goals.allSatisfy({
                dateRange.contains($0.startDate)
                    && $0.bankedDays >= 0
                    && $0.longestRunDays >= 0
                    && $0.slips.allSatisfy({ dateRange.contains($0.date) })
                    && ($0.memories ?? []).allSatisfy({ memory in
                        dateRange.contains(memory.date)
                            && (memory.voiceNote.map { (1...TimeCapsule.maxVoiceBytes).contains($0.count) } ?? true)
                    })
            }),
            checkIns.allSatisfy({
                dateRange.contains($0.date) && (0...10).contains($0.urgeLevel ?? 0)
            }),
            urgeLogs.allSatisfy({
                dateRange.contains($0.date)
                    && (0...10).contains($0.intensityBefore ?? 0)
                    && (0...10).contains($0.intensityAfter ?? 0)
            }),
            recentSessions.allSatisfy({ dateRange.contains($0.date) }),
            keepsakes.allSatisfy({ $0.createdAt.map(dateRange.contains) ?? true }),
            (timeCapsules ?? []).allSatisfy({
                dateRange.contains($0.createdAt)
                    && dateRange.contains($0.unlockDate)
                    && ($0.openedAt.map(dateRange.contains) ?? true)
                    && ($0.voiceNote?.count ?? 0) <= TimeCapsule.maxVoiceBytes
                    && ($0.voiceDurationSeconds ?? 0) >= 0
            })
        else { throw CocoaError(.coderInvalidValue) }
    }
}

// UserDefaults is documented as thread-safe but isn't marked Sendable.
struct Vault: @unchecked Sendable {
    let file: URL
    let defaults: UserDefaults
    #if targetEnvironment(simulator) || (GB_PHONE_REVIEW && os(iOS))
    #if !LOCAL_ONLY
    #error("Sample journals require LOCAL_ONLY so sample data cannot sync.")
    #endif
    static let local = Vault(
        file: URL.applicationSupportDirectory.appending(path: "GBReview/history.json"),
        defaults: UserDefaults(suiteName: "GBPhoneReview")!)
    #else
    static let local = Vault(
        file: URL.applicationSupportDirectory.appending(path: "Garden/history.json"),
        defaults: .standard)
    #endif

    static func decode(_ data: Data) throws -> Archive {
        let value = try JSONDecoder().decode(Archive.self, from: data)
        try value.validate()
        return value
    }

    static func encode(_ value: Archive) throws -> Data {
        try value.validate()
        return try JSONEncoder().encode(value)
    }

    func write(_ value: Archive) throws {
        let encoded = try Self.encode(value)
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
            var attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try directory.setResourceValues(attributes)
        #endif
        #if os(macOS) && GARDEN_MODEL_TESTS
            // The standalone macOS test executable cannot create iOS protected files.
            try encoded.write(to: file, options: .atomic)
        #else
            try encoded.write(to: file, options: [.atomic, .completeFileProtection])
        #endif
    }

    func open() throws -> Archive {
        let value: Archive
        if FileManager.default.fileExists(atPath: file.path) {
            value = try Self.decode(Data(contentsOf: file))
        } else {
            value = try Archive.legacy(defaults)
            try write(value)
            guard try Self.decode(Data(contentsOf: file)) == value else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        // A verified protected copy supersedes the less private defaults.
        for key in Archive.oldKeys {
            defaults.removeObject(forKey: "gb_" + key)
        }
        return value
    }
}

enum SyncDecision: Equatable {
    case unchanged, upload, download, conflict, deleted

    static func decide(local: UUID, remote: UUID?, previous: UUID?) -> Self {
        guard let remote else { return previous == nil ? .upload : .deleted }
        if local == remote { return .unchanged }
        if local == previous { return .download }
        if remote == previous { return .upload }
        return .conflict
    }
}

// Pins reference the live records. Never copy private text or photos into preferences.
enum SupportPin: Codable, Hashable {
    case exercise(String), person(UUID), plan(UUID), keepsake(UUID), memory(UUID)
}

extension Archive {
    // A pin must never override the visibility choice in the keepsake editor.
    var supportKeepsakes: [Keepsake] { keepsakes.filter(\.showInPause) }

    mutating func setPinned(_ pin: SupportPin, _ enabled: Bool) {
        var pins = supportPins ?? []
        if enabled { pins.insert(pin) } else { pins.remove(pin) }
        supportPins = pins.isEmpty ? nil : pins
    }
}

struct WeeklyReflection {
    var checkIns = 0
    var sessions = 0
    var moods: [MoodRating: Int] = [:]
    var memories: [Memory] = []
    let start: Date
    let end: Date

    init(_ data: Archive, now: Date, calendar: Calendar) {
        let today = calendar.startOfDay(for: now)
        start = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        end = now
        let range = start...now
        for entry in data.checkIns where range.contains(entry.date) {
            checkIns += 1
            if let mood = entry.mood { moods[mood, default: 0] += 1 }
        }
        for session in data.recentSessions where range.contains(session.date) { sessions += 1 }
        for goal in data.goals {
            memories.append(contentsOf: (goal.memories ?? []).filter { range.contains($0.date) })
        }
        memories.sort { $0.date > $1.date }
    }

    static func isReturning(_ previous: Date?, now: Date) -> Bool {
        guard let previous else { return false }
        return now.timeIntervalSince(previous) >= 7 * 86400
    }
}

struct PracticeFeedback {
    var rated = 0
    var helpful = 0

    static func totals(_ sessions: [Practice]) -> [Exercise: PracticeFeedback] {
        var results: [Exercise: PracticeFeedback] = [:]
        for practice in sessions {
            guard let helped = practice.helped, let exercise = Exercise(rawValue: practice.techniqueRaw) else { continue }
            results[exercise, default: PracticeFeedback()].rated += 1
            if helped { results[exercise]?.helpful += 1 }
        }
        return results
    }
}
