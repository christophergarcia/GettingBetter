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
    let date = Date(timeIntervalSinceReferenceDate: 12_345_678)
    let slip = SlipReflection(id: UUID(), date: date, daysBeforeSlip: 4, triggerNote: "a", compassionateNote: "b")
    let goal = RecoveryGoal(
        title: "Example", category: .custom, startDate: date, includesTime: true,
        bankedDays: 4, longestRunDays: 4, slips: [slip])
    let check = DailyCheckIn(
        id: UUID(), date: date, mood: .okay, urgeLevel: 2, haltFlags: [.bored], gratitudeNote: "c")
    let log = UrgeSurfLog(
        id: UUID(), date: date, durationSeconds: 50, intensityBefore: 3, intensityAfter: 4, bodySensation: "d")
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
    defaults.set(22, forKey: "gb_totalCycles")
    defaults.set(34, forKey: "gb_totalMinutes")
    defaults.set(6, forKey: "gb_sessionCount")
    defaults.set(7, forKey: "gb_waterCount")
    defaults.set(true, forKey: "gb_soundEnabled")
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
    precondition(first.soundEnabled && first.waterCount == 7 && first.sessionCount == 6)
    precondition(first.totalCycles == 22 && first.totalMinutes == 34)
    precondition(!first.hapticsEnabled && first.countsByTechnique["box"] == 11 && first.discoveries.count == 4)
    precondition(defaults.data(forKey: "gb_goals") == nil)
    try Data([1]).write(to: vault.file)
    precondition((try? vault.open()) == nil)
    print("Migration, verification, relaunch and corruption checks passed")
}
try verifyMigration()

func verifyGrowth() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let start = cal.date(from: DateComponents(year: 2000, month: 2, day: 29, hour: 12))!
    for (index, step) in Growth.steps.enumerated() {
        let boundary = cal.date(byAdding: step.0, value: step.1, to: start)!
        precondition(Growth.stage(from: start, to: boundary, calendar: cal) == index + 1)
        precondition(Growth.stage(from: start, to: boundary.addingTimeInterval(-1), calendar: cal) == index)
    }
    let dst = cal.date(from: DateComponents(year: 2025, month: 3, day: 8, hour: 12))!
    precondition(Growth.stage(from: dst, to: dst.addingTimeInterval(23 * 3600), calendar: cal) == 2)
    var goal = RecoveryGoal(title: "Test", category: .custom, startDate: start, includesTime: true)
    precondition(goal.currentMinutesRemainder(now: start.addingTimeInterval(42 * 60)) == 42)
    let later = cal.date(byAdding: .year, value: 24, to: start)!
    goal.restart(at: later, trigger: "", kindness: "")
    precondition(goal.stage(at: later) == 14 && goal.slips.first?.previousStart == start)
    precondition(goal.currentDays(now: later) == 0 && goal.bankedDays > 8700)
    print("All garden thresholds, leap date, DST, minutes and setback passed")
}
verifyGrowth()
let observations = (0..<10).map { i -> DailyCheckIn in
    let when = Date().addingTimeInterval(-Double(i) * 86400.0)
    return DailyCheckIn(
        id: UUID(), date: when, mood: i < 5 ? .steady : .heavy,
        urgeLevel: i < 5 ? 8 : 2, haltFlags: i < 5 ? [.tired] : [], gratitudeNote: "")
}
precondition(Insights(entries: Array(observations.prefix(9))).association == nil)
precondition(Insights(entries: observations).comparison?.recent == 4)
precondition(Insights(entries: observations).association == .tired)
print("Insight thresholds and comparison passed")
precondition(Exercise.allCases.count == 12)
for tool in Exercise.allCases {
    let guide = tool.guide
    precondition(!guide.intro.isEmpty && URL(string: guide.reference)?.scheme == "https")
    if ![.halt, .breathe].contains(tool) { precondition(!guide.prompts.isEmpty && guide.prompts.count <= 5) }
}
print("12 tool definitions and reference formats passed")

@MainActor func verifyJournal() throws {
    let name = UUID().uuidString
    let defaults = UserDefaults(suiteName: name)!
    let dir = FileManager.default.temporaryDirectory.appending(path: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    let vault = Vault(file: dir.appending(path: "journal.json"), defaults: defaults)
    let journal = Journal(vault: vault)
    precondition(journal.readable && journal.data.goals.isEmpty)
    var first = RecoveryGoal(title: "First", category: .anxiety)
    precondition(first.tracking == .gentle)
    first.startDate = Date(timeIntervalSinceReferenceDate: 123_456_789)
    let initialRevision = journal.data.revision
    journal.saveJourney(first)
    let firstSave = try vault.open()
    precondition(firstSave.goals == [first] && firstSave.welcomed && journal.selected == first.id)
    precondition(firstSave.revision != initialRevision && firstSave == journal.data)
    first.title = "Edited"
    journal.saveJourney(first)
    let edit = try vault.open()
    precondition(edit.goals == [first] && edit.revision != firstSave.revision)
    journal.data.waterCount += 1
    precondition(journal.data.revision != edit.revision && !journal.failure)
    var second = RecoveryGoal(
        title: "Second", category: .custom, startDate: Date().addingTimeInterval(-3800), includesTime: true)
    second.mode = .cumulative
    second.restart(at: Date(), trigger: "", kindness: "")
    journal.put(second, in: \.goals)
    journal.put(Keepsake(name: "A", photo: Data([1, 2, 3]), memorial: true), in: \.keepsakes)
    for _ in 0..<2 {
        journal.data.checkIns.append(
            DailyCheckIn(id: UUID(), date: Date(), mood: nil, urgeLevel: nil, haltFlags: [], gratitudeNote: "Test"))
    }
    let reopened = Journal(vault: vault)
    precondition(reopened.data == journal.data && reopened.data.checkIns.count == 2)
    precondition(reopened.data.goals[0].stage(at: Date()) == first.stage(at: Date()))
    precondition(reopened.data.goals[1].stage(at: Date()) == 1 && second.accumulated >= 3800)
    let replacement = Archive()
    try reopened.adopt(replacement)
    precondition(reopened.data.revision == replacement.revision)
    let blank = try vault.open()
    precondition(blank.goals.isEmpty && blank.checkIns.isEmpty && blank.keepsakes.isEmpty)
    print("Journal round trip, modes, photos, relaunch, multiple check-ins and erasure passed")
}
try MainActor.assumeIsolated { try verifyJournal() }

let a = UUID()
let b = UUID()
let c = UUID()
precondition(SyncDecision.decide(local: a, remote: a, previous: nil) == .unchanged)
precondition(SyncDecision.decide(local: a, remote: nil, previous: nil) == .upload)
precondition(SyncDecision.decide(local: a, remote: b, previous: nil) == .conflict)
precondition(SyncDecision.decide(local: a, remote: b, previous: c) == .conflict)
precondition(SyncDecision.decide(local: a, remote: b, previous: a) == .download)
precondition(SyncDecision.decide(local: a, remote: b, previous: b) == .upload)
precondition(SyncDecision.decide(local: a, remote: nil, previous: a) == .deleted)
print("Sync revision and remote deletion decisions passed")
