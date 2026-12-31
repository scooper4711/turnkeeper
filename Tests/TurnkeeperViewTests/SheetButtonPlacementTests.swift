import AppKit
import SwiftUI
import Testing
@testable import TurnkeeperUI

/// A Mac sheet leaves out toolbar buttons that share its one place for the main button, without a word (#441). A
/// button left out never appears, so each of these says when it does.
@MainActor
@Suite struct SheetButtonPlacementTests {
    /// The report sheet's buttons, and those of Voice Initiative, whose sheet has no Cancel or Save.
    @Test(.enabled(if: CGSessionCopyCurrentDictionary() != nil, "A sheet only opens in a desktop session"),
          .timeLimit(.minutes(1)),
          arguments: SheetKind.allCases)
    func everyButtonShows(in kind: SheetKind) async throws {
        let shown = ShownButtons()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: WindowWithSheet(kind: kind, shown: shown))
        window.orderFront(nil)
        defer {
            window.sheets.forEach(window.endSheet)
            window.close()
        }
        // Up to five seconds, for a busy Mac.
        for _ in 0..<100 where shown.names.count < kind.buttons.count { try await Task.sleep(for: .milliseconds(50)) }
        #expect(shown.names == kind.buttons)
    }

    /// The same rule for CI, which has no desktop session: `.primaryAction` is asked for only where it was checked. It
    /// doesn't catch two confirmation buttons in one sheet, which lose one of them just the same.
    @Test func noOtherViewAsksForThePrimaryPlace() throws {
        // The place itself, and the kept form, whose Share is the only button there.
        let checked: Set = ["SheetButtonPlacement.swift", "KeptFormViewer.swift"]
        let sources = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../Sources/TurnkeeperUI").standardizedFileURL
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 100, "The sources weren't found")
        let asking = try files.filter { try String(contentsOf: $0, encoding: .utf8).contains(".primaryAction") }
        #expect(Set(asking.map(\.lastPathComponent)) == checked, """
            In a sheet, use .besideSheetButtons: a Mac sheet drops a second main button. In a window's toolbar, look \
            at the buttons on a Mac, then add the file here.
            """)
    }
}

@MainActor
private final class ShownButtons {
    var names: Set<String> = []
}

enum SheetKind: CaseIterable {
    case report, voiceInitiative

    var buttons: Set<String> {
        switch self {
        case .report: ["Cancel", "Save", "Form", "Report"]
        case .voiceInitiative: ["How It Works", "Show All"]
        }
    }
}

private struct WindowWithSheet: View {
    let kind: SheetKind
    let shown: ShownButtons

    var body: some View {
        Text("Window")
            .frame(width: 600, height: 400)
            .sheet(isPresented: .constant(true)) { SheetWithButtons(kind: kind, shown: shown) }
    }
}

/// A sheet with the buttons of one of the app's, in their places.
private struct SheetWithButtons: View {
    let kind: SheetKind
    let shown: ShownButtons

    var body: some View {
        NavigationStack {
            Text("Sheet")
                .frame(width: 480, height: 200)
                .toolbar {
                    switch kind {
                    case .report: reportButtons
                    case .voiceInitiative: voiceInitiativeButtons
                    }
                }
        }
    }

    @ToolbarContentBuilder private var reportButtons: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { button("Cancel") }
        ToolbarItem(placement: .besideSheetButtons) { button("Form") }
        ToolbarItem(placement: .confirmationAction) { button("Save") }
        ToolbarItem(placement: .besideSheetButtons) { button("Report") }
    }

    private var voiceInitiativeButtons: some ToolbarContent {
        ToolbarItemGroup(placement: .besideSheetButtons) {
            button("How It Works")
            Toggle("Show All", isOn: .constant(true)).onAppear { shown.names.insert("Show All") }
        }
    }

    private func button(_ name: String) -> some View {
        Button(name) {}.onAppear { shown.names.insert(name) }
    }
}
