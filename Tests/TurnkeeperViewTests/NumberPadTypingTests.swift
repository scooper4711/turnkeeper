import AppKit
import SwiftUI
import Testing
@testable import TurnkeeperUI

/// A pad takes what is typed on a Mac's keyboard as soon as it opens, without a click first (#442).
@MainActor
@Suite struct NumberPadTypingTests {
    @Test(.enabled(if: CGSessionCopyCurrentDictionary() != nil, "A sheet only opens in a desktop session"),
          .timeLimit(.minutes(1)))
    func typedDigitsAndDeleteReachThePad() async throws {
        let entry = Entry()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 500), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: WindowWithPad(entry: entry))
        window.orderFront(nil)
        defer {
            window.sheets.forEach(window.endSheet)
            window.close()
        }
        try await wait("The pad never opened") { entry.isShown }
        let sheet = try #require(window.sheets.first)

        try type("1", keyCode: 18, in: sheet)
        try await wait("The first digit didn't arrive") { entry.digits == "1" }
        try type("4", keyCode: 21, in: sheet)
        try await wait("The second digit didn't arrive") { entry.digits == "14" }
        try type("\u{7F}", keyCode: 51, in: sheet)
        try await wait("Delete didn't take a digit back") { entry.digits == "1" }
    }

    private func type(_ characters: String, keyCode: UInt16, in window: NSWindow) throws {
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                     windowNumber: window.windowNumber, context: nil, characters: characters,
                                     charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode)
        window.sendEvent(try #require(event))
    }

    /// Waits up to five seconds, for a busy Mac.
    private func wait(_ failure: Comment, until isDone: () -> Bool) async throws {
        for _ in 0..<100 where !isDone() { try await Task.sleep(for: .milliseconds(50)) }
        try #require(isDone(), failure)
    }
}

@MainActor @Observable
private final class Entry {
    var digits = ""
    @ObservationIgnored var isShown = false
}

/// Keeps the digits in a state, as the app's pads do.
private struct WindowWithPad: View {
    let entry: Entry
    @State private var digits = ""

    var body: some View {
        Text("Window")
            .frame(width: 500, height: 500)
            .sheet(isPresented: .constant(true)) {
                NumberPad(digits: $digits).padding()
                    .onAppear { entry.isShown = true }
                    .onChange(of: digits) { entry.digits = digits }
            }
    }
}
