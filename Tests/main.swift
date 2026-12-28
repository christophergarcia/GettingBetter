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
    precondition(first.supportNotes == nil && first.safeContacts[0].messageDraft == nil)
    var updated = first
    updated.safeContacts[0].messageDraft = "Can we talk?"
    var reflection = SupportNote(kind: .setback, date: date)
    reflection.subject = "A hard afternoon"
    reflection.response = "Call a friend"
    var upcoming = SupportNote(kind: .difficultDate)
    upcoming.subject = "Anniversary"
    updated.supportNotes = [reflection, upcoming]
    try vault.write(updated)
    let reopened = try vault.open()
    precondition(reopened.goals == first.goals && reopened.supportNotes == updated.supportNotes)
    precondition(reopened.safeContacts == updated.safeContacts)
    precondition(Calendar.current.isDate(reflection.date, inSameDayAs: date))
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

func verifyRecoveryTimeline() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    func date(_ day: Int) -> Date {
        cal.date(from: DateComponents(year: 2025, month: 3, day: day, hour: 12))!
    }
    var goal = RecoveryGoal(title: "Example", category: .custom, startDate: date(8), includesTime: true)
    precondition(RecoveryTimeline(goal: goal, now: date(7), calendar: cal) == nil)
    let first = RecoveryTimeline(goal: goal, now: date(8), calendar: cal, world: [])!
    precondition(first.moments.map(\.text) == ["First step"] && first.moments[0].position == 0.5)
    precondition(first.nearest(to: -1) == 0 && first.nearest(to: 2) == 0)

    let memory = Memory(date: date(9), text: "A walk 🌱")
    goal.memories = [Memory(date: date(11), text: "Later"), memory, Memory(date: date(7), text: "Before")]
    let world = [
        WorldMoment(year: 2024, month: 3, day: 9, title: "Last year"),
        WorldMoment(year: 2025, month: 3, day: 9, title: "On this date"),
        WorldMoment(year: 2025, month: 3, day: 11, title: "Tomorrow"),
    ]
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = cal.timeZone
    let local = RecoveryTimeline(goal: goal, now: date(9), calendar: buddhist, world: world)!
    precondition(local.moments.filter { $0.kind == .world }.map(\.date) == [cal.startOfDay(for: date(9))])
    goal.restart(at: date(10), trigger: "", kindness: "")
    for mode in [Tracking.consecutive, .cumulative] {
        goal.mode = mode
        let graph = RecoveryTimeline(goal: goal, now: date(10), calendar: cal, world: world)!
        precondition(graph.start == cal.startOfDay(for: date(8)) && graph.end == cal.startOfDay(for: date(10)))
        // The 23-hour day is still halfway across. All three entries remain available on it.
        precondition(graph.moments.map(\.position) == [0, 0, 0.5, 0.5, 0.5])
        precondition(graph.moments.filter { $0.kind == .milestone }.map(\.text) == ["First step", "One hour", "One day"])
        precondition(graph.moments.filter { $0.kind == .world }.map(\.text) == ["On this date"])
        let selected = graph.moments[graph.nearest(to: 0.5)]
        precondition(selected.kind == .memory(memory.id) && selected.text == memory.text)
        precondition(selected.date == cal.startOfDay(for: date(9)))
    }
    goal.mode = .gentle
    precondition(RecoveryTimeline(goal: goal, now: date(10), calendar: cal) == nil)
    print("Recovery timeline dates, overlapping moments, restarts and streak-free mode passed")
}
verifyRecoveryTimeline()

let observations = (0..<10).map { i -> DailyCheckIn in
    let when = Date().addingTimeInterval(-Double(i) * 86400.0)
    return DailyCheckIn(
        id: UUID(), date: when, mood: i < 5 ? .steady : .heavy,
        urgeLevel: i < 5 ? 8 : 2, haltFlags: i < 5 ? [.tired] : [], gratitudeNote: "")
}
precondition(Insights(entries: Array(observations.prefix(9))).association == nil)
precondition(Insights(entries: observations).comparison?.previous == 2)
precondition(Insights(entries: observations).association == .tired)

// Seed 20261224. With six entries per group, 11/6 qualifies against 5/6 exactly.
func verifyAssociationBoundary() {
    func association(lastRating: Int) -> HALTFlag? {
        let levels = [0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, lastRating]
        let entries = levels.enumerated().map { index, level in
            DailyCheckIn(
                id: UUID(), date: Date(timeIntervalSince1970: Double(index * 86_400)), mood: nil,
                urgeLevel: level, haltFlags: index >= 6 ? [.bored] : [], gratitudeNote: "")
        }
        return Insights(entries: entries).association
    }
    precondition(association(lastRating: 0) == nil)
    precondition(association(lastRating: 1) == .bored)
    precondition(association(lastRating: 2) == .bored)
}
verifyAssociationBoundary()

func verifyDayLookup() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    for (month, day) in [(3, 9), (11, 2)] {
        let start = calendar.date(from: DateComponents(year: 2025, month: month, day: day))!
        let next = calendar.date(byAdding: .day, value: 1, to: start)!
        let dates = [start, next, start.addingTimeInterval(-1), next.addingTimeInterval(-1), start]
        let entries = dates.map {
            DailyCheckIn(id: UUID(), date: $0, mood: nil, urgeLevel: nil, haltFlags: [], gratitudeNote: "")
        }
        let stats = Insights(entries: entries, calendar: calendar)
        precondition(stats.entries(on: start).map(\.date) == [next.addingTimeInterval(-1), start, start])
        precondition(stats.entries(on: next).count == 1)
        precondition(stats.entries(on: .distantFuture).isEmpty)
        precondition(!stats.hasMood && stats.comparison == nil)
    }
    let sameDay = observations.map {
        DailyCheckIn(id: UUID(), date: observations[0].date, mood: nil, urgeLevel: $0.urgeLevel,
                     haltFlags: $0.haltFlags, gratitudeNote: "")
    }
    precondition(Insights(entries: sameDay).association == nil)
    let mixed = Insights(entries: sameDay + observations.reversed())
    precondition(mixed.hasMood && mixed.comparison?.previous == 2)
    precondition(mixed.association == .tired)
}
verifyDayLookup()

func verifySevenDayComparison() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    // Span the spring daylight-saving change on March 8, 2026.
    let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 12, hour: 15))!
    let today = calendar.startOfDay(for: now)
    let recentStart = calendar.date(byAdding: .day, value: -6, to: today)!
    let previousStart = calendar.date(byAdding: .day, value: -13, to: today)!
    func entry(_ date: Date, _ mood: MoodRating?) -> DailyCheckIn {
        DailyCheckIn(id: UUID(), date: date, mood: mood, urgeLevel: nil, haltFlags: [], gratitudeNote: "")
    }
    let entries = [
        entry(now.addingTimeInterval(60), .rough), // Future entry ignored.
        entry(now, .bright), // 5 in last 7 days.
        entry(recentStart, .okay), // 3 at exact start of last 7 days -> mean 4.0.
        entry(recentStart.addingTimeInterval(-1), .heavy), // 2 at end of previous 7 days.
        entry(previousStart, .steady), // 4 at exact start of previous 7 days -> mean 3.0.
        entry(previousStart.addingTimeInterval(-1), .rough), // Older than 14 days ignored.
        entry(now, nil), // Check-in without mood ignored.
    ]
    let stats = Insights(entries: entries, now: now, calendar: calendar)
    precondition(stats.recentMood == .steady)
    precondition(stats.comparison?.recent == 4.0 && stats.comparison?.previous == 3.0)
    precondition(stats.trend == .brighter)

    let recentOnly = Insights(entries: [entry(now, .bright)], now: now, calendar: calendar)
    precondition(recentOnly.hasMood && recentOnly.recentMood == .bright && recentOnly.comparison == nil && recentOnly.trend == nil)

    let oldOnly = Insights(entries: [entry(previousStart.addingTimeInterval(-86_400), .heavy)], now: now, calendar: calendar)
    precondition(oldOnly.hasMood && oldOnly.recentMood == .heavy && oldOnly.comparison == nil && oldOnly.trend == nil)
}
verifySevenDayComparison()
print("Insight thresholds, comparisons and daylight-saving day lookup passed")
precondition(Exercise.allCases.count == 12)
let toolGroups = Exercise.Group.allCases
precondition(toolGroups.allSatisfy { !$0.practices.isEmpty })
precondition(toolGroups.flatMap(\.practices) == Exercise.allCases, "Each practice must be reachable exactly once")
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
    journal.flush()
    let firstSave = try vault.open()
    precondition(firstSave.goals == [first] && firstSave.welcomed && journal.selected == first.id)
    precondition(firstSave.revision != initialRevision && firstSave == journal.data)
    first.title = "Edited"
    journal.saveJourney(first)
    journal.flush()
    let edit = try vault.open()
    precondition(edit.goals == [first] && edit.revision != firstSave.revision)
    journal.data.waterCount += 1
    precondition(journal.data.revision != edit.revision && !journal.failure)
    var second = RecoveryGoal(
        title: "Second", category: .custom, startDate: Date().addingTimeInterval(-3800), includesTime: true)
    second.mode = .cumulative
    second.restart(at: Date(), trigger: "", kindness: "")
    journal.put(second, in: \.goals)
    let beforeMemory = journal.data.revision
    precondition(journal.remember("", on: first.startDate, for: first.id, voiceNote: Data()) == nil)
    precondition(journal.remember("", on: first.startDate, for: first.id,
                                  voiceNote: Data(count: TimeCapsule.maxVoiceBytes + 1)) == nil)
    precondition(journal.remember("  \n", on: first.startDate, for: first.id) == nil)
    precondition(journal.remember("Missing goal", on: first.startDate, for: UUID()) == nil)
    precondition(journal.data.revision == beforeMemory)
    let memory = journal.remember("  A morning walk  ", on: second.startDate, for: second.id)!
    precondition(memory.text == "A morning walk" && memory.date == second.startDate)
    precondition(journal.data.goals[0].memories == nil && journal.data.goals[1].memories == [memory])
    let clip = Data([1, 2, 3])
    let spoken = journal.remember("", on: second.startDate, for: second.id, voiceNote: clip)
    precondition(spoken?.voiceNote == clip && spoken?.text == L("Voice recording"))
    journal.put(Keepsake(name: "A", photo: Data([1, 2, 3]), memorial: true), in: \.keepsakes)
    for _ in 0..<2 {
        journal.data.checkIns.append(
            DailyCheckIn(id: UUID(), date: Date(), mood: nil, urgeLevel: nil, haltFlags: [], gratitudeNote: "Test"))
    }
    journal.flush()
    let reopened = Journal(vault: vault)
    precondition(reopened.data == journal.data && reopened.data.checkIns.count == 2)
    precondition(reopened.data.goals[0].stage(at: Date()) == first.stage(at: Date()))
    precondition(reopened.data.goals[1].stage(at: Date()) == 1 && second.accumulated >= 3800)
    precondition(journal.space == .garden)
    let original = journal.data
    for space in [HomeSpace.wilderness, .coastal, .minimal, .garden] {
        precondition(space.labels(streakFree: false).count == Growth.steps.count + 1)
        journal.space = space
        journal.flush()
        let next = Journal(vault: vault)
        precondition(next.space == space && journal.selected == first.id)
        precondition(next.data == original && journal.data == original)
    }
    journal.scenery = Scenery(sky: .dusk, weather: .fog, flowers: .sun, paint: .blue, furniture: .bench)
    precondition(Journal(vault: vault).scenery == journal.scenery && journal.data == original)
    defaults.set(Data([0]), forKey: "scenery")
    precondition(Journal(vault: vault).scenery == Scenery())
    precondition(HomeSpace.minimal.labels(streakFree: true) == ["Growing at my pace"])
    defaults.set("unrecognized", forKey: "homeSpace")
    precondition(Journal(vault: vault).space == .garden)
    print("Switching spaces preserves the journal and selection, with device-local persistence")
    let replacement = Archive()
    // Erasing right after a change must not let the unfinished save bring the old journal back.
    reopened.data.waterCount += 1
    try reopened.adopt(replacement)
    reopened.flush()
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

// Exercise calendar edge cases independently of the host's time zone.
func verifyCalendarAndRestart() {
    precondition(Growth.labels.count == Growth.steps.count + 1)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let autumn = calendar.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 12))!
    precondition(Growth.stage(from: autumn, to: autumn.addingTimeInterval(24 * 3600), calendar: calendar) == 1)
    precondition(Growth.stage(from: autumn, to: autumn.addingTimeInterval(25 * 3600), calendar: calendar) == 2)
    let endOfMonth = calendar.date(from: DateComponents(year: 2024, month: 1, day: 31))!
    let leapDay = calendar.date(from: DateComponents(year: 2024, month: 2, day: 29))!
    precondition(Growth.stage(from: endOfMonth, to: leapDay, calendar: calendar) == 6)

    var goal = RecoveryGoal(title: "Test", category: .custom, startDate: autumn, includesTime: true)
    let before = goal
    goal.restart(at: autumn.addingTimeInterval(-1), trigger: "", kindness: "")
    precondition(goal == before && goal.currentDays(now: autumn.addingTimeInterval(-1)) == 0)
    for minutes in [45, 95, 1470] {
        let newStart = autumn.addingTimeInterval(Double(minutes * 60))
        let stage = goal.stage(at: newStart)
        goal.restart(at: newStart, trigger: "", kindness: "")
        precondition(goal.gardenStart() == autumn && goal.stage(at: newStart) == stage)
        precondition(goal.elapsedInterval(now: newStart) == 0)
    }
    precondition(goal.accumulated == 1470 * 60 && goal.slips.count == 3)
    precondition(goal.slips.last?.previousStart == autumn && goal.slips.last?.previousIncludedTime == true)
    goal.preserve(at: autumn.addingTimeInterval(86400 * 400))
    goal.startDate = autumn.addingTimeInterval(86400 * 400)
    precondition(goal.stage(at: goal.startDate) >= 9)

    // A stale stage cannot index beyond the current artwork, even in an otherwise readable archive.
    var stale = RecoveryGoal(title: "Old", category: .custom, startDate: autumn, bankedDays: Int.max)
    stale.preservedStage = Int.max
    stale.preservedYears = Int.max
    precondition(stale.stage(at: autumn) == Growth.labels.count - 1)
    precondition(stale.years(at: autumn) < Int.max - 22)
    stale.bankedSeconds = Double.greatestFiniteMagnitude
    precondition(stale.gardenStart() == stale.startDate)
    stale.restart(at: autumn.addingTimeInterval(3 * 86400), trigger: "", kindness: "")
    precondition(stale.slips.count == 1)
    print("Calendar boundaries, repeated setbacks, edited dates and stale stages passed")
}
verifyCalendarAndRestart()

@MainActor func verifyPersistenceRecovery() throws {
    let name = UUID().uuidString
    let defaults = UserDefaults(suiteName: name)!
    let dir = FileManager.default.temporaryDirectory.appending(path: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    let vault = Vault(file: dir.appending(path: "journal.json"), defaults: defaults)

    // A genuine pre-versioned shape, with no optional timestamp or history keys.
    let raw = """
        [{"id":"60000000-0000-0000-0000-000000000000","title":"Ejemplo 🌱","category":"Personal Goal","startDate":12345678}]
        """
    defaults.set(Data(raw.utf8), forKey: "gb_goals")
    defaults.set(true, forKey: "unrelated")
    defaults.set(-1, forKey: "gb_waterCount")
    precondition((try? vault.open()) == nil && defaults.data(forKey: "gb_goals") == Data(raw.utf8))
    defaults.removeObject(forKey: "gb_waterCount")
    let journal = Journal(vault: vault)
    precondition(journal.readable && !journal.failure && journal.active?.includesTime == false)
    precondition(journal.active?.startDate == Date(timeIntervalSinceReferenceDate: 12_345_678))
    precondition(journal.active?.title == "Ejemplo 🌱" && defaults.bool(forKey: "unrelated"))

    // Exercise nested writes from every collection used by the primary workflows.
    let date = Date(timeIntervalSinceReferenceDate: 123_456_789)
    for (i, category) in RecoveryCategory.allCases.enumerated() {
        var goal = RecoveryGoal(
            title: "Test", category: category, startDate: date, includesTime: i.isMultiple(of: 2))
        goal.mode = Tracking.allCases[i % Tracking.allCases.count]
        goal.memories = [Memory(date: date, text: "Test")]
        journal.saveJourney(goal)
        precondition(journal.active?.id == goal.id && !journal.failure)
        journal.data.celebrated = (journal.data.celebrated ?? []) + [goal.id]
    }
    var item = Keepsake(name: "Test", note: "…", photo: Data(repeating: 7, count: 4096), goal: journal.active?.id)
    journal.put(item, in: \.keepsakes)
    item.memorial = true
    item.showInPause = false
    journal.put(item, in: \.keepsakes)
    precondition(journal.data.keepsakes == [item])
    journal.data.reasonsWhy.append(contentsOf: ["A", "A", "B"])
    journal.data.reasonsWhy.remove(at: 1)
    journal.data.warningSigns.append("Test")
    journal.data.ifThenPlans.append(IfThenPlan(cue: "Test", action: "Test"))
    journal.data.safeContacts.append(SafeContact(name: "Test", relation: "", phone: ""))
    journal.data.hapticsEnabled.toggle()
    journal.data.quiet.toggle()
    journal.data.discreet.toggle()
    journal.data.soundEnabled.toggle()
    journal.data.urgeLogs.insert(
        UrgeSurfLog(
            id: UUID(), date: date, durationSeconds: 3, intensityBefore: nil, intensityAfter: nil, bodySensation: ""
        ),
        at: 0)
    for exercise in Exercise.allCases {
        journal.data.countsByTechnique[exercise.rawValue, default: 0] += 1
        journal.data.recentSessions.insert(
            Practice(
                techniqueRaw: exercise.rawValue, cyclesCompleted: 1, durationSeconds: 5, reflections: ["Test"]),
            at: 0)
    }
    journal.data.checkIns.insert(
        DailyCheckIn(
            id: UUID(), date: date, mood: nil, urgeLevel: 0, haltFlags: [], gratitudeNote: "",
            emotions: ["Hopeful"], influence: "Test"), at: 0)
    journal.flush()
    let export = try JSONEncoder().encode(journal.data)
    let restored = try Vault.decode(export)
    let reopened = Journal(vault: vault)
    precondition(restored == journal.data && reopened.data == restored)
    precondition(reopened.data.goals.count == RecoveryCategory.allCases.count + 1)

    // Simulate an unavailable destination without relying on system permissions.
    let backup = dir.appending(path: "previous.json")
    try FileManager.default.moveItem(at: vault.file, to: backup)
    try FileManager.default.createDirectory(at: vault.file, withIntermediateDirectories: false)
    reopened.data.waterCount += 1
    reopened.flush()
    precondition(reopened.failure && reopened.data.waterCount == 1)
    try FileManager.default.removeItem(at: vault.file)
    try FileManager.default.moveItem(at: backup, to: vault.file)
    precondition((try? vault.open()) == restored)
    let pendingRevision = reopened.data.revision
    reopened.save()
    reopened.flush()
    precondition(!reopened.failure && (try? vault.open())?.revision == pendingRevision)

    var unsupported = reopened.data
    unsupported.version += 1
    precondition((try? reopened.adopt(unsupported)) == nil && reopened.data.revision == pendingRevision)
    precondition((try? vault.open()) == reopened.data)
    let unsupportedData = try JSONEncoder().encode(unsupported)
    try unsupportedData.write(to: vault.file)
    let unreadable = Journal(vault: vault)
    precondition(!unreadable.readable && unreadable.failure)
    unreadable.save()
    let unreadableData = unsupportedData
    precondition((try? Data(contentsOf: vault.file)) == unreadableData)
    precondition(unreadable.unreadableReason == .damaged)
    // Fixing the unreadable file lets retryOpen recover without relaunching.
    try export.write(to: vault.file)
    unreadable.retryOpen()
    precondition(unreadable.readable && !unreadable.failure && unreadable.unreadableReason == nil)
    print("Legacy shape, all collection mutations, export, failed-write retry and unsupported archives passed")
}
try MainActor.assumeIsolated { try verifyPersistenceRecovery() }

#if GARDEN_BENCHMARK
@MainActor func verifySavesLeaveTheMainThreadFree() throws {
    let name = UUID().uuidString
    let dir = FileManager.default.temporaryDirectory.appending(path: name)
    let defaults = UserDefaults(suiteName: name)!
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    let vault = Vault(file: dir.appending(path: "large.json"), defaults: defaults)
    let journal = Journal(vault: vault)
    var large = Archive()
    large.keepsakes = (0..<40).map { _ in
        Keepsake(name: "Photo", photo: Data((0..<200_000).map { _ in UInt8.random(in: 0...255) }))
    }
    large.checkIns = (0..<3000).map { _ in
        DailyCheckIn(id: UUID(), date: Date(), mood: .okay, urgeLevel: 2, haltFlags: [], gratitudeNote: "Test")
    }
    journal.data = large
    journal.flush()
    // One frame at 120fps is 8.3 ms. The median ignores a stray interruption from the rest of the system.
    let times = (0..<9).map { _ in
        let time = ContinuousClock().measure { journal.data.waterCount += 1 }
        // Finish each save so the next one starts its own write.
        journal.flush()
        return time
    }.sorted()
    precondition(times[4] < .milliseconds(8.3), "A save held the main thread for \(times[4])")
    let saved = try vault.open()
    precondition(saved == journal.data && saved.waterCount == 9)
    print("Saves with 40 photos and 3,000 check-ins held the main thread for \(times[4])")
}
try MainActor.assumeIsolated { try verifySavesLeaveTheMainThreadFree() }
#endif

@MainActor func verifyBugFixes() throws {
    // 1. Archive counter clamping matches Archive.validate()'s UInt32 limit.
    let name = UUID().uuidString
    let defaults = UserDefaults(suiteName: name)!
    let dir = FileManager.default.temporaryDirectory.appending(path: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    let vault = Vault(file: dir.appending(path: "bounds.json"), defaults: defaults)
    precondition(Archive.increment(Archive.maxCounter, by: 1) == Archive.maxCounter)
    precondition(Archive.increment(Archive.maxCounter - 2, by: 10) == Archive.maxCounter)
    precondition(Archive.increment(-5, by: 3) == 3)
    var capped = Archive()
    capped.waterCount = Archive.maxCounter
    capped.sessionCount = Archive.maxCounter
    capped.totalCycles = Archive.maxCounter
    capped.totalMinutes = Archive.maxCounter
    capped.countsByTechnique["box"] = Archive.maxCounter
    capped.waterCount = Archive.increment(capped.waterCount)
    capped.countsByTechnique["box"] = Archive.increment(capped.countsByTechnique["box"] ?? 0)
    try vault.write(capped)
    let reopenedCapped = try vault.open()
    precondition(reopenedCapped == capped)

    // 2. Archive.validate() rejects negative calmDrops and out-of-range urge log intensities.
    var badDrops = Archive()
    badDrops.calmDrops = -1
    precondition((try? vault.write(badDrops)) == nil)
    var badUrgeLow = Archive()
    badUrgeLow.urgeLogs = [
        UrgeSurfLog(id: UUID(), date: Date(), durationSeconds: 10, intensityBefore: -1, intensityAfter: 5, bodySensation: "")
    ]
    precondition((try? vault.write(badUrgeLow)) == nil)
    var badUrgeHigh = Archive()
    badUrgeHigh.urgeLogs = [
        UrgeSurfLog(id: UUID(), date: Date(), durationSeconds: 10, intensityBefore: 2, intensityAfter: 11, bodySensation: "")
    ]
    precondition((try? vault.write(badUrgeHigh)) == nil)

    // 3. Date-only cumulative goal with partial bankedSeconds stays "Just beginning" on start day,
    // and legacy non-midnight date-only goal restarts on the same day without silently no-oping.
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let dayStart = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 0))!
    let evening = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 18))!
    let noon = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 12))!
    var cumulative = RecoveryGoal(title: "C", category: .custom, startDate: dayStart, includesTime: false)
    cumulative.mode = .cumulative
    cumulative.bankedSeconds = 3600
    precondition(cumulative.duration(noon, calendar: cal) == "Just beginning")
    var widgetGoal = cumulative
    precondition(widgetGoal.recoveryClock(calendar: cal)!.reading(at: noon, calendar: cal).value == 0)
    widgetGoal.bankedSeconds = 2 * 86400 + 3600
    let reading = widgetGoal.recoveryClock(calendar: cal)!.reading(at: noon, calendar: cal)
    precondition(reading.unit == .days && reading.value == 2 && reading.next == dayStart.addingTimeInterval(86400))
    widgetGoal.mode = .gentle
    precondition(widgetGoal.recoveryClock() == nil)
    widgetGoal.mode = .consecutive
    widgetGoal.includesTime = true
    let timed = widgetGoal.recoveryClock()!
    let minutes = timed.reading(at: dayStart.addingTimeInterval(3599), calendar: cal)
    precondition(minutes.unit == .minutes && minutes.value == 59)
    let hour = timed.reading(at: minutes.next, calendar: cal)
    precondition(hour.unit == .hours && hour.value == 1)
    let spring = cal.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12))!
    let shortDay = RecoveryClock(start: spring, includesTime: true)
        .reading(at: spring.addingTimeInterval(23 * 3600), calendar: cal)
    precondition(shortDay.unit == .days && shortDay.value == 1)
    let legacyRaw = """
        {"id":"70000000-0000-0000-0000-000000000000","title":"Legacy","category":"Personal Goal","startDate":\(evening.timeIntervalSinceReferenceDate)}
        """
    var legacy = try JSONDecoder().decode(RecoveryGoal.self, from: Data(legacyRaw.utf8))
    precondition(!legacy.includesTime && legacy.startDate == evening)
    precondition(legacy.gardenStart(calendar: cal) == dayStart)
    legacy.restart(at: noon, trigger: "t", kindness: "k")
    precondition(legacy.slips.count == 1 && legacy.includesTime && legacy.startDate == noon)

    // 4. Extreme restart clamps bankedDays and bankedSeconds instead of dropping accumulated to 0.
    var huge = RecoveryGoal(title: "H", category: .custom, startDate: dayStart, bankedDays: Int.max)
    huge.bankedSeconds = Date.distantFuture.timeIntervalSince(.distantPast) - 10
    huge.restart(at: dayStart.addingTimeInterval(86_400 * 5), trigger: "", kindness: "")
    precondition(huge.bankedDays == Int.max)
    precondition(huge.accumulated == Date.distantFuture.timeIntervalSince(.distantPast))

    // 5. Fixing a mistaken start date recomputes stage when no setback preserved it.
    let twentyYearsAgo = cal.date(byAdding: .year, value: -20, to: dayStart)!
    var typo = RecoveryGoal(title: "Typo", category: .custom, startDate: twentyYearsAgo)
    precondition(typo.stage(at: dayStart, calendar: cal) == 14)
    typo.startDate = dayStart
    precondition(typo.stage(at: dayStart, calendar: cal) == 0)
    precondition(typo.years(at: dayStart, calendar: cal) == 0)

    // 6. adopt(..., preserveSelection: true) keeps selection when present and clears when absent.
    let jVault = Vault(file: dir.appending(path: "adopt.json"), defaults: defaults)
    let j = Journal(vault: jVault)
    let g1 = RecoveryGoal(title: "One", category: .custom, startDate: dayStart)
    let g2 = RecoveryGoal(title: "Two", category: .custom, startDate: dayStart)
    j.saveJourney(g1)
    j.saveJourney(g2)
    j.selected = g1.id
    var remote = j.data
    remote.revision = UUID()
    try j.adopt(remote, preserveSelection: true)
    precondition(j.selected == g1.id && j.lastAdoptedRevision == remote.revision)
    remote.goals = [g2]
    remote.revision = UUID()
    try j.adopt(remote, preserveSelection: true)
    precondition(j.selected == nil && j.lastAdoptedRevision == remote.revision)

    // 7. Phone sanitization rejects Unicode numerals and embedded '+'.
    precondition(SafeContact.dialableNumber("½ ١٢٣") == "")
    precondition(SafeContact.dialableNumber("+++") == "")
    precondition(SafeContact.dialableNumber("+1 (555) 123+4567") == "+15551234567")
    precondition(SafeContact.dialableNumber("  800-555-0199  ") == "8005550199")

    // 8. ReminderScheduleKey ignores memory/title edits and milestoneDates skips .gentle & uses 10:00 for date-only goals.
    var tracked = RecoveryGoal(title: "T", category: .custom, startDate: dayStart, includesTime: false)
    let keyBefore = ReminderScheduleKey(tracked)
    tracked.title = "Renamed"
    tracked.memories = [Memory(date: dayStart, text: "Nice")]
    precondition(ReminderScheduleKey(tracked) == keyBefore)
    tracked.startDate = cal.date(byAdding: .day, value: -1, to: dayStart)!
    precondition(ReminderScheduleKey(tracked) != keyBefore)
    var gentle = RecoveryGoal(title: "G", category: .anxiety, startDate: dayStart, includesTime: false)
    gentle.mode = .gentle
    let schedule = Growth.milestoneDates(for: [tracked, gentle], after: dayStart, calendar: cal)
    precondition(!schedule.isEmpty)
    precondition(schedule.allSatisfy { cal.component(.hour, from: $0) == 10 && cal.component(.minute, from: $0) == 0 })
    let gentleOnly = Growth.milestoneDates(for: [gentle], after: dayStart, calendar: cal)
    precondition(gentleOnly.isEmpty)
    print("Counter bounds, validation, date-only cumulative/legacy restarts, adopt, phone and reminders passed")
}
try MainActor.assumeIsolated { try verifyBugFixes() }

func verifyHolidayWeeks() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    calendar.firstWeekday = 1

    func checkWeek(
        _ theme: Holiday, starting year: Int, _ month: Int, _ day: Int,
        before: Holiday = .ordinary, after: Holiday = .ordinary
    ) {
        let start = calendar.date(from: DateComponents(year: year, month: month, day: day))!
        let end = calendar.date(byAdding: .day, value: 7, to: start)!
        precondition(Holiday.week(containing: start.addingTimeInterval(-1), calendar: calendar) == before)
        for offset in 0..<7 {
            let date = calendar.date(byAdding: .day, value: offset, to: start)!
            precondition(Holiday.week(containing: date, calendar: calendar) == theme)
        }
        precondition(Holiday.week(containing: end.addingTimeInterval(-1), calendar: calendar) == theme)
        precondition(Holiday.week(containing: end, calendar: calendar) == after)
    }

    checkWeek(.christmas, starting: 2026, 12, 20, after: .newYear)
    checkWeek(.newYear, starting: 2026, 12, 27, before: .christmas)
    checkWeek(.halloween, starting: 2026, 10, 25)
    checkWeek(.thanksgiving, starting: 2026, 11, 22)
    checkWeek(.thanksgiving, starting: 2023, 11, 19)  // November has a fifth Thursday.
    calendar.firstWeekday = 2
    checkWeek(.halloween, starting: 2026, 10, 26)  // Includes the daylight-saving change.
    calendar.timeZone = TimeZone(identifier: "Pacific/Auckland")!
    checkWeek(.christmas, starting: 2023, 12, 25, after: .newYear)
    checkWeek(.newYear, starting: 2024, 1, 1, before: .christmas)
    precondition(Holiday.christmas.visitor == .snowman)
    precondition(Holiday.thanksgiving.visitor == .turkey)
    for holiday in [Holiday.ordinary, .halloween, .newYear] {
        precondition(holiday.visitor == .rabbit)
    }
    print("Holiday week boundaries, Thanksgiving, daylight saving and year rollover passed")
}
verifyHolidayWeeks()

func verifyHolidayContrast() {
    func luminance(_ rgb: UInt32, tint: UInt32 = 0, opacity: Double = 0) -> Double {
        func linear(_ shift: Int) -> Double {
            let base = Double((rgb >> shift) & 255)
            let overlay = Double((tint >> shift) & 255)
            let v = (base + (overlay - base) * opacity) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }
    for dark in [false, true] {
        precondition(Holiday.ordinary.palette(dark: dark) == nil)
        let holidays = [Holiday.ordinary, .christmas, .newYear, .halloween, .thanksgiving]
        let palettes = HomeSpace.allCases.flatMap { space in
            holidays.map { space.palette(holiday: $0, dark: dark) }
        }
        for colors in palettes {
            func verifyInk(_ ink: UInt32, on surface: UInt32, tint: Double = 0) {
                let a = luminance(ink)
                let b = luminance(surface, tint: ink, opacity: tint)
                precondition((max(a, b) + 0.05) / (min(a, b) + 0.05) >= 4.5,
                             "Insufficient contrast for \(ink) on \(surface) tinted at \(tint)")
            }
            for surface in [colors.paper, colors.card] {
                verifyInk(colors.fern, on: surface)
                verifyInk(colors.berry, on: surface)
                for exercise in Exercise.allCases {
                    verifyInk(colors.practiceInk(exercise, dark: dark), on: surface, tint: Holiday.Palette.practiceTint)
                }
            }
            verifyInk(colors.fern, on: colors.paper, tint: Holiday.Palette.bannerTint)
            verifyInk(colors.berry, on: colors.paper, tint: 0.15)
        }
    }
    print("Space and holiday accent contrast passed in light and dark appearances")
}
verifyHolidayContrast()

func verifyClock() {
    for id in ["en_US@hours=h23", "es_ES"] {
        let clock = AppClock(locale: Locale(identifier: id))
        precondition(clock.locale.hourCycle == .oneToTwelve)
        for (hour, expected) in [(0, "12:00am"), (10, "10:00am"), (12, "12:00pm"), (19, "7:00pm")] {
            let label = clock.reminderTime(hour: hour).lowercased().filter { !$0.isWhitespace && $0 != "." }
            precondition(label == expected, "\(id) formatted \(hour) as \(label)")
        }
    }
    print("12-hour time, including midnight and noon, passed in English and Spanish")
}
verifyClock()

#if GARDEN_FUZZ
MainActor.assumeIsolated { runFuzzTests() }
#endif

func verifyPersonalSupport() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!
    let start = calendar.date(from: DateComponents(year: 2026, month: 3, day: 4))!
    var data = Archive()
    let keepsake = Keepsake(name: "Hidden", showInPause: false)
    data.keepsakes = [keepsake]
    let pins: Set<SupportPin> = [.memory(UUID()), .exercise("ground"), .person(UUID()), .plan(UUID()), .keepsake(keepsake.id)]
    for pin in pins {
        data.setPinned(pin, true)
        data.setPinned(pin, true)
    }
    var goal = RecoveryGoal(title: "Test", category: .custom)
    goal.memories = [Memory(date: start, text: "First"), Memory(date: now, text: "Last"),
                     Memory(date: start.addingTimeInterval(-1), text: "Old")]
    data.goals = [goal]
    for (date, helped) in [(now, true), (start, false), (now.addingTimeInterval(1), nil)] {
        data.recentSessions.append(Practice(techniqueRaw: "ground", date: date, cyclesCompleted: 0,
                                            durationSeconds: 30, helped: helped))
        data.checkIns.append(DailyCheckIn(id: UUID(), date: date, mood: helped == false ? nil : .steady,
                                         urgeLevel: nil, haltFlags: [], gratitudeNote: ""))
    }
    let restored = try Vault.decode(Vault.encode(data))
    precondition(restored.supportPins == pins && restored.supportKeepsakes.isEmpty)
    data.keepsakes[0].showInPause = true
    precondition(data.supportKeepsakes.first?.id == keepsake.id)
    for pin in pins { data.setPinned(pin, false) }
    precondition(data.supportPins == nil)
    let feedback = PracticeFeedback.totals(restored.recentSessions)
    precondition(feedback[.ground]?.helpful == 1 && feedback[.ground]?.rated == 2)
    let week = WeeklyReflection(restored, now: now, calendar: calendar)
    precondition(week.checkIns == 2 && week.sessions == 2 && week.moods == [.steady: 1])
    precondition(week.memories.map(\.text) == ["Last", "First"])
    precondition(!WeeklyReflection.isReturning(nil, now: now))
    precondition(!WeeklyReflection.isReturning(now.addingTimeInterval(-604799), now: now))
    precondition(WeeklyReflection.isReturning(now.addingTimeInterval(-604800), now: now))
    print("Support pins, feedback, weekly DST boundaries and return threshold passed")
}
try verifyPersonalSupport()

#if GARDEN_BENCHMARK
func verifyReflectionBudget() {
    let now = Date()
    var data = Archive()
    data.checkIns = (0..<3000).map { _ in
        DailyCheckIn(id: UUID(), date: now, mood: .okay, urgeLevel: nil, haltFlags: [], gratitudeNote: "")
    }
    data.recentSessions = (0..<3000).map { _ in
        Practice(techniqueRaw: "halt", date: now, cyclesCompleted: 0, durationSeconds: 30, helped: true)
    }
    let elapsed = ContinuousClock().measure {
        let week = WeeklyReflection(data, now: now, calendar: .current)
        let feedback = PracticeFeedback.totals(data.recentSessions)
        precondition(week.sessions == 3000 && week.checkIns == 3000 && feedback[.halt]?.helpful == 3000)
    }
    print("Weekly reflection and feedback, 3000 check-ins and 3000 practices: \(elapsed), budget 50 ms")
    precondition(elapsed < .milliseconds(50))
}
verifyReflectionBudget()
#endif

func verifyScenery() {
    let choices = Scenery()
    var forecasts: Set<Scenery.Weather> = []
    for day in 1...366 {
        for hour in 0..<24 {
            let conditions = choices.resolved(hour: hour, day: day)
            forecasts.insert(conditions.weather)
            let expected: Scenery.Sky = (5...6).contains(hour) ? .dawn :
                (7...16).contains(hour) ? .day : (17...18).contains(hour) ? .dusk : .night
            precondition(conditions.sky == expected)
            precondition(conditions.weather != .rainbow || expected != .night)
        }
    }
    precondition(forecasts == Set(Scenery.Weather.allCases.filter { $0 != .automatic }))
    precondition(Set(HomeSpace.coast).count == Growth.steps.count + 1)
    for night in [true, false] {
        for space in HomeSpace.allCases {
            func ambient(_ weather: Scenery.Weather) -> GardenAmbience {
                GardenAmbience(space: space, season: 1, night: night, weather: weather)
            }
            precondition(ambient(.rain) == (night ? .rainNight : .rainDay))
            precondition(ambient(.fog) == .fog && ambient(.wind) == .wind)
            if space == .coastal {
                precondition(ambient(.clear) == (night ? .surfNight : .surf))
            } else {
                precondition(ambient(.clear) == (night ? .clearNight : .sunnyDay))
            }
        }
    }
    print("All 8,784 seasonal clock and weather combinations and ambient profiles passed")
}
verifyScenery()

func verifyStory() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 12))!
    let oneYearAgo = cal.date(from: DateComponents(year: 2025, month: 12, day: 27, hour: 10))!
    let twoYearsAgo = cal.date(from: DateComponents(year: 2024, month: 12, day: 27, hour: 9))!
    let leapDay = cal.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 10))!
    let nonLeapFeb28 = cal.date(from: DateComponents(year: 2026, month: 2, day: 28, hour: 12))!
    let leapFeb28 = cal.date(from: DateComponents(year: 2028, month: 2, day: 28, hour: 12))!

    var goal = RecoveryGoal(title: "Morning walks", category: .custom, startDate: twoYearsAgo)
    goal.memories = [
        Memory(date: oneYearAgo, text: "Opted in anniversary", revisitOnThisDay: true, voiceNote: Data([4, 5])),
        Memory(date: twoYearsAgo, text: "Not opted in"),
        Memory(date: leapDay, text: "Leap day victory", revisitOnThisDay: true),
    ]
    let sealedCapsule = TimeCapsule(
        createdAt: oneYearAgo,
        unlockDate: cal.date(byAdding: .month, value: 6, to: now)!,
        title: "Future letter",
        letter: "Keep going.",
        goalID: goal.id)
    let readyCapsule = TimeCapsule(
        createdAt: twoYearsAgo,
        unlockDate: oneYearAgo,
        title: "Winter note",
        letter: "Remember how far you came.",
        voiceNote: Data(repeating: 0x42, count: 1024),
        voiceDurationSeconds: 12,
        goalID: goal.id)
    var archive = Archive(goals: [goal], welcomed: true)
    archive.keepsakes = [
        Keepsake(
            name: "Morning light", note: "Clear sky.", createdAt: oneYearAgo, revisitOnThisDay: true),
        Keepsake(name: "Undated item", note: "No date."),
    ]
    archive.checkIns = [
        DailyCheckIn(
            id: UUID(), date: now.addingTimeInterval(-3600), mood: .bright, urgeLevel: 1,
            haltFlags: [], gratitudeNote: "Cooked dinner with family", emotions: ["Grateful", "Calm"])
    ]
    archive.recentSessions = [
        Practice(
            techniqueRaw: Exercise.ground.rawValue, date: now.addingTimeInterval(-7200),
            cyclesCompleted: 0, durationSeconds: 240, reflections: ["Felt calmer after five senses."],
            helped: true)
    ]
    archive.timeCapsules = [sealedCapsule, readyCapsule]

    // Round-trip encode/decode + validation bounds
    let encoded = try Vault.encode(archive)
    let decoded = try Vault.decode(encoded)
    precondition(decoded == archive)
    var oversized = archive
    oversized.goals[0].memories?[0].voiceNote = Data(count: TimeCapsule.maxVoiceBytes + 1)
    precondition((try? Vault.encode(oversized)) == nil)
    oversized = archive
    oversized.timeCapsules = [
        TimeCapsule(
            createdAt: now, unlockDate: now, title: "Too big", letter: "",
            voiceNote: Data(count: TimeCapsule.maxVoiceBytes + 1), voiceDurationSeconds: 5)
    ]
    var rejectedOversized = false
    do { _ = try Vault.encode(oversized) } catch { rejectedOversized = true }
    precondition(rejectedOversized)

    // Unified story timeline hides sealed capsules and includes unlocked ones + all categories
    let timeline = StoryTimeline(archive: archive, space: .coastal, now: now, calendar: cal)
    let matches = timeline.grouped(by: .memory, calendar: cal, search: "ANNIVERSARY").flatMap(\.entries)
    precondition(matches.count == 1 && matches.first?.voiceNote == Data([4, 5]))
    precondition(timeline.grouped(calendar: cal, search: "no such entry").isEmpty)
    precondition(timeline.entries.contains { $0.kind == .memory && $0.body == "Opted in anniversary" })
    precondition(timeline.entries.contains { $0.kind == .photo && $0.title == "Morning light" })
    precondition(!timeline.entries.contains { $0.kind == .photo && $0.title == "Undated item" })
    precondition(timeline.entries.contains { $0.kind == .milestone })
    precondition(timeline.entries.contains { $0.kind == .victory && $0.body == "Cooked dinner with family" })
    precondition(timeline.entries.contains { $0.kind == .reflection })
    precondition(timeline.entries.contains { $0.kind == .capsule && $0.title == "Winter note" })
    precondition(!timeline.entries.contains { $0.kind == .capsule && $0.title == "Future letter" })
    precondition(!timeline.grouped(calendar: cal).isEmpty)

    // Strictly opt-in On this day + leap-day handling + global toggle
    let todayItems = OnThisDay.items(in: archive, now: now, calendar: cal)
    precondition(todayItems.count == 2)
    precondition(!todayItems.contains { $0.body == "Not opted in" })
    let leapFallback = OnThisDay.items(in: archive, now: nonLeapFeb28, calendar: cal)
    precondition(leapFallback.count == 1 && leapFallback[0].body == "Leap day victory")
    let leapYearFeb28 = OnThisDay.items(in: archive, now: leapFeb28, calendar: cal)
    precondition(leapYearFeb28.isEmpty)
    var disabledArchive = archive
    disabledArchive.onThisDayEnabled = false
    precondition(OnThisDay.items(in: disabledArchive, now: now, calendar: cal).isEmpty)

    // Year in review
    let years = YearInReview.availableYears(in: archive, now: now, calendar: cal)
    precondition(years == [2026, 2025, 2024])
    let review2026 = YearInReview(archive: archive, year: 2026, space: .coastal, now: now, calendar: cal)
    precondition(review2026.checkInCount == 1 && review2026.practiceCount == 1 && review2026.practiceMinutes == 4)
    precondition(review2026.helpfulPractices.first?.id == Exercise.ground.rawValue)
    precondition(review2026.victories.count == 1)

    // Printable PDF journey book (multi-page check)
    let manyEntries = (0..<40).map { index in
        StoryEntry(
            id: "pdf-\(index)",
            date: cal.date(byAdding: .day, value: -index * 5, to: now)!,
            kind: .memory,
            title: "Memory \(index + 1)",
            body: "A calm morning walk along the coast with time to notice the breeze and breathe deeply.",
            subtitle: "Morning walks",
            photo: nil,
            photoID: nil,
            goalID: goal.id,
            sourceID: nil)
    }
    let pdf = JourneyBookPDF.render(
        entries: manyEntries, title: "My journey book", subtitle: "2026 · 40 entries",
        space: .coastal, calendar: cal)
    precondition(pdf.count > 2000 && String(decoding: pdf.prefix(5), as: UTF8.self) == "%PDF-")
    print("Unified Story timeline, On this day, time capsules, Year in review and PDF book passed")
}
try verifyStory()

try ReviewJournal.verifyAndPrepare()
