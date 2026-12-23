import CloudKit
import Foundation
import TablesideSync

/// Fetching the zone from the start once a build knows kinds of record its state wasn't built with (#248): an
/// older build dropped records of a kind it didn't know, and the engine's change token moved past them. A file whose
/// download failed is fetched again the same way (#275): its record comes only once by the engine's fetches.
extension CampaignSync {
    /// The zone, while the state lacks a kind this build knows or this device a file the server may have; nothing once
    /// a refetch brought everything, and nothing while syncing is paused (after the iCloud data was deleted, say). A
    /// state file that is missing altogether asks too: the engine's state lives with the shared library and can be
    /// older than this file, so a fresh install pays one extra fetch of the zone rather than guess.
    public func zonesToRefetch() -> [CKRecordZone.ID] {
        filesNotFound = Set(missingFiles.values)
        guard let host, !host.isCloudSyncPaused, !state.knowsEveryKind || lacksFile else { return [] }
        return [CampaignRecordCoder.zone]
    }

    /// Applies only records the state has no entry for, those an older build skipped. Every other record comes
    /// through the engine's own fetches, and a page fetched before a newer change must not undo it: of those, only
    /// a file this device lacks is taken.
    public func refetched(_ changes: FetchedChanges) {
        defer { finish() }
        noteFilesOnServer(changes.modifications)
        let records = changes.modifications.compactMap(CampaignRecordCoder.remote(from:))
        takeMissingFiles(of: records)
        let missing = records.filter { state.entries[$0.reference.recordName] == nil }
        guard !missing.isEmpty else { return }
        apply(missing)
    }

    /// The state now holds every kind this build knows, and what the refetch brought moves in.
    public func refetchFinished(_ zoneID: CKRecordZone.ID) {
        guard zoneID == CampaignRecordCoder.zone else { return }
        state.kinds = CampaignSyncState.currentKinds
        state.filesServerLacks = filesNotFound
        filesNotFound = []
        saveState()
        moveInFetchedRecords()
    }

    /// Keeps on the list only files that are still missing: one that arrived, or that no live record names anymore,
    /// is asked for again should it go missing later.
    func forgetSettledFiles() {
        guard let known = state.filesServerLacks else { return }
        let left = known.intersection(missingFiles.values)
        state.filesServerLacks = left.isEmpty ? nil : left
    }

    private var lacksFile: Bool { !Set(missingFiles.values).isSubset(of: state.filesServerLacks ?? []) }

    /// Takes the missing files whose records have a file on the server off `filesNotFound`: what is left at the end
    /// isn't there. A file counts whether or not it downloaded, or the rest of its record can be read.
    private func noteFilesOnServer(_ records: [CKRecord]) {
        let missing = missingFiles
        let found = records.filter { $0["image"] != nil }.compactMap { CampaignRecordCoder.reference(of: $0.recordID) }
        filesNotFound.subtract(found.compactMap { missing[$0] })
    }

    /// Stores the files this device lacks that came with records naming exactly those files.
    private func takeMissingFiles(of records: [RemoteCampaignRecord]) {
        let missing = missingFiles
        guard !missing.isEmpty else { return }
        for record in records where record.imageName != nil && record.imageName == missing[record.reference] {
            storeImage(of: record)
        }
        if missingFiles.count < missing.count { host?.filesArrived() }
    }
}
