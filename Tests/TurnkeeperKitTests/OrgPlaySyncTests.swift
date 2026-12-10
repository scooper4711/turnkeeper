import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("Org Play sessions: syncing")
struct OrgPlaySyncTests {
    @Test("A session and a person go up in format 6 as their own record types and reach the other device")
    func syncs() throws {
        let (mac, ipad) = SyncDevice.pair()
        let session = OrgPlayFixture.session()
        mac.host.library.save(session)
        mac.host.library.save(OrgPlayFixture.player())
        let records = mac.upload()
        let sent = try #require(records.first { $0.recordID.recordName == "orgPlaySession-\(session.id.uuidString)" })
        #expect(sent.recordType == "TurnkeeperOrgPlaySession")
        #expect(sent["format"] as? Int64 == 6)
        #expect(records.contains { $0.recordType == "TurnkeeperOrgPlayPlayer" && $0["format"] as? Int64 == 6 })
        ipad.download(records)
        #expect(ipad.host.library.orgPlaySessions.map(\.seats) == [session.seats])
        #expect(ipad.host.library.orgPlayPlayers.map(\.name) == ["Anna"])
        #expect(ipad.pendingCount == 0)
    }

    @Test("A record of a kind this build doesn't know is skipped, and nothing is deleted")
    func unknownKindSkipped() {
        let (mac, ipad) = SyncDevice.pair()
        mac.host.library.save(Campaign(name: "PFS", game: .pathfinder))
        ipad.download(mac.upload())
        let before = ipad.host.library
        let zone = CampaignRecordCoder.zone
        let future = CKRecord(recordType: "TurnkeeperFutureThing",
                              recordID: CKRecord.ID(recordName: "futureThing-\(UUID().uuidString)", zoneID: zone))
        future["format"] = Int64(7)
        future["payload"] = Data("{}".utf8)
        #expect(CampaignRecordReference(recordName: future.recordID.recordName) == nil)
        ipad.download([future])
        #expect(ipad.host.library == before)
    }

    @Test("A person edited on two devices keeps the characters added on each, less one removed")
    func playerCombines() throws {
        let (mac, ipad) = SyncDevice.pair()
        var player = OrgPlayFixture.player()
        player.characters.append(OrgPlayCharacter(name: "Lem", level: 3))
        mac.host.library.save(player)
        ipad.download(mac.upload())
        var onMac = mac.host.library.orgPlayPlayers[0]
        onMac.characters.append(OrgPlayCharacter(name: "Valeros", level: 5))
        onMac.characters.removeAll { $0.name == "Lem" }
        mac.host.library.save(onMac)
        var onPad = ipad.host.library.orgPlayPlayers[0]
        onPad.characters.append(OrgPlayCharacter(name: "Merisiel", level: 7))
        onPad.notes = "Discord: anna"
        ipad.host.library.save(onPad)
        let fromMac = mac.upload()
        ipad.download(fromMac)
        mac.download(ipad.upload())
        for library in [mac.host.library, ipad.host.library] {
            #expect(Set(library.orgPlayPlayers[0].characters.map(\.name)) == ["Kyra", "Valeros", "Merisiel"])
        }
    }

    @Test("An Org Play ID typed on one device survives a seating on the other before they sync")
    func idSurvivesSeating() throws {
        let (mac, ipad) = SyncDevice.pair()
        var anna = OrgPlayFixture.player()
        anna.societyID = ""
        mac.host.library.save(anna)
        ipad.download(mac.upload())
        var typed = mac.host.library.orgPlayPlayers[0]
        typed.societyID = "123456"
        typed.notes = "Discord: anna"
        mac.host.library.save(typed)
        var session = OrgPlayFixture.session()
        let onPad = ipad.host.library.orgPlayPlayers[0]
        ipad.host.library.seat(Seating(player: onPad, character: onPad.characters[0], level: 11), in: &session)
        ipad.download(mac.upload())
        mac.download(ipad.upload())
        for library in [mac.host.library, ipad.host.library] {
            let person = try #require(library.orgPlayPlayers.first)
            #expect(person.societyID == "123456" && person.notes == "Discord: anna")
            #expect(person.characters[0].level == 11)
        }
    }

    @Test("Merging keeps each character's newer edit, the events of both and the latest seating")
    func mergingDetails() {
        var older = OrgPlayFixture.player()
        older.campaignIDs = [UUID()]
        older.lastSeatedAt = Date(timeIntervalSinceReferenceDate: 20)
        older.characters[0].level = 11
        older.characters[0].modifiedAt = Date(timeIntervalSinceReferenceDate: 30)
        var newer = older
        newer.campaignIDs = [UUID()]
        newer.lastSeatedAt = Date(timeIntervalSinceReferenceDate: 10)
        newer.characters[0].level = 10
        newer.characters[0].modifiedAt = Date(timeIntervalSinceReferenceDate: 5)
        let merged = OrgPlayPlayer.merging(newer: newer, older: older)
        #expect(merged.characters[0].level == 11)
        #expect(Set(merged.campaignIDs) == Set(newer.campaignIDs + older.campaignIDs))
        #expect(merged.lastSeatedAt == Date(timeIntervalSinceReferenceDate: 20))
    }

    @Test("Saving stamps only the characters that changed and records the removed ones")
    func stamps() {
        var library = Library()
        var player = OrgPlayFixture.player()
        player.characters.append(OrgPlayCharacter(name: "Lem", level: 3))
        library.save(player)
        let before = library.orgPlayPlayers[0].characters
        var edited = library.orgPlayPlayers[0]
        edited.characters[0].faction = "Envoy's Alliance"
        edited.characters.remove(at: 1)
        library.save(edited)
        let after = library.orgPlayPlayers[0]
        #expect(after.characters[0].modifiedAt > before[0].modifiedAt)
        #expect(after.removedCharacters.map(\.id) == [before[1].id])
    }
}
