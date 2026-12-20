import Foundation
import Observation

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
    enum Destination: Hashable { case garden, journey, tools, plan }
    var destination = Destination.garden
    var selected: UUID?
    private(set) var preview = false
    var active: RecoveryGoal? {
        data.goals.first { $0.id == selected } ?? data.goals.first
    }
    init(vault: Vault = .local) {
        #if targetEnvironment(simulator)
        // Use a per-test file with production disk writes, including optimized builds.
        // The same test can relaunch the app without ever opening a user's journal.
        if let raw = ProcessInfo.processInfo.environment["GARDEN_TEST_ID"],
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
        #if DEBUG || targetEnvironment(simulator)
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
            #if targetEnvironment(simulator)
            let isNew = seedSampleIfNew && !FileManager.default.fileExists(atPath: target.file.path)
            #endif
            snapshot = try target.open()
            #if targetEnvironment(simulator)
            if isNew, let days = Self.sampleDays, days >= 0 {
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
    #if DEBUG || targetEnvironment(simulator)
    private static var sampleDays: Int? {
        ProcessInfo.processInfo.environment["GARDEN_TEST_DAYS"].flatMap(Int.init)
    }
    private static func sample(days: Int) -> Archive {
        let date = Calendar.current.date(byAdding: .day, value: -min(days, 36500), to: Date()) ?? Date()
        let goal = RecoveryGoal(title: L("Finding my way"), category: .custom, startDate: date)
        return Archive(goals: [goal], welcomed: true, celebrated: [goal.id])
    }
    #endif
    func adopt(_ value: Archive, preserveSelection: Bool = false) throws {
        guard readable && !preview else { throw CocoaError(.fileWriteNoPermission) }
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
