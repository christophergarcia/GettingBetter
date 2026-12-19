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
    private(set) var failure = false
    private(set) var readable = false
    let vault: Vault
    enum Destination: Hashable { case garden, journey, tools, plan }
    var destination = Destination.garden
    var selected: UUID?
    private(set) var preview = false
    var active: RecoveryGoal? {
        data.goals.first { $0.id == selected } ?? data.goals.first
    }
    init(vault: Vault = .local) {
        self.vault = vault
        snapshot = Archive()
        #if DEBUG
            if let sample = ProcessInfo.processInfo.environment["GARDEN_TEST_DAYS"], let days = Int(sample) {
                preview = true
                if days >= 0 {
                    data.goals = [
                        RecoveryGoal(
                            title: L("Finding my way"), category: .custom,
                            startDate: Calendar.current.date(byAdding: .day, value: -days, to: Date())!)
                    ]
                    data.welcomed = true
                }
                readable = true
                return
            }
        #endif
        do {
            snapshot = try vault.open()
            readable = true
        } catch { failure = true }
    }
    func adopt(_ value: Archive) throws {
        guard readable && !preview else { throw CocoaError(.fileWriteNoPermission) }
        try vault.write(value)
        snapshot = value
        selected = nil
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
