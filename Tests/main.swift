import Foundation

func verifyMigration() throws {
    let name = UUID().uuidString
    let defaults = UserDefaults(suiteName: name)!
    let dir = FileManager.default.temporaryDirectory.appending(path: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    let vault = Vault(file: dir.appending(path: "test.json"), defaults: defaults)
    let date = Date(timeIntervalSinceReferenceDate: 12345678)
    let slip = SlipReflection(id: UUID(), date: date, daysBeforeSlip: 4, triggerNote: "a", compassionateNote: "b")
    let goal = RecoveryGoal(title: "Example", category: .custom, startDate: date, includesTime: true,
                            bankedDays: 4, longestRunDays: 4, slips: [slip])
    let check = DailyCheckIn(id: UUID(), date: date, mood: .okay, urgeLevel: 2, haltFlags: [.bored], gratitudeNote: "c")
    let log = UrgeSurfLog(id: UUID(), date: date, durationSeconds: 50, intensityBefore: 3, intensityAfter: 4, bodySensation: "d")
    let sessions = ["grounding", "box"].map { Practice(techniqueRaw: $0, cyclesCompleted: 2, durationSeconds: 60) }
    let contact = SafeContact(name: "Example", relation: "", phone: "")
    let plan = IfThenPlan(cue: "a", action: "b", timesUsed: 2)
    func set<T: Encodable>(_ k: String, _ value: T) throws {
        defaults.set(try JSONEncoder().encode(value), forKey: "gb_" + k)
    }
    try set("goals", [goal])
    try set("checkIns", [check])
    try set("urgeLogs", [log])
    try set("recentSessions", sessions)
    try set("safeContacts", [contact])
    try set("ifThenPlans", [plan])
    defaults.set(["a"], forKey: "gb_reasonsWhy")
    defaults.set(["b"], forKey: "gb_warningSigns")
    defaults.set(12, forKey: "gb_calmDrops")
    defaults.set(false, forKey: "gb_hapticsEnabled")
    defaults.set("halo", forKey: "gb_selectedAccessory")
    defaults.set(["box": 11], forKey: "gb_countsByTechnique")
    defaults.set(Data([0]), forKey: "gb_urgeLogs")
    precondition((try? vault.open()) == nil && defaults.data(forKey: "gb_goals") != nil)
    try set("urgeLogs", [log])
    let first = try vault.open()
    let second = try vault.open()
    precondition(first == second && first.goals == [goal] && first.urgeLogs == [log])
    precondition(first.checkIns == [check] && first.ifThenPlans == [plan] && first.safeContacts == [contact])
    precondition(first.reasonsWhy == ["a"] && first.warningSigns == ["b"] && first.recentSessions == sessions)
    precondition(!first.hapticsEnabled && first.countsByTechnique["box"] == 11 && first.discoveries.count == 4)
    precondition(defaults.data(forKey: "gb_goals") == nil)
    try Data([1]).write(to: vault.file)
    precondition((try? vault.open()) == nil)
    print("Migration, verification, relaunch and corruption checks passed")
}
try verifyMigration()
