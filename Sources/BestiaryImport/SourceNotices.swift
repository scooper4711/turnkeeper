import CreatureImport
import Foundation
import SourceAttribution

/// The ORC and OGL notices for the books an import used, which the About screen shows from `Generated/Licenses`.
struct SourceNotices {
    private let tally: SourceTally
    private let catalog: SourceCatalog

    init(report: ImportReport, catalog: SourceCatalog) {
        var tally = SourceTally()
        for (title, count) in report.sourceCounts.sorted(by: { $0.key < $1.key }) {
            tally.add(title, count: count)
        }
        self.tally = tally
        self.catalog = catalog
    }

    /// Writes both notices, or throws with every book that can't be credited and leaves the earlier ones.
    func write(to generated: URL) throws {
        try NoticeWriter.write(for: tally, catalog: catalog, to: generated.appending(path: "Licenses"))
        let report = generated.appending(path: "import-report.md")
        let earlier = try String(contentsOf: report, encoding: .utf8)
        try (earlier + summary).write(to: report, atomically: true, encoding: .utf8)
    }

    /// How many books are credited, and how many credits nobody has checked against the book yet.
    private var summary: String {
        let unverified = tally.sources.filter { source in
            catalog.entries(for: source.title).contains { !$0.verified }
        }
        return """

        ## License notices

        \(tally.sources.count) books credited; \(unverified.count) of the credits aren't checked against the book yet.

        """
    }
}
