import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// Opens the rules of a subsystem: how to run it, what Turnkeeper decides, and GM Core's own text. It only reads, so
/// a run is as it was when they close.
struct SubsystemRulesButton: View {
    let kind: SubsystemKind
    @State private var isShowingRules = false

    var body: some View {
        Button("Rules", systemImage: "book") { isShowingRules = true }
            .help("How to run \(kind.title), and GM Core's rules")
            .skinButton(.plain) { $0 }
            .sheet(isPresented: $isShowingRules) { SubsystemRulesSheet(kind: kind) }
    }
}

/// A subsystem's rules for the campaign's game, scrolling. Painted, the page lies on a section's face in the
/// campaign's skin (R11.7).
struct SubsystemRulesSheet: View {
    let kind: SubsystemKind
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    RulesList(title: "How to run it", items: kind.help.steps) { "\($0)." }
                    RulesList(title: "What Turnkeeper decides", items: kind.help.decisions) { _ in "•" }
                    if let page = RulesLibrary.bundled.page(for: kind, in: model.game) {
                        Divider()
                        RulesPageView(page: page)
                    }
                }
                .textSelection(.enabled)
                .padding(24)
                .frame(maxWidth: 720, alignment: .leading)
                .paintedPanel()
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(kind.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                PaintedBarItem(.confirmationAction) { LastingDoneButton { dismiss() }.paintedButton(.primary) }
            }
            // After the toolbar, so that Done is on the skin's plate.
            .paintedSheet()
        }
        // The board's icon-only buttons would otherwise carry into the sheet.
        .labelStyle(.automatic)
        .sheetFrame(minWidth: 520, minHeight: 600)
    }
}

private struct RulesList: View {
    let title: String
    let items: [String]
    let marker: (Int) -> String

    var body: some View {
        Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(marker(index + 1)).quiet().frame(minWidth: 20, alignment: .trailing)
                Text(item)
            }
        }
    }
}

extension RulesLibrary {
    /// The text in the app, or, run from the package during development, the repository's own.
    static let bundled = RulesLibrary(directory: locate())

    private static func locate(sourceFile: String = #filePath) -> URL {
        if let inApp = Bundle.main.resourceURL?.appending(path: "Rules"),
           FileManager.default.fileExists(atPath: inApp.path) {
            return inApp
        }
        return URL(filePath: sourceFile).deletingLastPathComponent()
            .appending(path: "../Resources/Rules").standardizedFileURL
    }
}
