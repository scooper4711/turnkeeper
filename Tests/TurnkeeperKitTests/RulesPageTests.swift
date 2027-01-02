import Bestiary
import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Rules help")
struct RulesPageTests {
    /// The files the app ships.
    private static let library = RulesLibrary(directory: URL(filePath: #filePath)
        .appending(path: "../../../Sources/TurnkeeperUI/Resources/Rules").standardizedFileURL)

    @Test("Every kind that can be run has its text, with its source, for both games",
          arguments: SubsystemKind.available, Game.allCases)
    func everyKindHasItsText(kind: SubsystemKind, game: Game) throws {
        let page = try #require(Self.library.page(for: kind, in: game))
        #expect(page.blocks.count > 5)
        let book = game == .pathfinder ? "Pathfinder GM Core pp. " : "Starfinder GM Core pp. "
        #expect(page.source.hasPrefix(book))
    }

    @Test("Every kind that can be run has steps and decisions", arguments: SubsystemKind.available)
    func everyKindHasHelp(kind: SubsystemKind) {
        #expect(!kind.help.steps.isEmpty)
        #expect(!kind.help.decisions.isEmpty)
    }

    @Test("A kind that can't be run yet has no help")
    func unavailableKindHasNoHelp() {
        for kind in SubsystemKind.allCases where !SubsystemKind.available.contains(kind) {
            #expect(kind.help == SubsystemHelp(steps: [], decisions: []))
        }
    }

    /// The Pathfinder PDF is stamped with its buyer on every page, and the repository is public.
    @Test("No buyer's watermark is in the text", arguments: SubsystemKind.available, Game.allCases)
    func noWatermark(kind: SubsystemKind, game: Game) throws {
        let text = String(describing: try #require(Self.library.page(for: kind, in: game)))
        #expect(!text.contains("paizo.com") && !text.contains("@"))
    }

    @Test("The Victory Point Scales table and the sidebar are read", arguments: Game.allCases)
    func victoryPointBlocks(game: Game) throws {
        let blocks = try #require(Self.library.page(for: .victoryPoints, in: game)).blocks
        let table = blocks.lazy.compactMap { block -> RulesPage.Table? in
            if case let .table(table) = block { table } else { nil }
        }.first
        #expect(table?.header == ["Duration of Challenge", "VP End Point", "VP Thresholds"])
        #expect(table?.rows.count == 5)
        #expect(blocks.contains { block in
            guard case let .sidebar(inner) = block else { return false }
            return inner.first == .heading(level: 3, text: "Enemy Victory Points") && inner.count == 3
        })
    }

    @Test("Headings, paragraphs, a table and a sidebar")
    func parsesBlocks() {
        let page = RulesPage(markdown: """
        # Title

        One line
        and another.

        | A | B |
        | --- | --- |
        | 1 | 2 |

        > ### Aside
        >
        > Inside.

        *Some Book p. 1*
        """)
        #expect(page.blocks == [
            .heading(level: 1, text: "Title"),
            .paragraph("One line and another."),
            .table(RulesPage.Table(header: ["A", "B"], rows: [["1", "2"]])),
            .sidebar([.heading(level: 3, text: "Aside"), .paragraph("Inside.")])
        ])
        #expect(page.source == "Some Book p. 1")
    }

    @Test("A last paragraph that isn't all italic is text, not a source", arguments: ["Plain.", "**Bold**", "*"])
    func noSource(last: String) {
        let page = RulesPage(markdown: last)
        #expect(page.blocks == [.paragraph(last)])
        #expect(page.source.isEmpty)
    }

    @Test("A text that isn't there gives no page")
    func missingText() {
        #expect(RulesLibrary(directory: URL(filePath: "/nowhere")).page(for: .chase, in: .pathfinder) == nil)
    }
}
