import AppKit
import SwiftUI
import Testing
@testable import TurnkeeperUI

/// A sheet's width class changes as it opens on a large iPad (#403) and when a large iPhone is turned (#411). A Mac
/// has no such change of its own, so these tests make it.
@MainActor
@Suite struct SheetFrameTests {
    @Test(arguments: [(UserInterfaceSizeClass.regular, UserInterfaceSizeClass.compact), (.compact, .regular)])
    func aNewWidthClassKeepsTheContent(from first: UserInterfaceSizeClass, to second: UserInterfaceSizeClass)
        async throws {
        let sheet = SheetModel(widthClass: first)
        let hosting = NSHostingView(rootView: ProbedSheet(sheet: sheet))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.orderFront(nil)
        defer { window.close() }
        try await wait { sheet.seen == [first] }
        #expect(sheet.appearances == 1)

        sheet.widthClass = second
        try await wait { sheet.seen == [first, second] }
        // A second appearance would come with the change or right after it.
        try await Task.sleep(for: .milliseconds(200))
        #expect(sheet.appearances == 1, "The content was built anew, so what was typed in it is gone")
    }

    /// Waits up to five seconds, for a busy Mac.
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<100 where !isDone() { try await Task.sleep(for: .milliseconds(50)) }
        try #require(isDone(), "The sheet never got its width class")
    }
}

@MainActor @Observable
private final class SheetModel {
    var widthClass: UserInterfaceSizeClass
    @ObservationIgnored var appearances = 0
    /// The width classes the sheet's content has had, in order.
    @ObservationIgnored var seen: [UserInterfaceSizeClass] = []

    init(widthClass: UserInterfaceSizeClass) { self.widthClass = widthClass }
}

private struct ProbedSheet: View {
    let sheet: SheetModel

    var body: some View {
        SheetContent(sheet: sheet)
            .sheetFrame(minWidth: 300, minHeight: 200)
            .environment(\.horizontalSizeClass, sheet.widthClass)
    }
}

private struct SheetContent: View {
    let sheet: SheetModel
    @Environment(\.horizontalSizeClass) private var widthClass

    var body: some View {
        Text("Content")
            .onAppear { sheet.appearances += 1 }
            .onChange(of: widthClass, initial: true) {
                if let widthClass, sheet.seen.last != widthClass { sheet.seen.append(widthClass) }
            }
    }
}
