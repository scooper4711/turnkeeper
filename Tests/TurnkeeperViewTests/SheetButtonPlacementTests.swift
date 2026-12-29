import AppKit
import SwiftUI
import Testing
@testable import TurnkeeperUI

/// A Mac sheet leaves out toolbar buttons that share its one place for the main button, without a word (#441). A
/// button left out never appears, so each of these says when it does.
@MainActor
@Suite struct SheetButtonPlacementTests {
    @Test(.enabled(if: CGSessionCopyCurrentDictionary() != nil, "A sheet only opens in a desktop session"),
          .timeLimit(.minutes(1)))
    func buttonsBesideCancelAndSaveAllShow() async throws {
        let shown = ShownButtons()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: WindowWithSheet(shown: shown))
        window.orderFront(nil)
        defer {
            window.sheets.forEach(window.endSheet)
            window.close()
        }
        // Up to five seconds, for a busy Mac.
        for _ in 0..<100 where shown.names.count < 4 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(shown.names == ["Cancel", "Save", "Form", "Report"])
    }

    /// The same rule for CI, which has no desktop session: `.primaryAction` is asked for only where it was checked.
    @Test func noOtherViewAsksForThePrimaryPlace() throws {
        // The place itself, and the kept form, whose Share is the only button there.
        let checked: Set = ["SheetButtonPlacement.swift", "KeptFormViewer.swift"]
        let sources = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../Sources/TurnkeeperUI").standardizedFileURL
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 100, "The sources weren't found")
        let asking = try files.filter { try String(contentsOf: $0, encoding: .utf8).contains(".primaryAction") }
        #expect(Set(asking.map(\.lastPathComponent)) == checked)
    }
}

@MainActor
private final class ShownButtons {
    var names: Set<String> = []
}

private struct WindowWithSheet: View {
    let shown: ShownButtons

    var body: some View {
        Text("Window")
            .frame(width: 600, height: 400)
            .sheet(isPresented: .constant(true)) { SheetWithButtons(shown: shown) }
    }
}

/// The report sheet's buttons, in their places.
private struct SheetWithButtons: View {
    let shown: ShownButtons

    var body: some View {
        NavigationStack {
            Text("Sheet")
                .frame(width: 480, height: 200)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { button("Cancel") }
                    ToolbarItem(placement: .besideSheetButtons) { button("Form") }
                    ToolbarItem(placement: .confirmationAction) { button("Save") }
                    ToolbarItem(placement: .besideSheetButtons) { button("Report") }
                }
        }
    }

    private func button(_ name: String) -> some View {
        Button(name) {}.onAppear { shown.names.insert(name) }
    }
}
