import CloudKit
import Observation

@MainActor @Observable final class CloudMirror {
    private let recordID = CKRecord.ID(recordName: "JournalV1")
    private let defaults = UserDefaults.standard
    private var database: CKDatabase {
        CKContainer(identifier: "iCloud.com.cmgarcia.gettingbetter").privateCloudDatabase
    }
    var enabled = UserDefaults.standard.bool(forKey: "cloudEnabled") {
        didSet { defaults.set(enabled, forKey: "cloudEnabled") }
    }
    var message = ""
    private(set) var busy = false
    private(set) var conflict: UUID?
    private var localConflict: UUID?
    enum Choice { case local, remote }

    func sync(_ journal: Journal, prefer: Choice? = nil) async {
        guard enabled, !busy, !journal.preview, !journal.failure, journal.readable else { return }
        busy = true
        defer { busy = false }
        do {
            let cloud = CKContainer(identifier: "iCloud.com.cmgarcia.gettingbetter")
            guard try await cloud.accountStatus() == .available else { throw CKError(.notAuthenticated) }
            let owner = try await cloud.userRecordID().recordName
            if let known = defaults.string(forKey: "cloudOwner"), owner != known {
                enabled = false
                message = "Different iCloud account. Sync paused."
                return
            }
            defaults.set(owner, forKey: "cloudOwner")
            var record: CKRecord
            let remote: Archive?
            do {
                record = try await database.record(for: recordID)
                guard let url = (record["archive"] as? CKAsset)?.fileURL else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                remote = try Vault.decode(Data(contentsOf: url))
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: "GardenJournal", recordID: recordID)
                remote = nil
            }
            guard enabled && !journal.failure else { return }
            let last = defaults.string(forKey: "cloudRevision").flatMap(UUID.init(uuidString:))
            let local = journal.data.revision
            var decision = SyncDecision.decide(local: local, remote: remote?.revision, previous: last)
            if decision == .conflict && conflict == remote?.revision && localConflict == local, let prefer {
                decision = prefer == .local ? .upload : .download
            }
            switch decision {
            case .deleted:
                enabled = false
                message = "Cloud copy missing. Sync paused to avoid restoring deleted data."
                return
            case .conflict:
                conflict = remote?.revision
                localConflict = local
                message = "Both copies differ. Export first, then choose the copy to keep."
                return
            case .download:
                if let remote { try journal.adopt(remote) }
            case .unchanged, .upload: break
            }
            let value = journal.data
            if decision == .upload {
                let temporary = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                defer { try? FileManager.default.removeItem(at: temporary) }
                try JSONEncoder().encode(value).write(to: temporary, options: [.atomic, .completeFileProtection])
                record["archive"] = CKAsset(fileURL: temporary)
                let result = try await database.modifyRecords(
                    saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged)
                guard let saved = result.saveResults[recordID] else { throw CKError(.internalError) }
                _ = try saved.get()
            }
            conflict = nil
            defaults.set(value.revision.uuidString, forKey: "cloudRevision")
            if journal.data.revision != value.revision {
                Task { await self.sync(journal) }
            } else {
                message = "Synced"
            }
        } catch { message = "Sync unavailable. Your local journal is still here." }
    }

    func removeCloud() async throws {
        guard !busy else { throw CKError(.serviceUnavailable) }
        busy = true
        defer { busy = false }
        let owner = try await CKContainer(identifier: "iCloud.com.cmgarcia.gettingbetter").userRecordID().recordName
        if let known = defaults.string(forKey: "cloudOwner"), known != owner { throw CKError(.notAuthenticated) }
        do { _ = try await database.deleteRecord(withID: recordID) } catch let e as CKError
            where e.code == .unknownItem
        {}
        clear()
    }
    func clear() {
        enabled = false
        conflict = nil
        message = ""
        defaults.removeObject(forKey: "cloudRevision")
        defaults.removeObject(forKey: "cloudOwner")
    }
}
