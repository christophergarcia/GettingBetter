import Foundation
import Observation
#if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
import UIKit
#endif

func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

@MainActor @Observable final class Journal {
    // Publish a finished value. Mutating data.revision in data's didSet re-entered
    // Observation's modify accessor and crashed optimized builds on the first save.
    private var snapshot: Archive
    var data: Archive {
        get { snapshot }
        set {
            var next = newValue
            next.revision = UUID()
            snapshot = next
            save()
        }
    }
    enum UnreadableReason: Equatable { case locked, damaged }
    private(set) var failure = false
    private(set) var readable = false
    private(set) var unreadableReason: UnreadableReason?
    private(set) var lastAdoptedRevision: UUID?
    let vault: Vault
    // Encoding a long journal with photos takes many frames, so it happens on this queue.
    // Only one write runs at a time and the next always takes the newest snapshot.
    @ObservationIgnored private let disk = DispatchQueue(
        label: "com.cmgarcia.gettingbetter.journal", qos: .userInitiated)
    @ObservationIgnored private var writeID = 0
    @ObservationIgnored private var writing = false
    @ObservationIgnored private var changedWhileWriting = false
    enum Destination: Hashable { case garden, journey, tools, plan }
    var welcomeBack = false
    var destination = Destination.garden
    // Appearance belongs to this device. Switching never rewrites or syncs the journal.
    var space: HomeSpace = .garden {
        didSet {
            if !preview && space != oldValue { vault.defaults.set(space.rawValue, forKey: "homeSpace") }
        }
    }
    var scenery = Scenery() {
        didSet {
            guard !preview, scenery != oldValue else { return }
            vault.defaults.set(try? JSONEncoder().encode(scenery), forKey: "scenery")
        }
    }
    var selected: UUID?
    private(set) var preview = false
    var active: RecoveryGoal? {
        data.goals.first { $0.id == selected } ?? data.goals.first
    }
    init(vault: Vault = .local) {
        defer {
            if !preview, let bytes = self.vault.defaults.data(forKey: "scenery"),
               let saved = try? JSONDecoder().decode(Scenery.self, from: bytes) {
                scenery = saved
            }
            if !preview, let stored = self.vault.defaults.string(forKey: "homeSpace") {
                space = HomeSpace(rawValue: stored) ?? .garden
            }
            #if targetEnvironment(simulator)
            if Self.testing["GARDEN_REVIEW_TAB"] == "plan" { destination = .plan }
            if preview || self.vault.defaults !== UserDefaults.standard,
                let raw = Self.testing["GARDEN_TEST_SPACE"], let style = HomeSpace(rawValue: raw)
            {
                space = style
            }
            #endif
        }
        #if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
        // Use a per-test file with production disk writes, including optimized builds.
        // The same test can relaunch the app without ever opening a user's journal.
        if let raw = Self.testing["GARDEN_TEST_ID"],
           let id = UUID(uuidString: raw)?.uuidString,
           let defaults = UserDefaults(suiteName: "UITest-" + id) {
            let file = URL.temporaryDirectory.appending(path: "GardenTests/\(id)/history.json")
            let isolated = Vault(file: file, defaults: defaults)
            self.vault = isolated
            snapshot = Archive()
            openVault(isolated, seedSampleIfNew: true)
            return
        }
        #endif
        self.vault = vault
        snapshot = Archive()
        #if DEBUG || targetEnvironment(simulator) || GARDEN_DEVICE_TEST
        if let days = Self.sampleDays {
            preview = true
            if days >= 0 { snapshot = Self.sample(days: days) }
            readable = true
            return
        }
        #endif
        openVault(vault, seedSampleIfNew: false)
    }

    func retryOpen() {
        guard !readable && !preview else { return }
        openVault(vault, seedSampleIfNew: false)
    }

    private func openVault(_ target: Vault, seedSampleIfNew: Bool) {
        do {
            #if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
            let isNew = seedSampleIfNew && !FileManager.default.fileExists(atPath: target.file.path)
            #endif
            #if targetEnvironment(simulator) || (GB_PHONE_REVIEW && os(iOS))
            // Seed once, before open() creates an empty vault. Never alter an existing journal.
            #if targetEnvironment(simulator)
            // UI tests get the same default in temporary storage unless they request a specific fixture.
            let review = target.file == Vault.local.file || (seedSampleIfNew && Self.sampleDays == nil)
            #else
            let review = target.file == Vault.local.file
            #endif
            if review && !FileManager.default.fileExists(atPath: target.file.path) {
                guard let url = Bundle.main.url(forResource: "ReviewJournal", withExtension: "json") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                let sample = try Vault.decode(Data(contentsOf: url))
                try target.write(sample)
                target.defaults.set(HomeSpace.coastal.rawValue, forKey: "homeSpace")
            }
            #endif
            snapshot = try target.open()
            #if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
            if isNew, let days = Self.sampleDays, days >= 0 {
                if Self.testing["GARDEN_TEST_RETURN"] == "1" {
                    target.defaults.set(Date().addingTimeInterval(-8 * 86400), forKey: "lastVisit")
                }
                snapshot = Self.sample(days: days)
                try target.write(snapshot)
            }
            #endif
            readable = true
            failure = false
            unreadableReason = nil
        } catch {
            readable = false
            failure = true
            unreadableReason = Self.classify(error)
        }
    }

    private static func classify(_ error: Error) -> UnreadableReason {
        if error is DecodingError { return .damaged }
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain,
            [
                CocoaError.coderInvalidValue.rawValue,
                CocoaError.coderReadCorrupt.rawValue,
                CocoaError.fileReadCorruptFile.rawValue,
            ].contains(nsError.code)
        {
            return .damaged
        }
        return .locked
    }
    #if DEBUG || targetEnvironment(simulator) || GARDEN_DEVICE_TEST
    #if GARDEN_DEVICE_TEST
    // The device test only ever shows synthetic data in a temporary file, however it's opened.
    private static let testing = [
        "GARDEN_TEST_ID": UUID().uuidString, "GARDEN_TEST_DAYS": "9000", "GARDEN_TEST_SCROLL": "1",
    ]
    #else
    private static var testing: [String: String] { ProcessInfo.processInfo.environment }
    #endif
    private static var sampleDays: Int? {
        Self.testing["GARDEN_TEST_DAYS"].flatMap(Int.init)
    }
    private static func sample(days: Int) -> Archive {
        let date = Calendar.current.date(byAdding: .day, value: -min(days, 36500), to: Date()) ?? Date()
        let goal = RecoveryGoal(title: L("Finding my way"), category: .custom, startDate: date)
        var result = Archive(goals: [goal], welcomed: true, celebrated: [goal.id])
        #if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
        if let fixture = Self.testing["GARDEN_TEST_MOMENTS"] {
            func day(_ offset: Int) -> Date {
                Calendar.current.date(byAdding: .day, value: offset, to: goal.startDate) ?? goal.startDate
            }
            if fixture == "long" {
                result.goals[0].memories = (0..<3000).map {
                    Memory(date: day($0 * 3), text: "A walk by the river, \($0).")
                }
            } else {
                let span = min(days, 36500)
                result.goals[0].memories = [
                    Memory(date: day(span * 3 / 4), text: "We watched the sunrise from the trail."),
                    Memory(date: day(span / 2), text: "Made pancakes with my sister."),
                    Memory(date: day(span / 2), text: "Called a friend."),
                    Memory(date: day(span / 5), text: "Finished my first sketchbook."),
                ]
                var gentle = RecoveryGoal(title: "Personal Goal", category: .custom, startDate: date)
                gentle.mode = .gentle
                result.goals.append(gentle)
            }
        }
        if Self.testing["GARDEN_TEST_SCROLL"] == "1" {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let size = CGSize(width: 1024, height: 768)
            let photo = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) {
                UIColor.systemTeal.setFill()
                $0.fill(CGRect(origin: .zero, size: size))
                // Flat color compresses to almost nothing. Give it the detail of a real photo.
                for y in stride(from: 0, to: 768, by: 8) {
                    for x in stride(from: 0, to: 1024, by: 8) {
                        UIColor(
                            hue: .random(in: 0...1), saturation: 0.5, brightness: .random(in: 0.3...1), alpha: 1
                        ).setFill()
                        $0.fill(CGRect(x: x, y: y, width: 8, height: 8))
                    }
                }
            }
            result.keepsakes = (1...120).map { index in
                Keepsake(name: "Memory \(index)", note: "A quiet day in the garden.",
                         photo: index.isMultiple(of: 3) ? photo : nil)
            }
            let now = Date()
            result.checkIns = (0..<3000).map { index in
                DailyCheckIn(id: UUID(), date: now.addingTimeInterval(-86400 * Double(index)),
                             mood: MoodRating(rawValue: index % 5 + 1), urgeLevel: index % 11,
                             haltFlags: index.isMultiple(of: 2) ? [.lonely] : [], gratitudeNote: "")
            }
            result.recentSessions = (0..<300).map { index in
                Practice(
                    techniqueRaw: Exercise.allCases[index % Exercise.allCases.count].rawValue,
                    date: now.addingTimeInterval(-86400 * Double(index)), cyclesCompleted: 3, durationSeconds: 240,
                    reflections: ["A quiet moment."])
            }
            result.sessionCount = result.recentSessions.count
        }
        #endif
        return result
    }
    #endif
    func adopt(_ value: Archive, preserveSelection: Bool = false) throws {
        guard readable && !preview else { throw CocoaError(.fileWriteNoPermission) }
        // An earlier change must never land on top of the journal that replaces it.
        flush()
        try vault.write(value)
        lastAdoptedRevision = value.revision
        snapshot = value
        if preserveSelection, let selected, value.goals.contains(where: { $0.id == selected }) {
            self.selected = selected
        } else {
            selected = nil
        }
        failure = false
    }

    func save() {
        guard readable && !preview else { return }
        guard !writing else {
            changedWhileWriting = true
            return
        }
        writing = true
        changedWhileWriting = false
        writeID += 1
        let id = writeID, value = snapshot, vault = vault
        disk.async {
            let saved = (try? vault.write(value)) != nil
            DispatchQueue.main.async { self.finishWrite(id, saved: saved) }
        }
    }

    private func finishWrite(_ id: Int, saved: Bool) {
        // flush() has already written something newer.
        guard id == writeID, writing else { return }
        writing = false
        if failure == saved { failure = !saved }
        if changedWhileWriting { save() }
    }

    /// Finish saving before returning. Call this when the app may be suspended or closed.
    func flush() {
        guard writing else { return }
        disk.sync {}
        writing = false
        changedWhileWriting = false
        do {
            try vault.write(snapshot)
            failure = false
        } catch { failure = true }
    }
    func put<T: Identifiable>(_ item: T, in key: WritableKeyPath<Archive, [T]>) {
        var next = snapshot
        next.upsert(item, in: key)
        data = next
    }

    @discardableResult
    func remember(_ text: String, on date: Date, for goalID: UUID, revisitOnThisDay: Bool = false, voiceNote: Data? = nil) -> Memory? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let voiceNote, !(1...TimeCapsule.maxVoiceBytes).contains(voiceNote.count) { return nil }
        guard !trimmed.isEmpty || voiceNote != nil,
            var goal = data.goals.first(where: { $0.id == goalID }) else { return nil }
        let memory = Memory(date: date, text: trimmed.isEmpty ? L("Voice recording") : trimmed,
                            revisitOnThisDay: revisitOnThisDay ? true : nil, voiceNote: voiceNote)
        goal.memories = [memory] + (goal.memories ?? [])
        put(goal, in: \.goals)
        return memory
    }

    func saveCapsule(_ capsule: TimeCapsule) {
        var next = snapshot
        var list = next.timeCapsules ?? []
        if let index = list.firstIndex(where: { $0.id == capsule.id }) {
            list[index] = capsule
        } else {
            list.insert(capsule, at: 0)
        }
        next.timeCapsules = list
        data = next
    }

    func deleteCapsule(_ id: UUID) {
        var next = snapshot
        var list = next.timeCapsules ?? []
        list.removeAll { $0.id == id }
        next.timeCapsules = list
        data = next
    }

    func saveJourney(_ goal: RecoveryGoal) {
        var next = snapshot
        next.upsert(goal, in: \.goals)
        next.welcomed = true
        data = next
        selected = goal.id
    }
}

private extension Archive {
    mutating func upsert<T: Identifiable>(_ item: T, in key: WritableKeyPath<Archive, [T]>) {
        if let i = self[keyPath: key].firstIndex(where: { $0.id == item.id }) {
            self[keyPath: key][i] = item
        } else {
            self[keyPath: key].append(item)
        }
    }
}
