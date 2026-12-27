import Foundation
import GameplayKit

/// The seed controls the scenario. UUIDs for temporary storage are always fresh.
private struct Campaign {
    let seed: UInt64
    let random: GKMersenneTwisterRandomSource
    let calendars: [Calendar] = [
        "America/Los_Angeles", "Europe/London", "Australia/Lord_Howe", "Pacific/Auckland",
        "Asia/Kathmandu", "UTC",
    ].map {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: $0)!
        return calendar
    }

    init(seed: UInt64) {
        self.seed = seed
        random = GKMersenneTwisterRandomSource(seed: seed)
    }

    func pick<T>(_ values: [T]) -> T { values[random.nextInt(upperBound: values.count)] }
    func number(_ limit: Int) -> Int { random.nextInt(upperBound: limit) }
    func date() -> Date {
        // Mix month ends, leap days and clock changes with arbitrary times over 40 years.
        let edges = [951_782_400, 1_706_659_200, 1_741_514_400, 1_793_523_600, 1_767_225_600]
        let seconds =
            random.nextBool() ? pick(edges) + number(172_801) - 86_400 : 946_684_800 + number(1_262_304_000)
        return Date(timeIntervalSince1970: Double(seconds))
    }

    func check(_ success: Bool, _ detail: @autoclosure () -> String, line: UInt = #line) throws {
        if !success {
            throw Failure(description: "Fuzz.swift:\(line) \(detail())")
        }
    }

    struct Failure: Error, CustomStringConvertible { let description: String }

    func milestone(timelines: Campaign) throws {
        let calendar = pick(calendars)
        let start = date()
        let index = number(Growth.steps.count)
        let (unit, amount) = Growth.steps[index]
        let boundary = calendar.date(byAdding: unit, value: amount, to: start)!
        let offset = pick([-1, 0, 1])
        let now = boundary.addingTimeInterval(Double(offset))
        let stage = Growth.stage(from: start, to: now, calendar: calendar)
        try check(
            stage == index + (offset < 0 ? 0 : 1),
            "stage \(stage) start \(start) zone \(calendar.timeZone.identifier) step \(index) offset \(offset)")

        guard timelines.number(10) == 0 else { return }
        var goal = RecoveryGoal(title: "Example", category: .custom, startDate: start, includesTime: true)
        let memories = (0..<8).map { i in
            let fraction = Double(timelines.number(11)) / 10
            return Memory(date: start.addingTimeInterval(now.timeIntervalSince(start) * fraction), text: "Note \(i)")
        }
        goal.memories = memories
        let input = "\(start)...\(now) \(calendar.timeZone.identifier) notes \(memories.map(\.date))"
        guard let graph = RecoveryTimeline(goal: goal, now: now, calendar: calendar, world: []) else {
            throw Failure(description: "Missing timeline \(input)")
        }
        let points = graph.moments.map(\.position)
        try check(
            points.count == stage + 1 + memories.count && points == points.sorted()
                && points.allSatisfy { (0...1).contains($0) }, "timeline \(input) points \(points)")
        let x = Double(timelines.number(1201) - 100) / 1000
        let selected = graph.nearest(to: x)
        let distances = points.map { abs($0 - min(1, max(0, x))) }
        try check(
            points.indices.contains(selected) && distances[selected] <= distances.min()! + 1e-12,
            "scrub \(x) selected \(selected) for \(input) points \(points)")
    }

    func restart() throws {
        var goal = RecoveryGoal(
            title: "Example", category: .custom, startDate: date(), includesTime: random.nextBool())
        goal.mode = pick(Tracking.allCases)
        let first = goal.anchorDate
        for _ in 0..<(1 + number(4)) {
            let old = goal
            let interval = pick([-1, 0, 1, 3600, 86_399, 86_400, 90_000, number(700_000_000)])
            let now = old.anchorDate.addingTimeInterval(Double(interval))
            goal.restart(at: now, trigger: "", kindness: "")
            if interval < 0 {
                try check(goal == old, "early restart at \(now) from \(old.anchorDate)")
                continue
            }
            try check(
                goal.accumulated == now.timeIntervalSince(first) && goal.elapsedInterval(now: now) == 0
                    && goal.slips.count == old.slips.count + 1 && goal.slips.first?.previousStart == old.startDate
                    && goal.stage(at: now) >= old.stage(at: now) && goal.gardenStart() == first,
                "restart \(first) at \(now) from \(old.startDate), bank \(old.accumulated) -> \(goal.accumulated)")
        }
    }

    func reminders(groups: Campaign) throws {
        let cal = pick(calendars)
        let now = date()
        var goal = RecoveryGoal(
            title: "Example", category: .custom, startDate: date(), includesTime: random.nextBool())
        goal.mode = pick(Tracking.allCases)
        let values = Growth.milestoneDates(for: [goal, goal], after: now, calendar: cal)
        try check(
            values == Set(values).sorted() && values.allSatisfy { $0 > now }
                && (goal.tracking != .gentle || values.isEmpty)
                && (goal.includesTime || values.allSatisfy { cal.component(.hour, from: $0) == 10 }),
            "reminders \(goal.mode!) \(goal.startDate) after \(now) in \(cal.timeZone.identifier): \(values)")
        if goal.tracking != .gentle && goal.startDate.timeIntervalSince(now) > 86_400 {
            try check(!values.isEmpty, "no reminders for future goal \(goal.startDate) after \(now)")
        }

        guard groups.number(25) == 0 else { return }
        var goals = [goal]
        for _ in 0..<groups.pick([3, 6, 12]) {
            var other = RecoveryGoal(
                title: "Other", category: .custom, startDate: now.addingTimeInterval(Double(groups.number(604_800))),
                includesTime: groups.random.nextBool())
            other.mode = groups.pick(Tracking.allCases)
            if other.tracking == .cumulative { other.bankedDays = groups.number(10) }
            goals.append(other)
        }
        let dates = goals.flatMap { Growth.milestoneDates(for: [$0], after: now, calendar: cal) }
        let expected = Set(dates).sorted().prefix(60)
        goals.insert(groups.pick(goals), at: 0)
        let merged = Growth.milestoneDates(for: goals, after: now, calendar: cal)
        try check(
            merged.elementsEqual(expected),
            "merged reminders after \(now) in \(cal.timeZone.identifier) for \(goals.map(ReminderScheduleKey.init))"
                + " expected \(expected), got \(merged)")
    }

    func insights() throws {
        let cal = pick(calendars)
        let base = cal.startOfDay(for: date())
        let flag = pick(HALTFlag.allCases)
        let paired = random.nextBool()
        let levels = (0..<(1 + number(12))).map { _ in number(10) }
        let size = paired ? 2 * levels.count : number(28)
        var entries = [DailyCheckIn]()
        for i in 0..<size {
            let marked = i % 2 == 0
            // Paired groups differ by exactly one, including fractional group means.
            let level = paired ? levels[i / 2] + (marked ? 1 : 0) : (number(4) == 0 ? nil : number(11))
            let delta = paired ? i * 86_400 : pick([-1, 0, 1, 86_399, 86_400, number(864_000)])
            entries.append(
                DailyCheckIn(
                    id: UUID(), date: base.addingTimeInterval(Double(delta)), mood: MoodRating(rawValue: number(6)),
                    urgeLevel: level, haltFlags: marked ? [flag] : [], gratitudeNote: ""))
        }
        let now = cal.date(byAdding: .day, value: 13, to: base) ?? base
        let stats = Insights(entries: entries, now: now, calendar: cal)
        let sorted = entries.sorted { $0.date > $1.date }
        let day = sorted.filter { cal.isDate($0.date, inSameDayAs: base) }
        let moods = sorted.compactMap { $0.mood?.rawValue }
        let today = cal.startOfDay(for: now)
        let recentStart = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let previousStart = cal.date(byAdding: .day, value: -13, to: today) ?? recentStart
        let recentMoods = sorted.filter { $0.date >= recentStart && $0.date <= now }.compactMap { $0.mood?.rawValue }
        let previousMoods = sorted.filter { $0.date >= previousStart && $0.date < recentStart }.compactMap { $0.mood?.rawValue }
        try check(
            stats.entries(on: base).elementsEqual(day) && stats.hasMood == !moods.isEmpty
                && (stats.comparison != nil) == (!recentMoods.isEmpty && !previousMoods.isEmpty),
            "day lookup \(base) \(cal.timeZone.identifier) dates \(entries.map(\.date))")
        if let comparison = stats.comparison {
            try check(
                comparison.recent == Double(recentMoods.reduce(0, +)) / Double(recentMoods.count)
                    && comparison.previous == Double(previousMoods.reduce(0, +)) / Double(previousMoods.count),
                "mood windows recent \(recentMoods) previous \(previousMoods)")
        }
        let rated = entries.filter { $0.urgeLevel != nil }
        let yes = rated.filter { !$0.haltFlags.isEmpty }.compactMap(\.urgeLevel)
        let no = rated.filter { $0.haltFlags.isEmpty }.compactMap(\.urgeLevel)
        let days = Set(rated.map { cal.startOfDay(for: $0.date) }).count
        // Compare the means with integer arithmetic for these small groups.
        let qualifies =
            days >= 5 && min(yes.count, no.count) >= 5
            && yes.reduce(0, +) * no.count >= (no.reduce(0, +) + no.count) * yes.count
        try check(
            stats.association == (qualifies ? flag : nil),
            "association \(flag) days \(days) with \(yes) without \(no) expected \(qualifies)")
    }

    func counter() throws {
        let cap = Archive.maxCounter
        let extremes = [Int.min, -1, 0, 1, cap - 1, cap, cap + 1, Int.max, number(1_000_000_000)]
        let base = random.nextBool() ? pick(extremes) : number(1_000_000_000) * 5
        let delta = random.nextBool() ? pick(extremes) : number(1_000_000_000) * 5
        let want = min(cap, Int(UInt32(clamping: base)) + Int(UInt32(clamping: delta)))
        try check(Archive.increment(base, by: delta) == want, "counter \(base) + \(delta) expected \(want)")
    }

    func archive(choices: Campaign) throws {
        var archive = Archive()
        let level = number(11)
        let note = pick(["", "🌱", "こんにちは", "mañana\n🪴", "e\u{301}", " "])
        archive.checkIns = [
            DailyCheckIn(
                id: UUID(), date: date(), mood: pick(MoodRating.allCases),
                urgeLevel: level, haltFlags: [pick(HALTFlag.allCases)], gratitudeNote: note)
        ]
        // Exercise optional fields and multi-selection without perturbing existing replay seeds.
        let entry = DailyCheckIn(
            id: UUID(), date: choices.date(),
            mood: choices.random.nextBool() ? choices.pick(MoodRating.allCases) : nil,
            urgeLevel: choices.random.nextBool() ? level : nil,
            haltFlags: HALTFlag.allCases.filter { _ in choices.random.nextBool() }, gratitudeNote: note,
            emotions: ["Calm", "Sad", "Hopeful", "Grateful"].filter { _ in choices.random.nextBool() },
            influence: choices.random.nextBool() ? note : nil)
        archive.checkIns.append(entry)
        archive.keepsakes = [Keepsake(name: note, photo: Data(repeating: UInt8(level), count: number(256)))]
        let calendar = calendars[level % calendars.count]
        let hour = calendar.component(.hour, from: entry.date)
        let day = calendar.ordinality(of: .day, in: .year, for: entry.date) ?? 1
        let conditions = Scenery().resolved(hour: hour, day: day)
        try check(conditions.sky != .automatic && conditions.weather != .automatic &&
                  conditions.resolved(hour: (hour+1)%24, day: day+1) == conditions,
                  "unexpected conditions day \(day), hour \(hour)")
        let pin = SupportPin.keepsake(archive.keepsakes[0].id)
        archive.setPinned(pin, true)
        archive.setPinned(pin, level > 0)
        try check((archive.supportPins?.contains(pin) == true) == (level > 0), "pin level \(level)")
        let feedback: Bool? = level == 0 ? nil : level.isMultiple(of: 2)
        archive.recentSessions = [Practice(techniqueRaw: "halt", date: entry.date, cyclesCompleted: 0,
                                           durationSeconds: 1, helped: feedback)]
        let summary = WeeklyReflection(archive, now: entry.date, calendar: calendars[level % calendars.count])
        try check(summary.sessions == 1 && summary.checkIns >= 1, "missing current entry \(entry.date)")
        archive.waterCount = number(1_000_000)
        let restored = try Vault.decode(Vault.encode(archive))
        try check(archive == restored, "archive round trip level \(level) note \(note.debugDescription)")
        archive.waterCount = pick([-1, Archive.maxCounter + 1])
        try check((try? Vault.encode(archive)) == nil, "invalid water count \(archive.waterCount) accepted")
    }
}

extension Campaign {
    @MainActor func journalSequence(reviews: Campaign) throws {
        let name = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appending(path: name)
        let defaults = UserDefaults(suiteName: name)!
        let vault = Vault(file: root.appending(path: "test.json"), defaults: defaults)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: root)
        }
        let now = reviews.date()
        let zone = reviews.pick(calendars)
        let review = ReviewJournal.make(now: now, calendar: zone, photos: (1...4).map { Data([UInt8($0)]) })
        let copy = try Vault.decode(Vault.encode(review))
        try check(copy == review && copy.checkIns.count == 382 && copy.recentSessions.count == 173,
                  "sample journal round trip at \(now), zone \(zone.timeZone.identifier)")
        let week = WeeklyReflection(review, now: now, calendar: zone)
        try check(week.checkIns == 7 && week.sessions == 4 && week.memories.count == 4,
                  "review date \(now), zone \(zone.timeZone.identifier)")
        var journal = Journal(vault: vault)
        var expected = [RecoveryGoal]()
        enum Action: CaseIterable { case add, edit, remove, switchSpace, reopen, reset, rejectSave }
        var trace = [String]()
        defer { journal.flush() }
        for step in 0..<25 {
            let index = expected.isEmpty ? 0 : number(expected.count)
            let next: Action = expected.isEmpty ? .add : pick(Action.allCases)
            trace.append("\(next)@\(index)")
            switch next {
            case .add:
                let goal = RecoveryGoal(
                    title: "Goal \(step)", category: pick(RecoveryCategory.allCases),
                    startDate: date(), includesTime: random.nextBool())
                journal.saveJourney(goal)
                expected.append(goal)
            case .edit:
                expected[index].title = "Edit \(step)"
                journal.saveJourney(expected[index])
            case .remove:
                let id = expected.remove(at: index).id
                journal.data.goals.removeAll { $0.id == id }
            case .switchSpace:
                let before = journal.data
                journal.space = pick(HomeSpace.allCases)
                try check(journal.data == before, "space altered archive \(trace)")
            case .reopen:
                let space = journal.space
                journal.flush()
                journal = Journal(vault: vault)
                try check(journal.readable && journal.space == space, "relaunch \(trace)")
            case .reset:
                try journal.adopt(Archive())
                expected.removeAll()
            case .rejectSave:
                var invalid = journal.data
                invalid.sessionCount = -1
                journal.flush()
                let before = try vault.open()
                try check((try? vault.write(invalid)) == nil, "invalid journal accepted \(trace)")
                try check(try vault.open() == before, "failed write replaced journal \(trace)")
            }
            try check(!journal.failure && journal.data.goals == expected, "journal operations \(trace)")
        }
        journal.flush()
        try check(try vault.open() == journal.data, "final save \(trace)")
    }

    @MainActor func run() throws {
        // Keep group generation independent so existing cases replay with the same inputs.
        let groups = Campaign(seed: seed &+ 1)
        let timelines = Campaign(seed: seed &+ 2)
        let choices = Campaign(seed: seed &+ 3)
        let reviews = Campaign(seed: seed &+ 4)
        let full = ProcessInfo.processInfo.environment["GARDEN_FUZZ_FULL"] == "1"
        let suites: [(String, Int, () throws -> Void)] = full ? [
            ("milestones", 30_000, { try milestone(timelines: timelines) }), ("restarts", 15_000, restart),
            ("reminders", 5_000, { try reminders(groups: groups) }), ("insights", 20_000, insights),
            ("counters", 25_000, counter), ("archives", 5_000, { try archive(choices: choices) }),
            ("journal sequences", 40, { try journalSequence(reviews: reviews) }),
        ] : [
            ("milestones", 1_500, { try milestone(timelines: timelines) }), ("restarts", 750, restart),
            ("reminders", 250, { try reminders(groups: groups) }), ("insights", 1_000, insights),
            ("counters", 1_250, counter), ("archives", 250, { try archive(choices: choices) }),
            ("journal sequences", 10, { try journalSequence(reviews: reviews) }),
        ]
        var count = 0
        for (name, cases, test) in suites {
            for i in 1...cases {
                do { try test() } catch { throw Failure(description: "\(name) case \(i), seed \(seed): \(error)") }
            }
            count += cases
            print("Passed \(cases) \(name)")
        }
        print("Passed \(count) fuzz cases, seed \(seed)")
    }
}

@MainActor func runFuzzTests() {
    let raw = ProcessInfo.processInfo.environment["GARDEN_FUZZ_SEED"] ?? String(UInt64.random(in: .min ... .max))
    guard let seed = UInt64(raw) else {
        FileHandle.standardError.write(Data("error: GARDEN_FUZZ_SEED must be an unsigned integer\n".utf8))
        exit(1)
    }
    FileHandle.standardError.write(Data("Replay with GARDEN_FUZZ_SEED=\(seed) Tests/run.sh\n".utf8))
    do { try Campaign(seed: seed).run() } catch {
        FileHandle.standardError.write(Data("error: \(error)\n".utf8))
        exit(1)
    }
}
