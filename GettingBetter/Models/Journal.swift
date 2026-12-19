import Foundation
import Observation

func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

@MainActor @Observable final class Journal {
    var data: Archive { didSet { save() } }
    private(set) var failure = false
    private(set) var readable = false
    let vault: Vault
    enum Destination: Hashable { case garden, journey, tools, plan }
    var destination = Destination.garden
    var selected: UUID?
    private(set) var preview = false
    private var writing = false
    var active: RecoveryGoal? {
        data.goals.first { $0.id == selected } ?? data.goals.first
    }
    init(vault: Vault = .local) {
        self.vault = vault
        data = Archive()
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
            data = try vault.open()
            readable = true
        } catch { failure = true }
    }
    func adopt(_ value: Archive) throws {
        guard readable && !preview else { throw CocoaError(.fileWriteNoPermission) }
        try vault.write(value)
        writing = true
        data = value
        selected = nil
        writing = false
        failure = false
    }

    func save() {
        guard !writing else { return }
        writing = true
        defer { writing = false }
        guard readable && !preview else { return }
        do {
            data.revision = UUID()
            try vault.write(data)
            failure = false
        } catch { failure = true }
    }
    func put<T: Identifiable>(_ item: T, in key: WritableKeyPath<Archive, [T]>) {
        if let i = data[keyPath: key].firstIndex(where: { $0.id == item.id }) {
            data[keyPath: key][i] = item
        } else {
            data[keyPath: key].append(item)
        }
    }
}
