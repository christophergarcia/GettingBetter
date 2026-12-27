import Foundation
import ImageIO

/// Built by the Mac test harness. Only Simulator and explicit phone review builds receive the sample archive.
enum ReviewJournal {
    static func make(now: Date, calendar: Calendar, photos: [Data]) -> Archive {
        precondition(photos.count == 4)
        func ago(_ days: Int, _ hour: Int = 10) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: now)!
            return min(now, calendar.date(bySettingHour: hour, minute: (days * 17) % 60, second: 0, of: day) ?? day)
        }
        var main = RecoveryGoal(
            title: "Finding my footing", category: .custom, startDate: ago(865),
            note: "Little things count, especially on the hard days.")
        let events = [
            (1, "Milo and I took the long way home. He found a pine cone and carried it the whole way."),
            (4, "I told Maya it was a hard day instead of canceling dinner."),
            (6, "Made the blueberry pancakes again. This time I remembered the baking powder."),
            (12, "Walked the bluff trail before breakfast. The fog lifted just as we got to the bend."),
            (24, "Read the last page of the book I started in spring."),
            (43, "Took the train on my own to visit Sam."),
            (78, "Made it through a rough week and kept my Friday plans."),
            (135, "Two years today. Had everyone over for tacos."),
            (191, "The first yellow zinnia opened on the balcony."),
            (279, "Brought Milo home. He fell asleep on the navy quilt."),
            (370, "I asked for a little extra time at work and got it."),
            (500, "One year. Maya brought a tiny cake with one candle."),
            (661, "Signed up for the Saturday drawing group."),
            (775, "Took my sketchbook to the park for the first time."),
            (835, "A whole month. I can see the difference in my mornings."),
            (864, "Made a plan and shared it with my sister."),
        ]
        main.memories = events.map {
            Memory(date: ago($0.0), text: $0.1, revisitOnThisDay: $0.0 == 135 || $0.0 == 500 ? true : nil)
        }
        if let oneYearAgo = calendar.date(byAdding: .year, value: -1, to: now) {
            main.memories?.insert(
                Memory(
                    date: oneYearAgo,
                    text: "Sat by the window with warm tea and wrote down three things I wanted to carry into the new year.",
                    revisitOnThisDay: true),
                at: 10)
        }
        var rest = RecoveryGoal(
            title: "Evenings offline", category: .screens, startDate: ago(123),
            bankedDays: 64, longestRunDays: 64, note: "Leave my phone charging in the kitchen.")
        rest.mode = .cumulative
        rest.slips = [
            SlipReflection(
                id: UUID(), date: rest.startDate, daysBeforeSlip: 64,
                triggerNote: "Late work messages kept me scrolling.",
                compassionateNote: "I can pick the book up again tonight.",
                previousStart: ago(187, 0), previousIncludedTime: false)
        ]
        rest.memories = [
            Memory(date: ago(3), text: "Finished a crossword with Sam after dinner."),
            Memory(date: ago(89), text: "Bought a secondhand alarm clock."),
        ]
        var art = RecoveryGoal(title: "Make time to draw", category: .custom, startDate: ago(836))
        art.mode = .gentle
        art.memories = [
            Memory(date: ago(9), text: "Filled the last page of my green sketchbook."),
            Memory(date: ago(77), text: "Showed a charcoal sketch at the library."),
        ]
        var result = Archive(goals: [main, rest, art], welcomed: true, celebrated: [main.id, rest.id, art.id])
        result.reasonsWhy = [
            "I want to be present for the little stories Maya tells over breakfast.",
            "I like waking up with enough energy to walk Milo.",
            "I want to keep making things with my hands.",
        ]
        result.warningSigns = [
            "Skipping lunch and telling myself I’m too busy.",
            "Leaving messages unread for days.", "Scrolling in bed long after midnight.",
        ]
        result.safeContacts = [
            SafeContact(name: "Maya", relation: "Sister", phone: "202-555-0148"),
            SafeContact(name: "Sam", relation: "Friend", phone: "202-555-0173"),
        ]
        result.ifThenPlans = [
            IfThenPlan(
                cue: "When I start pulling away", action: "Text Maya and ask if she’s free for a walk.",
                timesUsed: 8),
            IfThenPlan(
                cue: "When work follows me home",
                action: "Put my phone in the kitchen and take Milo around the block.", timesUsed: 13),
            IfThenPlan(
                cue: "When I can’t settle down at night", action: "Make mint tea and sketch for ten minutes.",
                timesUsed: 5),
        ]
        result.keepsakes = [
            Keepsake(
                name: "The long way home", object: "Lantern",
                note: "Our favorite bend in the trail. On clear mornings we can see the water.", photo: photos[0],
                createdAt: ago(12)),
            Keepsake(
                name: "Milo’s first morning", note: "He claimed my quilt before I even unpacked his bed.",
                photo: photos[1], goal: main.id, createdAt: ago(279), revisitOnThisDay: true),
            Keepsake(
                name: "Sunday pancakes", note: "Maya always saves me the crispy one.", photo: photos[2],
                createdAt: ago(6)),
            Keepsake(
                name: "Grandma’s zinnias", note: "From the last envelope of seeds she gave me.",
                photo: photos[3], memorial: true, showInPause: false, createdAt: ago(191)),
            Keepsake(name: "A note from Sam", object: "Lantern", note: "You don’t have to have news to call."),
            Keepsake(name: "The green sketchbook", note: "One pencil and a blank page are enough.", goal: art.id),
            Keepsake(
                name: "Bedtime ritual", note: "A real alarm clock and a library book.", goal: rest.id,
                showInPause: false),
        ]
        result.timeCapsules = [
            TimeCapsule(
                createdAt: ago(180),
                unlockDate: ago(2),
                title: "A note for winter",
                letter: "If this week feels heavy, remember how good it felt to walk the bluff trail in the morning light. You have already carried yourself through harder days.",
                photo: photos[0],
                goalID: main.id),
            TimeCapsule(
                createdAt: ago(10),
                unlockDate: calendar.date(byAdding: .month, value: 6, to: now) ?? now.addingTimeInterval(180 * 86400),
                title: "Next summer",
                letter: "I hope we are still taking the long way home and drawing on Saturday mornings.",
                goalID: main.id),
        ]
        result.supportPins = [
            .exercise("ground"), .person(result.safeContacts[0].id),
            .plan(result.ifThenPlans[0].id), .keepsake(result.keepsakes[0].id),
            .memory(main.memories![1].id),
        ]
        let notes = [
            "Coffee on the balcony", "A quiet lunch outside", "A phone call with Maya",
            "Milo waiting by the door", "A seat on the train", "The smell of fresh bread",
        ]
        let moods: [MoodRating] = [
            .steady, .bright, .okay, .steady, .heavy, .okay, .bright, .rough, .steady, .okay, .steady,
        ]
        let emotions = ["Sad", "Frustrated", "Calm", "Hopeful", "Grateful"]
        for day in 0..<865 where day < 8 || (day * 53 % 101) < 44 {
            let mood = moods[(day + day / 7) % moods.count]
            let flags: [HALTFlag] = mood.rawValue < 3 ? [.tired, .stressed] : day % 5 == 0 ? [.hungry] : []
            result.checkIns.append(
                DailyCheckIn(
                    id: UUID(), date: ago(day, day % 3 == 0 ? 8 : 19), mood: mood,
                    urgeLevel: day % 9 == 0 ? nil : 9 - mood.rawValue * 2 + day % 3 + 1,
                    haltFlags: flags, gratitudeNote: day % 4 == 0 ? notes[(day / 4) % notes.count] : "",
                    emotions: [emotions[mood.rawValue - 1]], influence: day % 13 == 4 ? "Late shift" : nil))
        }
        let exercises: [(Exercise, String)] = [
            (.ground, "Warm mug, rain on the roof, both feet on the floor."),
            (.breathe, ""), (.gratitude, "Dinner with Maya and a walk before dark."),
            (.urge, "Tension in my shoulders eased as I sat on the porch."),
            (.mindful, ""), (.breathe, ""), (.activity, "Take my sketchbook outside."),
            (.kind, "It’s fine to take a break."), (.halt, "Tired"), (.ground, ""),
        ]
        for i in 0..<173 {
            let (exercise, note) = exercises[i % exercises.count]
            let date = ago(i < 4 ? i * 2 : i * 5, 17)
            let seconds = 90 + (i * 37) % 300
            let cycles = exercise == .breathe ? seconds / 10 : 0
            result.recentSessions.append(
                Practice(
                    techniqueRaw: exercise.rawValue, date: date, cyclesCompleted: cycles,
                    durationSeconds: seconds, reflections: note.isEmpty ? [] : [note],
                    helped: i % 4 == 2 ? nil : i % 7 != 5))
            if exercise == .urge {
                result.urgeLogs.append(
                    UrgeSurfLog(
                        id: UUID(), date: date, durationSeconds: seconds,
                        intensityBefore: 6 + i % 3, intensityAfter: 2 + i % 4, bodySensation: note))
            }
            result.countsByTechnique[exercise.rawValue, default: 0] += 1
            result.totalMinutes += seconds / 60
            result.totalCycles += cycles
        }
        result.sessionCount = result.recentSessions.count
        result.waterCount = 238
        return result
    }
}

extension ReviewJournal {
    static func verifyAndPrepare() throws {
        let photos = try ["trail", "dog", "pancakes", "garden"].map { name in
            let bytes = try Data(contentsOf: URL(fileURLWithPath: "Tests/ReviewPhotos/\(name).jpg"))
            guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                CGImageSourceGetCount(source) == 1
            else { throw CocoaError(.fileReadCorruptFile) }
            return bytes
        }
        precondition(Set(photos).count == 4)
        let now = Date()
        let sample = make(now: now, calendar: .current, photos: photos)
        let data = try Vault.encode(sample)
        let copy = try Vault.decode(data)
        precondition(copy == sample)
        precondition(copy.goals.count == 3 && copy.goals.flatMap { $0.memories ?? [] }.count == 21)
        precondition(copy.keepsakes.compactMap(\.photo) == photos)
        precondition(copy.supportKeepsakes.allSatisfy { !$0.memorial })
        precondition((copy.timeCapsules ?? []).count == 2)
        precondition(!OnThisDay.items(in: copy, now: now, calendar: .current).isEmpty)
        precondition(copy.checkIns.count == 382 && copy.sessionCount == 173)
        precondition(copy.sessionCount == copy.recentSessions.count)
        precondition(copy.countsByTechnique.values.reduce(0, +) == copy.sessionCount)
        let week = WeeklyReflection(copy, now: now, calendar: .current)
        precondition(week.sessions == 4 && week.checkIns == 7 && week.memories.count == 4)
        precondition(copy.checkIns.allSatisfy { $0.date <= now })
        print(
            "Review journal verified: \(copy.checkIns.count) check-ins, \(copy.sessionCount) practices, 21 memories, 4 photos, 2 capsules"
        )
        if let output = ProcessInfo.processInfo.environment["GB_REVIEW_SAMPLE"] {
            try data.write(to: URL(fileURLWithPath: output), options: .atomic)
        }
    }
}
