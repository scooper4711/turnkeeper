import CryptoKit
import Foundation

/// The kinds of library record Turnkeeper syncs in its own CloudKit zone. Custom creatures and pasted art aren't
/// among them: they live in the shared library, which `LibrarySync` syncs. A build that doesn't know a kind skips its
/// records and never deletes them, so a new kind reaches no older build (R14.10).
public enum CampaignRecordKind: String, CaseIterable, Sendable {
    case campaign, party, scenario, encounter, session, handout, creatureNote, sessionReport
    /// A Society session and a person (R14); `session` is a fight.
    case orgPlaySession, orgPlayPlayer
    /// A session's kept reporting form (R14.28), whose PDF goes with the record as a handout's image does.
    case orgPlayForm
    /// The GM's order of one game's campaigns (R3.2c).
    case campaignOrder

    /// The CloudKit record type.
    var recordType: String {
        "Turnkeeper" + rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }
}

/// Names one synced record: its CloudKit record name is `<kind>-<UUID>`.
public struct CampaignRecordReference: Hashable, Sendable {
    public var kind: CampaignRecordKind
    public var id: UUID

    public init(kind: CampaignRecordKind, id: UUID) {
        self.kind = kind
        self.id = id
    }

    /// The reference a record name spells; nil for any other name.
    public init?(recordName: String) {
        guard let dash = recordName.firstIndex(of: "-"),
              let kind = CampaignRecordKind(rawValue: String(recordName[..<dash])),
              let id = UUID(uuidString: String(recordName[recordName.index(after: dash)...])) else { return nil }
        self.init(kind: kind, id: id)
    }

    public var recordName: String { "\(kind.rawValue)-\(id.uuidString)" }
}

/// A record with the name it syncs under.
typealias CampaignSyncRecord = (reference: CampaignRecordReference, record: any LibraryRecord)

extension LibraryRecord {
    /// A digest of what the record says, leaving out when it was stamped and which versions it has shared, so two
    /// devices that made the same edit get the same digest.
    func contentDigest() throws -> String {
        var content = self
        content.modifiedAt = Date(timeIntervalSinceReferenceDate: 0)
        content.sharedVersion = nil
        content.sharedVersions = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return SHA256.hash(data: try encoder.encode(content)).map { String(format: "%02x", $0) }.joined()
    }
}

extension Library {
    /// Every record Turnkeeper syncs in its own zone, deleted ones included.
    var campaignSyncRecords: [CampaignSyncRecord] { CampaignRecordKind.allCases.flatMap(campaignSyncRecords(of:)) }

    /// Every record of one kind, deleted ones included.
    func campaignSyncRecords(of kind: CampaignRecordKind) -> [CampaignSyncRecord] {
        kind.shelf.records(in: self).map { (CampaignRecordReference(kind: kind, id: $0.id), $0) }
    }

    /// The record a reference names.
    func campaignSyncRecord(_ reference: CampaignRecordReference) -> (any LibraryRecord)? {
        reference.kind.shelf.record(reference.id, in: self)
    }
}
