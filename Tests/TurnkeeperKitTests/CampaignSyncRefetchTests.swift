import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("Records an older build skipped are fetched again (#248)")
struct CampaignSyncRefetchTests {
    let zone = CampaignRecordCoder.zone

    /// The kinds an older build knew: those before Org Play sessions.
    static let olderKinds = ["campaign", "party", "scenario", "encounter", "session", "handout", "creatureNote",
                             "sessionReport"]

    @Test("A state from before the kinds were kept asks for the zone once, and not after a restart")
    func asksOnceForAnOlderState() throws {
        let device = SyncDevice()
        let stateFile = device.folder.appendingPathComponent("campaign-sync-state.json")
        try FileManager.default.createDirectory(at: device.folder, withIntermediateDirectories: true)
        try Data(#"{"account":"_user","entries":{},"held":{}}"#.utf8).write(to: stateFile)
        let sync = CampaignSync(host: device.host, folder: device.folder)
        #expect(sync.zonesToRefetch() == [zone])

        sync.refetchFinished(CKRecordZone.ID(zoneName: "Elsewhere"))
        #expect(sync.zonesToRefetch() == [zone])
        sync.refetchFinished(zone)
        #expect(sync.zonesToRefetch().isEmpty)
        #expect(CampaignSync(host: device.host, folder: device.folder).zonesToRefetch().isEmpty)
    }

    @Test("A state built without a kind this build knows asks for the zone")
    func asksForANewKind() {
        let device = SyncDevice()
        #expect(device.sync.zonesToRefetch() == [zone])
        device.sync.state.kinds = Self.olderKinds
        #expect(device.sync.zonesToRefetch() == [zone])
        device.sync.state.kinds = CampaignRecordKind.allCases.map(\.rawValue) + ["futureThing"]
        #expect(device.sync.zonesToRefetch().isEmpty)
    }

    @Test("Nothing is refetched while syncing is paused")
    func pausedAsksNothing() {
        let device = SyncDevice()
        device.host.isCloudSyncPaused = true
        #expect(device.sync.zonesToRefetch().isEmpty)
    }

    @Test("The refetch brings the skipped session and person, and an older copy of a known record changes nothing")
    func bringsSkippedRecords() throws {
        let mac = SyncDevice(), ipad = SyncDevice()
        mac.host.library.save(Encounter(scenarioID: UUID(), name: "A. Signal Jammer"))
        let staleEncounter = try #require(mac.upload().first)
        ipad.download([staleEncounter])
        ipad.sync.state.kinds = Self.olderKinds
        mac.editNotes("Newer notes")
        mac.host.library.save(OrgPlayFixture.session())
        mac.host.library.save(OrgPlayFixture.player())
        let records = mac.upload()
        // The older build fetched only the encounter: the Org Play records were dropped.
        ipad.download(records.filter { $0.recordType == "TurnkeeperEncounter" })
        #expect(ipad.host.library.orgPlaySessions.isEmpty)

        ipad.sync.refetched(FetchedChanges(modifications: [staleEncounter] + records))
        ipad.sync.refetchFinished(zone)

        #expect(ipad.host.library.orgPlaySessions.count == 1)
        #expect(ipad.host.library.orgPlayPlayers.map(\.name) == ["Anna"])
        #expect(ipad.host.library.encounters.map(\.notes) == ["Newer notes"])
        #expect(ipad.pendingCount == 0)
        #expect(ipad.sync.zonesToRefetch().isEmpty)
    }

    @Test("A page of records the state knows changes nothing")
    func knownPageChangesNothing() {
        let mac = SyncDevice(), ipad = SyncDevice()
        mac.host.library.save(Encounter(scenarioID: UUID(), name: "A. Signal Jammer"))
        let records = mac.upload()
        ipad.download(records)
        let before = ipad.host.library
        ipad.sync.refetched(FetchedChanges(modifications: records))
        #expect(ipad.host.library == before)
    }
}
