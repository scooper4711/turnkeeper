import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("Session reports: syncing")
struct SessionReportSyncTests {
    @Test("A report goes up in format 5 as its own record type and reaches the other device")
    func syncs() throws {
        let (mac, ipad) = SyncDevice.pair()
        let fixture = ReportFixture()
        let report = fixture.draft.report(at: ReportFixture.date, timeZone: ReportFixture.timeZone)
        mac.host.library.save(report)
        let records = mac.upload()
        let sent = try #require(records.first { $0.recordID.recordName == "sessionReport-\(report.id.uuidString)" })
        #expect(sent.recordType == "TurnkeeperSessionReport")
        #expect(sent["format"] as? Int64 == 5)
        ipad.download(records)
        #expect(ipad.host.library.reports.map(\.day) == ["2026-12-04"])
        #expect(ipad.pendingCount == 0)
    }

    @Test("An event with a default GM goes up in format 5; without one, in 2")
    func eventFormat() throws {
        let (mac, _) = SyncDevice.pair()
        var campaign = Campaign(name: "PFS", game: .pathfinder)
        mac.host.library.save(campaign)
        let plain = try #require(mac.upload().first { $0.recordID.recordName.contains(campaign.id.uuidString) })
        #expect(plain["format"] as? Int64 == 2)
        campaign.defaultGMID = "123456"
        mac.host.library.save(campaign)
        let named = try #require(mac.upload().first { $0.recordID.recordName.contains(campaign.id.uuidString) })
        #expect(named["format"] as? Int64 == 5)
    }
}
