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
    var selected: UUID?
    private var writing = false
    var active: RecoveryGoal? {
        data.goals.first { $0.id == selected } ?? data.goals.first
    }
    init(vault: Vault = .local) {
        self.vault = vault
        data = Archive()
        do {
            data = try vault.open()
            readable = true
        } catch { failure = true }
    }
    func save() {
        guard !writing else { return }
        writing = true
        defer { writing = false }
        guard readable else { return }
        do {
            data.revision = UUID()
            try vault.write(data)
            failure = false
        } catch { failure = true }
    }
    func put<T: Identifiable>(_ item: T, in key: WritableKeyPath<Archive,[T]>) {
        if let i = data[keyPath: key].firstIndex(where: { $0.id == item.id }) {
            data[keyPath: key][i] = item
        } else {
            data[keyPath: key].append(item)
        }
    }
}
