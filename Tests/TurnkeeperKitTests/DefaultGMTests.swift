import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Session reports: the event's default GM")
struct DefaultGMTests {
    /// A campaign as 2.4.0 stored it, with the synthesized encoding.
    private struct CampaignBeforeReporting: Codable {
        var id: UUID, name: String, game: Game, isSociety: Bool, eventID: String, modifiedAt: Date
        var deletedAt: Date?, sharedVersion: Date?, sharedVersions: [Date]?
    }

    @Test("An event without a default GM is written byte for byte as 2.4.0 wrote it")
    func plainEncodingUnchanged() throws {
        var plain = Campaign(name: "PFS Season 7", game: .pathfinder)
        plain.eventID = "7654321"
        plain.sharedVersions = [Date(timeIntervalSinceReferenceDate: 5)]
        let old = CampaignBeforeReporting(
            id: plain.id, name: plain.name, game: plain.game, isSociety: plain.isSociety, eventID: plain.eventID,
            modifiedAt: plain.modifiedAt, deletedAt: plain.deletedAt, sharedVersion: plain.sharedVersion,
            sharedVersions: plain.sharedVersions)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(plain) == encoder.encode(old))
    }

    @Test("The default GM reads back, and an event saved before it has none")
    func coding() throws {
        var campaign = Campaign(name: "PFS Season 7", game: .pathfinder)
        campaign.defaultGMID = "123456"
        let data = try JSONEncoder().encode(campaign)
        #expect(try JSONDecoder().decode(Campaign.self, from: data).defaultGMID == "123456")
        var saved = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        saved["defaultGMID"] = nil
        let old = try JSONDecoder().decode(Campaign.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(old.defaultGMID.isEmpty)
    }
}
