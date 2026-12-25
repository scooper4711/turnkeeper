@testable import BestiaryImport
import CreatureImport
import Foundation
import SourceAttribution
import Testing

@Suite("The notices for the books an import used")
struct SourceNoticesTests {
    private func book(_ title: String, _ license: SourceLicense, verified: Bool = true) -> CatalogEntry {
        var entry = CatalogEntry(title: title)
        entry.license = license
        entry.notice = "\(title) © 2024, Paizo Inc.; Author: Someone."
        entry.verified = verified
        return entry
    }

    private func notices(for books: [String: Int]) throws -> SourceNotices {
        var report = ImportReport()
        report.sourceCounts = books
        let catalog = try SourceCatalog(entries: [book("Monster Core", .orc), book("Bestiary", .ogl, verified: false)])
        return SourceNotices(report: report, catalog: catalog)
    }

    /// A `Generated` folder with the report the import has just written.
    private func generatedFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SourceNoticesTests-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "# Bestiary import report\n".write(to: folder.appending(path: "import-report.md"),
                                               atomically: true, encoding: .utf8)
        return folder
    }

    private func text(_ name: String, in folder: URL) throws -> String {
        try String(contentsOf: folder.appending(path: name), encoding: .utf8)
    }

    @Test("Every book is named in its license's notice, and the report counts them")
    func namesEveryBook() throws {
        let folder = try generatedFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try notices(for: ["Monster Core": 3, "Bestiary": 2]).write(to: folder)
        #expect(try text("Licenses/ORC License.md", in: folder).contains("* Monster Core © 2024"))
        #expect(try text("Licenses/Open Game License.md", in: folder).contains("* Bestiary © 2024"))
        let report = try text("import-report.md", in: folder)
        #expect(report.hasPrefix("# Bestiary import report\n"))
        #expect(report.contains("2 books credited; 1 of the credits aren't checked"))
    }

    @Test("A book the catalog doesn't know fails the import and leaves the earlier notices")
    func unknownBook() throws {
        let folder = try generatedFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try notices(for: ["Monster Core": 3]).write(to: folder)
        let earlier = try text("Licenses/ORC License.md", in: folder)
        #expect(throws: AttributionError.self) {
            try notices(for: ["Monster Core": 3, "Unknown Book": 1]).write(to: folder)
        }
        #expect(try text("Licenses/ORC License.md", in: folder) == earlier)
    }
}
