import Foundation

/// Where the library keeps the records of one kind, whatever their type, and how two versions of one merge.
protocol CampaignRecordShelf {
    func records(in library: Library) -> [any LibraryRecord]
    func record(_ id: UUID, in library: Library) -> (any LibraryRecord)?
    /// Merges a record that arrived as JSON, and returns the digest of the received version, which is the new base.
    func merge(_ incoming: SyncedPayload, into library: inout Library, summary: inout MergeSummary) throws -> String
}

private struct Shelf<Record: LibraryRecord>: CampaignRecordShelf {
    let path: WritableKeyPath<Library, [Record]>
    let rules: MergeRules<Record>

    init(_ path: WritableKeyPath<Library, [Record]>, _ rules: MergeRules<Record> = MergeRules()) {
        self.path = path
        self.rules = rules
    }

    func records(in library: Library) -> [any LibraryRecord] { library[keyPath: path] }

    func record(_ id: UUID, in library: Library) -> (any LibraryRecord)? {
        library[keyPath: path].first { $0.id == id }
    }

    func merge(_ incoming: SyncedPayload, into library: inout Library, summary: inout MergeSummary) throws -> String {
        let theirs = try JSONDecoder().decode(Record.self, from: incoming.payload)
        return try LibraryMerger.mergeSynced(theirs, into: &library[keyPath: path], baseDigest: incoming.baseDigest,
                                             summary: &summary, rules: rules)
    }
}

extension CampaignRecordKind {
    /// The one place that pairs a kind with its records. A wrong pair compiles; `EveryKindSyncTests` finds it.
    var shelf: any CampaignRecordShelf {
        switch self {
        case .campaign: Shelf(\.campaigns)
        case .party: Shelf(\.parties, MergeRules(combine: Party.merging(newer:older:)))
        case .scenario: Shelf(\.scenarios, MergeRules(copy: LibraryMerger.conflictCopy))
        case .encounter: Shelf(\.encounters, MergeRules(copy: LibraryMerger.conflictCopy))
        case .session: Shelf(\.sessions)
        case .handout: Shelf(\.handouts)
        case .creatureNote: Shelf(\.creatureNotes)
        case .sessionReport: Shelf(\.reports)
        case .orgPlaySession: Shelf(\.orgPlaySessions)
        case .orgPlayPlayer: Shelf(\.orgPlayPlayers, MergeRules(combine: OrgPlayPlayer.merging(newer:older:)))
        case .orgPlayForm: Shelf(\.orgPlayForms)
        case .campaignOrder: Shelf(\.campaignOrders)
        }
    }
}
