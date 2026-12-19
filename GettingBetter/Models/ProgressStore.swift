import Foundation
import SwiftUI

@Observable
final class ProgressStore {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let calmDrops = "gb_calmDrops"
        static let totalCycles = "gb_totalCycles"
        static let totalMinutes = "gb_totalMinutes"
        static let sessionCount = "gb_sessionCount"
        static let waterCount = "gb_waterCount"
        static let soundEnabled = "gb_soundEnabled"
        static let hapticsEnabled = "gb_hapticsEnabled"
        static let selectedAccessory = "gb_selectedAccessory"
        static let countsByTechnique = "gb_countsByTechnique"
        static let recentSessions = "gb_recentSessions"
        static let goals = "gb_goals"
        static let checkIns = "gb_checkIns"
        static let urgeLogs = "gb_urgeLogs"
        static let reasonsWhy = "gb_reasonsWhy"
        static let warningSigns = "gb_warningSigns"
        static let ifThenPlans = "gb_ifThenPlans"
        static let safeContacts = "gb_safeContacts"
    }

    struct SessionRecord: Codable, Identifiable {
        let id: UUID
        let techniqueRaw: String
        let date: Date
        let cyclesCompleted: Int
        let durationSeconds: Int

        var technique: TechniqueKind {
            TechniqueKind(rawValue: techniqueRaw) ?? .box
        }
    }

    var calmDrops: Int {
        didSet { defaults.set(calmDrops, forKey: Keys.calmDrops) }
    }

    var totalCycles: Int {
        didSet { defaults.set(totalCycles, forKey: Keys.totalCycles) }
    }

    var totalMinutes: Int {
        didSet { defaults.set(totalMinutes, forKey: Keys.totalMinutes) }
    }

    var sessionCount: Int {
        didSet { defaults.set(sessionCount, forKey: Keys.sessionCount) }
    }

    var waterCount: Int {
        didSet { defaults.set(waterCount, forKey: Keys.waterCount) }
    }

    var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.soundEnabled) }
    }

    var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    var selectedAccessory: BuddyAccessory {
        didSet { defaults.set(selectedAccessory.rawValue, forKey: Keys.selectedAccessory) }
    }

    var countsByTechnique: [String: Int] {
        didSet { defaults.set(countsByTechnique, forKey: Keys.countsByTechnique) }
    }

    var recentSessions: [SessionRecord] {
        didSet { saveCodable(recentSessions, key: Keys.recentSessions) }
    }

    var goals: [RecoveryGoal] {
        didSet { saveCodable(goals, key: Keys.goals) }
    }

    var checkIns: [DailyCheckIn] {
        didSet { saveCodable(checkIns, key: Keys.checkIns) }
    }

    var urgeLogs: [UrgeSurfLog] {
        didSet { saveCodable(urgeLogs, key: Keys.urgeLogs) }
    }

    var reasonsWhy: [String] {
        didSet { defaults.set(reasonsWhy, forKey: Keys.reasonsWhy) }
    }

    var warningSigns: [String] {
        didSet { defaults.set(warningSigns, forKey: Keys.warningSigns) }
    }

    var ifThenPlans: [IfThenPlan] {
        didSet { saveCodable(ifThenPlans, key: Keys.ifThenPlans) }
    }

    var safeContacts: [SafeContact] {
        didSet { saveCodable(safeContacts, key: Keys.safeContacts) }
    }

    init() {
        calmDrops = defaults.integer(forKey: Keys.calmDrops)
        totalCycles = defaults.integer(forKey: Keys.totalCycles)
        totalMinutes = defaults.integer(forKey: Keys.totalMinutes)
        sessionCount = defaults.integer(forKey: Keys.sessionCount)
        waterCount = defaults.integer(forKey: Keys.waterCount)
        soundEnabled = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        if let raw = defaults.string(forKey: Keys.selectedAccessory),
           let acc = BuddyAccessory(rawValue: raw) {
            selectedAccessory = acc
        } else {
            selectedAccessory = .sprout
        }
        countsByTechnique = defaults.dictionary(forKey: Keys.countsByTechnique) as? [String: Int] ?? [:]
        recentSessions = Self.loadCodable([SessionRecord].self, defaults: defaults, key: Keys.recentSessions) ?? []
        goals = Self.loadCodable([RecoveryGoal].self, defaults: defaults, key: Keys.goals) ?? []
        checkIns = Self.loadCodable([DailyCheckIn].self, defaults: defaults, key: Keys.checkIns) ?? []
        urgeLogs = Self.loadCodable([UrgeSurfLog].self, defaults: defaults, key: Keys.urgeLogs) ?? []
        reasonsWhy = defaults.stringArray(forKey: Keys.reasonsWhy) ?? [
            "Waking up proud of myself and clear-headed",
            "Showing up fully for the people I love",
            "Building a gentler relationship with my mind"
        ]
        warningSigns = defaults.stringArray(forKey: Keys.warningSigns) ?? [
            "Poor sleep or skipping meals",
            "Pulling away from friends or staying isolated",
            "Feeling restless, numb, or overwhelmed"
        ]
        ifThenPlans = Self.loadCodable([IfThenPlan].self, defaults: defaults, key: Keys.ifThenPlans) ?? [
            IfThenPlan(cue: "a strong urge hits after a stressful moment", action: "ride a 3-minute Urge Surf wave and drink cold water"),
            IfThenPlan(cue: "I feel lonely or stuck in my head at night", action: "send one short text to a safe person and do Cloud Sigh")
        ]
        safeContacts = Self.loadCodable([SafeContact].self, defaults: defaults, key: Keys.safeContacts) ?? []

        // First launch seed so the app immediately feels welcoming, hopeful, and alive
        if defaults.object(forKey: Keys.calmDrops) == nil {
            calmDrops = 5
        }
        if goals.isEmpty && defaults.data(forKey: Keys.goals) == nil {
            let starterDate = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
            goals = [
                RecoveryGoal(
                    title: "Getting better, one day at a time",
                    category: .custom,
                    startDate: starterDate,
                    note: "Edit or add any recovery goal you want to track."
                )
            ]
        }
    }

    private func saveCodable<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private static func loadCodable<T: Decodable>(_ type: T.Type, defaults: UserDefaults, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    // MARK: - Computed Recovery & Garden Metrics

    var primaryGoal: RecoveryGoal? {
        goals.first
    }

    var totalDaysAcrossGoals: Int {
        goals.reduce(0) { $0 + $1.totalRecoveryDays() }
    }

    var bestCurrentStreakDays: Int {
        goals.map { $0.currentDays() }.max() ?? 0
    }

    var hasCheckedInToday: Bool {
        guard let latest = checkIns.first else { return false }
        return Calendar.current.isDateInToday(latest.date)
    }

    var averageUrgeDrop: Double {
        guard !urgeLogs.isEmpty else { return 0 }
        let total = urgeLogs.reduce(0) { $0 + $1.drop }
        return Double(total) / Double(urgeLogs.count)
    }

    /// Total blooms/elements planted in the living Recovery Garden
    var gardenBloomCount: Int {
        let fromTechniques = countsByTechnique.values.reduce(0, +)
        let fromCheckIns = checkIns.count
        let fromUrges = urgeLogs.count
        let fromDays = max(1, min(18, bestCurrentStreakDays + (totalDaysAcrossGoals / 3)))
        return fromTechniques + fromCheckIns + fromUrges + fromDays
    }

    var unlockedMilestonesCount: Int {
        let best = goals.map { $0.effectiveLongestDays() }.max() ?? 0
        return RecoveryMilestone.all.filter { best >= $0.days }.count
    }

    var gardenGrowthStage: String {
        switch gardenBloomCount {
        case 0...2: return "Freshly Planted"
        case 3...6: return "Sprouting Meadow"
        case 7...12: return "Blooming Patch"
        case 13...22: return "Sunlit Garden"
        case 23...35: return "Thriving Sanctuary"
        default: return "Wildflower Eden"
        }
    }

    func count(for technique: TechniqueKind) -> Int {
        countsByTechnique[technique.rawValue] ?? 0
    }

    // MARK: - Actions

    func recordCompletion(technique: TechniqueKind, cycles: Int, seconds: Int, dropsEarned: Int) {
        calmDrops += dropsEarned
        totalCycles += max(cycles, 1)
        totalMinutes += max(1, Int(ceil(Double(max(seconds, 1)) / 60.0)))
        sessionCount += 1
        countsByTechnique[technique.rawValue] = (countsByTechnique[technique.rawValue] ?? 0) + 1

        let entry = SessionRecord(
            id: UUID(),
            techniqueRaw: technique.rawValue,
            date: Date(),
            cyclesCompleted: max(cycles, 1),
            durationSeconds: max(seconds, 1)
        )
        recentSessions.insert(entry, at: 0)
        if recentSessions.count > 30 {
            recentSessions = Array(recentSessions.prefix(30))
        }
    }

    func recordCheckIn(mood: MoodRating, urgeLevel: Int, haltFlags: [HALTFlag], note: String) {
        let entry = DailyCheckIn(
            id: UUID(),
            date: Date(),
            mood: mood,
            urgeLevel: urgeLevel,
            haltFlags: haltFlags,
            gratitudeNote: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        checkIns.insert(entry, at: 0)
        if checkIns.count > 90 {
            checkIns = Array(checkIns.prefix(90))
        }
        calmDrops += 4
        waterCount += 1
    }

    func recordUrgeSurf(durationSeconds: Int, before: Int, after: Int, sensation: String) {
        let entry = UrgeSurfLog(
            id: UUID(),
            date: Date(),
            durationSeconds: durationSeconds,
            intensityBefore: before,
            intensityAfter: after,
            bodySensation: sensation.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        urgeLogs.insert(entry, at: 0)
        if urgeLogs.count > 60 {
            urgeLogs = Array(urgeLogs.prefix(60))
        }
        countsByTechnique[TechniqueKind.urgeSurf.rawValue] = (countsByTechnique[TechniqueKind.urgeSurf.rawValue] ?? 0) + 1
        calmDrops += 5
        sessionCount += 1
    }

    func waterGarden() {
        waterCount += 1
        calmDrops += 1
    }

    func addGoal(title: String, category: RecoveryCategory, startDate: Date, includesTime: Bool = false, note: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal = RecoveryGoal(
            title: cleanTitle.isEmpty ? category.suggestedTitle : cleanTitle,
            category: category,
            startDate: startDate,
            includesTime: includesTime,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        goals.append(goal)
        calmDrops += 2
    }

    func updateGoal(_ updated: RecoveryGoal) {
        guard let idx = goals.firstIndex(where: { $0.id == updated.id }) else { return }
        goals[idx] = updated
    }

    func deleteGoal(id: UUID) {
        goals.removeAll { $0.id == id }
    }

    /// Evidence-based compassionate slip reset: preserves banked total days, longest run, AND every flower in the garden!
    func recordCompassionateSlip(goalID: UUID, triggerNote: String, compassionateNote: String, restartAt: Date = Date(), includesTime: Bool = false) {
        guard let idx = goals.firstIndex(where: { $0.id == goalID }) else { return }
        var goal = goals[idx]
        let priorDays = goal.currentDays()
        goal.bankedDays += priorDays
        goal.longestRunDays = max(goal.longestRunDays, priorDays)
        goal.slips.insert(
            SlipReflection(
                id: UUID(),
                date: restartAt,
                daysBeforeSlip: priorDays,
                triggerNote: triggerNote.trimmingCharacters(in: .whitespacesAndNewlines),
                compassionateNote: compassionateNote.trimmingCharacters(in: .whitespacesAndNewlines)
            ),
            at: 0
        )
        goal.includesTime = includesTime
        goal.startDate = includesTime ? restartAt : Calendar.current.startOfDay(for: restartAt)
        goals[idx] = goal
        // Reward honesty & returning to recovery rather than punishing it
        calmDrops += 2
    }

    func incrementPlanUsed(id: UUID) {
        guard let idx = ifThenPlans.firstIndex(where: { $0.id == id }) else { return }
        ifThenPlans[idx].timesUsed += 1
        calmDrops += 2
    }

    func isUnlocked(_ accessory: BuddyAccessory) -> Bool {
        calmDrops >= accessory.requiredDrops
    }

    var gardenLevel: Int {
        max(1, 1 + (calmDrops / 8))
    }

    var dropsIntoCurrentLevel: Int {
        calmDrops % 8
    }

    var levelTitle: String {
        switch gardenLevel {
        case 1: return "Fresh Seed"
        case 2: return "Sunny Sprout"
        case 3: return "Cloud Bud"
        case 4: return "Calm Blossom"
        case 5: return "Wave Keeper"
        case 6: return "Meadow Friend"
        default: return "Wildflower Eden"
        }
    }
}
