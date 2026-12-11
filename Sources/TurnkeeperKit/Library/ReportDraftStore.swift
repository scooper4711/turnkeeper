import Foundation

/// What GMs entered in report sheets that closed without a report, by scenario and table (R13.14). It stays on the
/// device: a file of its own beside the library's, which nothing syncs or exports. Without a file it keeps them in
/// memory, as the demo and tests do.
public struct ReportDraftStore: Sendable {
    /// An entry and when it was last changed.
    public struct Kept: Codable, Sendable, Hashable {
        public var entry: ReportEntry
        public var savedAt: Date
    }

    private let url: URL?
    private var drafts: [Kept]

    /// Reads what the file holds. A file that is missing or can't be read counts as empty: what it held is a
    /// convenience, and the next entry writes it anew.
    public init(url: URL? = nil) {
        self.url = url
        let data = url.flatMap { try? Data(contentsOf: $0) }
        drafts = data.flatMap { try? JSONDecoder().decode(StoredDrafts.self, from: $0) }?.drafts ?? []
    }

    /// `report-drafts.json` in the library's folder.
    public static func standard(beside library: LibraryFile) -> ReportDraftStore {
        ReportDraftStore(url: fileURL(beside: library))
    }

    private static func fileURL(beside library: LibraryFile) -> URL {
        library.url.deletingLastPathComponent().appendingPathComponent("report-drafts.json")
    }

    /// Deletes `report-drafts.json` beside the library, if it is there. Report sheets don't keep drafts on the
    /// device any more (a session keeps its own, R14.24), and the file an earlier build wrote can hold players'
    /// Org Play IDs. A file that can't be deleted is left; the next opening tries again.
    public static func deleteLeftover(beside library: LibraryFile) {
        let url = fileURL(beside: library)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// What is kept for a table's session of a scenario.
    public func kept(scenarioID: UUID, partyID: UUID) -> Kept? {
        drafts.first { $0.entry.scenarioID == scenarioID && $0.entry.partyID == partyID }
    }

    /// The draft a sheet shows for a table: the fresh one, with what is kept for that table put back. Each table
    /// has its own: nothing entered for one table reaches another, so looking at a second table and coming back
    /// can't put that table's GM or date on the first.
    public func opening(from fresh: ReportDraft) -> ReportDraft {
        guard let kept = kept(scenarioID: fresh.scenarioID, partyID: fresh.partyID) else { return fresh }
        var draft = fresh
        draft.restore(kept.entry)
        return draft
    }

    /// Keeps an entry in place of the table's last one. An entry equal to `fresh`, what a sheet opens with when
    /// nothing is kept, is forgotten instead: a sheet that was only looked at leaves nothing behind.
    public mutating func remember(_ entry: ReportEntry, unless fresh: ReportEntry, at time: Date = Date()) throws {
        guard entry != fresh else { return try forget(scenarioID: entry.scenarioID, partyID: entry.partyID) }
        guard kept(scenarioID: entry.scenarioID, partyID: entry.partyID)?.entry != entry else { return }
        drafts.removeAll { $0.entry.scenarioID == entry.scenarioID && $0.entry.partyID == entry.partyID }
        drafts.append(Kept(entry: entry, savedAt: time))
        try write()
    }

    /// Forgets what is kept for a table's session, as when its report went through.
    public mutating func forget(scenarioID: UUID, partyID: UUID) throws {
        try keep { $0.scenarioID != scenarioID || $0.partyID != partyID }
    }

    /// Drops the entries whose scenario or table the library no longer has.
    public mutating func prune(to library: Library) throws {
        let scenarios = Set(library.scenarios.filter { !$0.isDeleted }.map(\.id))
        let parties = Set(library.parties.filter { !$0.isDeleted }.map(\.id))
        try keep { scenarios.contains($0.scenarioID) && parties.contains($0.partyID) }
    }

    /// Keeps the entries that pass, and writes only when some didn't.
    private mutating func keep(where passes: (ReportEntry) -> Bool) throws {
        let count = drafts.count
        drafts.removeAll { !passes($0.entry) }
        if drafts.count != count { try write() }
    }

    /// Writes atomically, so a crash mid-save never leaves half a file.
    private func write() throws {
        guard let url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(StoredDrafts(drafts: drafts)).write(to: url, options: .atomic)
        } catch {
            throw ReportDraftStoreError.unwritable(url.lastPathComponent, underlying: error.localizedDescription)
        }
    }
}

/// The file's contents.
private struct StoredDrafts: Codable {
    var drafts: [ReportDraftStore.Kept]
}

public enum ReportDraftStoreError: Error, LocalizedError, Equatable {
    case unwritable(String, underlying: String)

    public var errorDescription: String? {
        switch self {
        case let .unwritable(name, underlying):
            return "Keeping what was entered in the report failed: \(name) can't be written (\(underlying))."
        }
    }
}
