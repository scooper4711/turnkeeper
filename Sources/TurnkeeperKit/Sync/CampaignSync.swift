import CloudKit
import Foundation
import TablesideSync

/// What syncing needs from the app.
@MainActor
public protocol CampaignSyncHost: AnyObject {
    var library: Library { get set }
    /// The fight on screen, which a change from another device must not replace mid-turn.
    var activeSessionID: UUID? { get }
    /// Where handout images are kept.
    var handoutImages: ArtStore? { get }
    /// Where the PDFs of sessions' kept forms are, a folder of their own: a build from before kept forms sweeps
    /// the handouts' folder of every file it doesn't know.
    var formFiles: ArtStore? { get }
    /// Whether the user deleted the app's iCloud data; the shared library keeps this for all zones.
    var isCloudSyncPaused: Bool { get }
    func pauseCloudSync()
    /// Syncing is done for now: on the iPad in the background, the shared library must be closed again.
    func finishCloudSyncWork()
    /// Writes the library to disk now: a suspended app wouldn't reach a save scheduled for later.
    func saveNow()
    /// Whether iCloud has changes from a newer version of the app, which wait here until this one is updated.
    var needsUpdateToSync: Bool { get set }
}

/// Syncs campaigns, parties, scenarios, encounters, fights, handouts, creature notes, reports, and Society sessions,
/// people and kept forms through the zone `Turnkeeper`
/// of the suite's private CloudKit database: one of the owners of zones on the toolkit's engine, beside the shared
/// library's own, which syncs custom creatures and art.
@MainActor
public final class CampaignSync: SyncZoneHandler {
    weak var host: (any CampaignSyncHost)?
    private let coder: CampaignRecordCoder
    private let stateFile: URL
    var state: CampaignSyncState
    /// The digests of records handed to the engine, until the server takes them.
    private var outgoing: [String: String] = [:]
    /// Digests by record name and stamp, so a change doesn't re-encode the whole library.
    private var digests: [String: (modifiedAt: Date, digest: String)] = [:]
    private var isStorageFull = false
    /// Whether records were merged since the last move-in, which waits for the fetch to finish (#298).
    var isMoveInDue = false
    /// Where the engine's fetch stands; only a finished one leaves the library whole enough to move in.
    var fetch = FetchProgress.finished
    /// Why the last save of the sync state or merge failed; nil when all is well.
    public internal(set) var problem: String?

    /// - Parameter folder: Where the sync state and uploads in progress are kept, beside `library.json`.
    public init(host: any CampaignSyncHost, folder: URL) {
        self.host = host
        coder = CampaignRecordCoder(outgoingFolder: folder.appendingPathComponent("Sync/Outgoing", isDirectory: true))
        stateFile = folder.appendingPathComponent("campaign-sync-state.json")
        state = CampaignSyncState.load(from: stateFile)
        coder.removeOutgoingFiles()
        releaseHeldRecords()
        reportLaterFormat()
    }

    /// Tells syncing the user changed something: a full iCloud is tried again.
    public func libraryChanged() {
        isStorageFull = false
    }

    /// Tells syncing a file import merged into the library: a merged party keeps its stamp with new content, so
    /// the digests known by stamp can't be trusted.
    public func libraryMerged() {
        digests = [:]
        isStorageFull = false
    }

    /// Deletes what an earlier sync left alive inside a deleted campaign or scenario. A retired record can keep its
    /// stamp, so the digests known by stamp are dropped.
    public func retireOrphans() {
        guard let host else { return }
        var library = host.library
        guard library.retireOrphans(keepingSession: host.activeSessionID) else { return }
        digests = [:]
        host.library = library
    }

    /// Applies what was held back and can be applied now, such as changes to a fight the GM has left, and moves
    /// it in unless a fetch is under way.
    public func releaseHeldRecords() {
        let activeSession = host?.activeSessionID
        let ready = state.held.compactMap { name, held -> RemoteCampaignRecord? in
            guard let reference = CampaignRecordReference(recordName: name), held.format <= StoredFormat.current,
                  !(reference.kind == .session && reference.id == activeSession) else { return nil }
            return RemoteCampaignRecord(reference: reference, format: held.format, payload: held.payload,
                                        systemFields: held.systemFields)
        }
        guard !ready.isEmpty else { return }
        for record in ready { state.held[record.reference.recordName] = nil }
        apply(ready)
        moveInFetchedRecords()
    }

    // MARK: SyncZoneHandler

    public func zones() -> [CKRecordZone.ID] { [CampaignRecordCoder.zone] }

    /// The records whose content differs from what the server holds; none while paused or iCloud is full.
    public func pendingChanges() -> [SyncChange] {
        defer { finish() }
        guard let host, !isStorageFull, !host.isCloudSyncPaused else { return [] }
        return host.library.campaignSyncRecords.compactMap { reference, record in
            let name = reference.recordName
            guard state.held[name] == nil, let digest = digest(of: record, named: name),
                  digest != state.entries[name]?.digest else { return nil }
            return .save(CampaignRecordCoder.recordID(of: reference))
        }
    }

    /// The record to save; nil when it is gone, already on the server, held, or syncing is paused.
    public func record(for recordID: CKRecord.ID) -> CKRecord? {
        defer { finish() }
        guard let host, !host.isCloudSyncPaused, let reference = CampaignRecordCoder.reference(of: recordID),
              state.held[reference.recordName] == nil,
              let record = host.library.campaignSyncRecord(reference),
              let digest = digest(of: record, named: reference.recordName),
              digest != state.entries[reference.recordName]?.digest,
              let cloudRecord = cloudRecord(for: record, reference: reference) else { return nil }
        outgoing[reference.recordName] = digest
        return cloudRecord
    }

    public func received(_ changes: FetchedChanges) {
        defer { finish() }
        isStorageFull = false
        for deletion in changes.deletions {
            guard let reference = CampaignRecordCoder.reference(of: deletion.recordID) else { continue }
            // Deletions travel as tombstones, so a record gone from the server was removed by hand: send it again.
            state.entries[reference.recordName] = nil
        }
        apply(changes.modifications.compactMap(CampaignRecordCoder.remote(from:)))
    }

    public func sent(saved: [CKRecord], deleted: [CKRecord.ID]) {
        for record in saved {
            guard let reference = CampaignRecordCoder.reference(of: record.recordID),
                  let digest = outgoing.removeValue(forKey: reference.recordName) else { continue }
            coder.removeOutgoingFile(of: reference)
            state.entries[reference.recordName] = CampaignSyncEntry(
                systemFields: CampaignRecordCoder.systemFields(of: record), digest: digest)
        }
        saveState()
    }

    /// Settles refused saves. A record the server holds in another version is merged in as a fetched one is. A
    /// zone the server lacks holds none of the records, so everything goes up with the zone. Anything not named
    /// here the engine retries.
    public func settle(_ failures: [FailedSave]) -> Bool {
        defer { finish() }
        var savesZone = false
        var conflicts: [RemoteCampaignRecord] = []
        for failure in failures {
            switch failure.error.code {
            case .serverRecordChanged:
                if let server = failure.error.serverRecord.flatMap(CampaignRecordCoder.remote(from:)) {
                    conflicts.append(server)
                }
            case .unknownItem:
                CampaignRecordCoder.reference(of: failure.record.recordID).map {
                    state.entries[$0.recordName] = nil
                }
            case .zoneNotFound: savesZone = true
            case .userDeletedZone: pause()
            case .quotaExceeded: isStorageFull = true
            default: break
            }
        }
        if savesZone { forgetServer() }
        if conflicts.isEmpty { saveState() } else { apply(conflicts) }
        return savesZone
    }

    /// Forgets the server when the account isn't the one the state describes. The library stays, and goes up to
    /// the new account, merged with what is there.
    public func accountChanged(to user: String?) {
        guard let user, state.account != user else { return }
        forgetServer()
        state.account = user
        saveState()
    }

    /// iCloud data the user deleted pauses syncing; a zone deleted any other way is uploaded again.
    public func zoneDeleted(_ zoneID: CKRecordZone.ID, reason: CKDatabase.DatabaseChange.Deletion.Reason) -> Bool {
        defer { finish() }
        guard zoneID == CampaignRecordCoder.zone else { return false }
        if reason == .purged {
            pause()
            return false
        }
        forgetServer()
        return true
    }

    // MARK: Helpers

    func apply(_ records: [RemoteCampaignRecord]) {
        guard let host else { return }
        var library = host.library
        var summary = MergeSummary()
        for record in records {
            storeImage(of: record)
            let name = record.reference.recordName
            guard canApply(record) else {
                state.held[name] = held(record)
                continue
            }
            do {
                let incoming = SyncedPayload(payload: record.payload, kind: record.reference.kind,
                                             baseDigest: state.entries[name]?.digest)
                let digest = try LibraryMerger.mergeSynced(incoming, into: &library, summary: &summary)
                state.entries[name] = CampaignSyncEntry(systemFields: record.systemFields, digest: digest)
                state.held[name] = nil
                digests[name] = nil
            } catch {
                state.held[name] = held(record)
                problem = "Merging \(name) from iCloud failed: \(error.localizedDescription)"
            }
        }
        if library.retireOrphans(keepingSession: host.activeSessionID) { digests = [:] }
        // Not moved in here: these records can be half of a change, with the rest in the fetch's next page.
        isMoveInDue = true
        if library != host.library {
            host.library = library
            // Before the state: a library older than its state would look like an edit, and overwrite the change.
            host.saveNow()
        }
        saveState()
        reportLaterFormat()
    }

    private func reportLaterFormat() {
        guard let host, host.needsUpdateToSync != state.holdsLaterFormat else { return }
        host.needsUpdateToSync = state.holdsLaterFormat
    }

    private func canApply(_ record: RemoteCampaignRecord) -> Bool {
        guard record.format <= StoredFormat.current else { return false }
        return !(record.reference.kind == .session && record.reference.id == host?.activeSessionID)
    }

    private func held(_ record: RemoteCampaignRecord) -> HeldCampaignRecord {
        HeldCampaignRecord(format: record.format, payload: record.payload, systemFields: record.systemFields)
    }

    private func cloudRecord(for record: any LibraryRecord, reference: CampaignRecordReference) -> CKRecord? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let payload = try? encoder.encode(record) else { return nil }
        let imageName = Self.fileName(of: record)
        let imageFile = imageName.flatMap { name in
            fileStore(for: reference.kind).flatMap { $0.contains(name) ? $0.url(for: name) : nil }
        }
        // A live form whose PDF isn't on this device stays as the server has it: sent without its file, the
        // record would take the PDF off the server for every device.
        if let form = record as? OrgPlayForm, !form.isDeleted, imageFile == nil { return nil }
        let outgoing = OutgoingCampaignRecord(
            reference: reference, format: StoredFormat.required(for: record), payload: payload,
            systemFields: state.entries[reference.recordName]?.systemFields, imageName: imageName, imageFile: imageFile)
        return try? coder.record(for: outgoing)
    }

    private func digest(of record: any LibraryRecord, named name: String) -> String? {
        if let known = digests[name], known.modifiedAt == record.modifiedAt { return known.digest }
        guard let digest = try? record.contentDigest() else { return nil }
        digests[name] = (record.modifiedAt, digest)
        return digest
    }

    private func pause() {
        host?.pauseCloudSync()
        forgetServer()
    }

    private func forgetServer() {
        state.entries = [:]
        state.held = state.held.filter { $0.value.format > StoredFormat.current }
        outgoing = [:]
        isStorageFull = false
        saveState()
    }

    func saveState() {
        do {
            try state.save(to: stateFile)
        } catch {
            problem = "Saving the iCloud sync state failed: \(error.localizedDescription)"
        }
    }

    func finish() {
        host?.finishCloudSyncWork()
    }
}
