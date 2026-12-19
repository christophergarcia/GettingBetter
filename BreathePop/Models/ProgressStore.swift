import Foundation
import SwiftUI

@Observable
final class ProgressStore {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let calmDrops = "bp_calmDrops"
        static let totalCycles = "bp_totalCycles"
        static let totalMinutes = "bp_totalMinutes"
        static let sessionCount = "bp_sessionCount"
        static let soundEnabled = "bp_soundEnabled"
        static let hapticsEnabled = "bp_hapticsEnabled"
        static let selectedAccessory = "bp_selectedAccessory"
        static let countsByTechnique = "bp_countsByTechnique"
        static let recentSessions = "bp_recentSessions"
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
        didSet {
            if let data = try? JSONEncoder().encode(recentSessions) {
                defaults.set(data, forKey: Keys.recentSessions)
            }
        }
    }

    init() {
        calmDrops = defaults.integer(forKey: Keys.calmDrops)
        totalCycles = defaults.integer(forKey: Keys.totalCycles)
        totalMinutes = defaults.integer(forKey: Keys.totalMinutes)
        sessionCount = defaults.integer(forKey: Keys.sessionCount)
        soundEnabled = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        if let raw = defaults.string(forKey: Keys.selectedAccessory),
           let acc = BuddyAccessory(rawValue: raw) {
            selectedAccessory = acc
        } else {
            selectedAccessory = .sprout
        }
        countsByTechnique = defaults.dictionary(forKey: Keys.countsByTechnique) as? [String: Int] ?? [:]
        if let data = defaults.data(forKey: Keys.recentSessions),
           let decoded = try? JSONDecoder().decode([SessionRecord].self, from: data) {
            recentSessions = decoded
        } else {
            recentSessions = []
        }
        // Start brand new users with 3 welcoming calm drops so the garden already feels alive
        if defaults.object(forKey: Keys.calmDrops) == nil {
            calmDrops = 3
        }
    }

    func count(for technique: TechniqueKind) -> Int {
        countsByTechnique[technique.rawValue] ?? 0
    }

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
        if recentSessions.count > 20 {
            recentSessions = Array(recentSessions.prefix(20))
        }
    }

    func isUnlocked(_ accessory: BuddyAccessory) -> Bool {
        calmDrops >= accessory.requiredDrops
    }

    var gardenLevel: Int {
        max(1, 1 + (calmDrops / 6))
    }

    var dropsIntoCurrentLevel: Int {
        calmDrops % 6
    }

    var levelTitle: String {
        switch gardenLevel {
        case 1: return "Tiny Seed"
        case 2: return "Sunny Sprout"
        case 3: return "Cloud Bud"
        case 4: return "Calm Blossom"
        case 5: return "Breeze Keeper"
        default: return "Rainbow Meadow"
        }
    }
}
