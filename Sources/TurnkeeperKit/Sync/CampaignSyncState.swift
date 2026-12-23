import Foundation

/// What this device knows the server holds for one record.
struct CampaignSyncEntry: Codable, Equatable {
    /// The record's archived system fields, so the next save is a change to it and not a conflict.
    var systemFields: Data
    /// The digest of the version both sides last agreed on: the base of the next merge.
    var digest: String
}

/// A version from the server that can't be applied yet: the fight on screen, or a format this version can't read.
struct HeldCampaignRecord: Codable, Equatable {
    var format: Int64
    var payload: Data
    var systemFields: Data

    /// The file the record names, read on its own: a payload in a later format may not decode as its record.
    var fileName: String? { (try? JSONDecoder().decode(NamedFile.self, from: payload))?.fileName }

    private struct NamedFile: Decodable {
        var fileName: String?
    }
}

/// Turnkeeper's side of syncing, kept beside `library.json`.
struct CampaignSyncState: Codable, Equatable {
    /// The iCloud user these entries describe.
    var account: String?
    var entries: [String: CampaignSyncEntry] = [:]
    var held: [String: HeldCampaignRecord] = [:]
    /// The kinds of record the state was built with; nil in a state from before they were kept. A build that
    /// didn't know a kind dropped its records while the engine's change token moved past them.
    var kinds: [String]?

    /// The files live records name that the server doesn't have either, as the last finished refetch found: asking
    /// for them again would fetch the whole zone at every start (#275). On this device only.
    var filesServerLacks: Set<String>?

    /// Every kind this build syncs.
    static var currentKinds: [String] { CampaignRecordKind.allCases.map(\.rawValue) }

    /// Whether the state was built with every kind this build knows; if not, the zone is fetched from the start.
    var knowsEveryKind: Bool { Set(kinds ?? []).isSuperset(of: Self.currentKinds) }

    /// Whether a newer version of the app wrote any of the held records, so only an update can apply them.
    var holdsLaterFormat: Bool { held.values.contains { $0.format > StoredFormat.current } }

    /// The files the held records name.
    var heldFileNames: Set<String> { Set(held.values.compactMap(\.fileName)) }

    /// The saved state, or an empty one, which sends everything and merges what the server holds.
    static func load(from url: URL) -> CampaignSyncState {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(CampaignSyncState.self, from: $0) }
            ?? CampaignSyncState()
    }

    func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
