import CloudKit
import Foundation
import TablesideSync

/// Fetching the zone from the start once a build knows kinds of record its state wasn't built with (#248): an
/// older build dropped records of a kind it didn't know, and the engine's change token moved past them.
extension CampaignSync {
    /// The zone, while the state lacks a kind this build knows; nothing once a refetch brought everything, and nothing
    /// while syncing is paused (after the iCloud data was deleted, say). A state file that is missing altogether asks
    /// too: the engine's state lives with the shared library and can be older than this file, so a fresh install
    /// pays one extra fetch of the zone rather than guess.
    public func zonesToRefetch() -> [CKRecordZone.ID] {
        guard let host, !host.isCloudSyncPaused, !state.knowsEveryKind else { return [] }
        return [CampaignRecordCoder.zone]
    }

    /// Applies only records the state has no entry for, those an older build skipped. Every other record comes
    /// through the engine's own fetches, and a page fetched before a newer change must not undo it.
    public func refetched(_ changes: FetchedChanges) {
        defer { finish() }
        let missing = changes.modifications.compactMap(CampaignRecordCoder.remote(from:))
            .filter { state.entries[$0.reference.recordName] == nil }
        guard !missing.isEmpty else { return }
        apply(missing)
    }

    /// The state now holds every kind this build knows, and what the refetch brought moves in.
    public func refetchFinished(_ zoneID: CKRecordZone.ID) {
        guard zoneID == CampaignRecordCoder.zone else { return }
        state.kinds = CampaignSyncState.currentKinds
        saveState()
        moveInFetchedRecords()
    }
}
