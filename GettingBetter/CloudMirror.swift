#if !LOCAL_ONLY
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
    private(set) var needsRelink = false
    private var localConflict: UUID?
    enum Choice { case local, remote }

    func sync(_ journal: Journal, prefer: Choice? = nil) async {
        guard enabled, !busy, !journal.preview, journal.readable else { return }
        journal.flush()
        guard !journal.failure else { return }
        busy = true
        defer { busy = false }
        var choice = prefer
        var attempts = 0
        do {
            while attempts < 3 {
                attempts += 1
                let cloud = CKContainer(identifier: "iCloud.com.cmgarcia.gettingbetter")
                guard try await cloud.accountStatus() == .available else { throw CKError(.notAuthenticated) }
                let owner = try await cloud.userRecordID().recordName
                if let known = defaults.string(forKey: "cloudOwner"), owner != known {
                    enabled = false
                    needsRelink = true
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
                    remote = try await Task.detached(priority: .userInitiated) {
                        try Vault.decode(Data(contentsOf: url))
                    }.value
                } catch let error as CKError where error.code == .unknownItem {
                    record = CKRecord(recordType: "GardenJournal", recordID: recordID)
                    remote = nil
                }
                guard enabled && !journal.failure else { return }
                let last = defaults.string(forKey: "cloudRevision").flatMap(UUID.init(uuidString:))
                let local = journal.data.revision
                var decision = SyncDecision.decide(local: local, remote: remote?.revision, previous: last)
                if decision == .conflict && conflict == remote?.revision && localConflict == local, let choice {
                    decision = choice == .local ? .upload : .download
                }
                switch decision {
                case .deleted:
                    enabled = false
                    needsRelink = true
                    message = "Cloud copy missing. Sync paused to avoid restoring deleted data."
                    return
                case .conflict:
                    conflict = remote?.revision
                    localConflict = local
                    needsRelink = false
                    message = "Both copies differ. Export first, then choose the copy to keep."
                    return
                case .download:
                    guard enabled && !journal.failure else { return }
                    if let remote { try journal.adopt(remote, preserveSelection: true) }
                case .unchanged, .upload: break
                }
                let value = journal.data
                if decision == .upload {
                    guard enabled && !journal.failure else { return }
                    let temporary = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                    defer { try? FileManager.default.removeItem(at: temporary) }
                    try await Task.detached(priority: .userInitiated) {
                        try Vault.encode(value).write(to: temporary, options: [.atomic, .completeFileProtection])
                    }.value
                    guard enabled && !journal.failure else { return }
                    record["archive"] = CKAsset(fileURL: temporary)
                    do {
                        let result = try await database.modifyRecords(
                            saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged)
                        guard let saved = result.saveResults[recordID] else { throw CKError(.internalError) }
                        _ = try saved.get()
                    } catch let error as CKError where error.code == .serverRecordChanged {
                        if choice == nil && attempts < 3 { continue }
                        message = "Cloud copy changed. Sync again to compare both copies."
                        return
                    }
                }
                conflict = nil
                localConflict = nil
                needsRelink = false
                defaults.set(value.revision.uuidString, forKey: "cloudRevision")
                if journal.data.revision != value.revision && enabled && !journal.failure {
                    choice = nil
                    continue
                }
                message = "Synced"
                return
            }
            message = ""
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
    func resetLink() {
        conflict = nil
        localConflict = nil
        needsRelink = false
        message = ""
        defaults.removeObject(forKey: "cloudRevision")
        defaults.removeObject(forKey: "cloudOwner")
    }
    func clear() {
        enabled = false
        resetLink()
    }
}
#endif
