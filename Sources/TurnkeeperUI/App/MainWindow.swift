#if os(macOS)
import AppKit
import SwiftUI

/// The Mac's main window, the planner and the board.
@MainActor
enum MainWindow {
    nonisolated static let id = "main"

    /// The main windows made so far, as they report themselves: SwiftUI's own names for its windows aren't documented.
    fileprivate static let windows = NSHashTable<NSWindow>.weakObjects()

    /// The main window that is on screen or in the Dock, if any. A closed one may still be around.
    static var opened: NSWindow? {
        windows.allObjects.first { $0.isVisible || $0.isMiniaturized }
    }
}

/// Behind the main window's content: tells `MainWindow` which window that is.
struct MainWindowReporter: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ReportingView() }

    func updateNSView(_ view: NSView, context: Context) {}

    private final class ReportingView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { MainWindow.windows.add(window) }
        }
    }
}

/// The Window menu's way to the main window (#370): File has no New Window, and the Dock icon opens one only when no
/// window shows, so with the Players window open a closed main window was gone until the app was started again.
struct MainWindowCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(before: .windowList) {
            Button("Turnkeeper") {
                if let window = MainWindow.opened {
                    window.makeKeyAndOrderFront(nil)
                } else {
                    openWindow(id: MainWindow.id)
                }
            }
        }
    }
}

extension View {
    /// For the Players window: macOS opens it again at launch, alone if the main window was closed before the last
    /// quit. Keeping it from coming back doesn't help: the app then starts without any window.
    func bringsBackMainWindow() -> some View {
        modifier(MainWindowRestorer())
    }
}

private struct MainWindowRestorer: ViewModifier {
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.task {
            // A main window that macOS is opening again as well comes up in this time. On a slower Mac the GM gets a
            // second one at that launch, to close. Hidden, an app's open windows don't count as visible.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, !NSApp.isHidden, MainWindow.opened == nil else { return }
            openWindow(id: MainWindow.id)
        }
    }
}
#endif
