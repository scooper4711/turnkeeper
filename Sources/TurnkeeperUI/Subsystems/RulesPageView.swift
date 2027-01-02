import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A rulebook's section, with its headings, tables and sidebars, and where it is from.
struct RulesPageView: View {
    let page: RulesPage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RulesBlocks(blocks: page.blocks)
            Text(page.source).font(.footnote).quiet().padding(.top, 8)
        }
    }
}

private struct RulesBlocks: View {
    let blocks: [RulesPage.Block]

    var body: some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
            switch block {
            case let .heading(level, text):
                Text(text).font(Self.font(forHeading: level)).padding(.top, 6).accessibilityAddTraits(.isHeader)
            case let .paragraph(text):
                Text(LocalizedStringKey(text))
            case let .table(table):
                RulesTable(table: table)
            case let .sidebar(blocks):
                RulesSidebar(blocks: blocks)
            }
        }
    }

    private static func font(forHeading level: Int) -> Font {
        switch level {
        case 1: .title.bold()
        case 2: .title2.bold()
        case 3: .title3.bold()
        default: .headline
        }
    }
}

private struct RulesTable: View {
    let table: RulesPage.Table

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            row(table.header).bold()
            Divider()
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in row(cells) }
        }
    }

    private func row(_ cells: [String]) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in Text(cell) }
        }
    }
}

private struct RulesSidebar: View {
    let blocks: [RulesPage.Block]

    var body: some View {
        // Type-erased: a sidebar holds blocks, so the two views contain each other.
        AnyView(VStack(alignment: .leading, spacing: 8) { RulesBlocks(blocks: blocks) })
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}
