import CloudKit
import Foundation
import TablesideSync

/// Fetching the zone from the start once a build knows kinds of record its state wasn't built with (#248): an
/// older build dropped records of a kind it didn't know, and the engine's change token moved past them.
extension CampaignSync {
    /// The zone, while the state lacks a kind this build knows; nothing once a refetch brought everything.
    public func zonesToRefetch() -> [CKRecordZone.ID] {
        state.knowsEveryKind ? [] : [CampaignRecordCoder.zone]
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

    /// The state now holds every kind this build knows.
    public func refetchFinished(_ zoneID: CKRecordZone.ID) {
        guard zoneID == CampaignRecordCoder.zone else { return }
        state.kinds = CampaignSyncState.currentKinds
        saveState()
    }
}
