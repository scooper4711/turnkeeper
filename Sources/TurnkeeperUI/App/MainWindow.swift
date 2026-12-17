#if os(macOS)
import AppKit
import SwiftUI

/// The Mac's main window, the planner and the board.
@MainActor
enum MainWindow {
    nonisolated static let id = "main"

    /// The main window that is on screen or in the Dock, if any. SwiftUI names a group's windows after its id, such
    /// as "main-AppWindow-1", and may keep a closed one around.
    static func opened(among windows: [NSWindow]) -> NSWindow? {
        windows.first { window in
            window.identifier?.rawValue.hasPrefix(id + "-") == true && (window.isVisible || window.isMiniaturized)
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
                if let window = MainWindow.opened(among: NSApp.windows) {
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
            // A main window that macOS is opening again as well comes up in this time.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, MainWindow.opened(among: NSApp.windows) == nil else { return }
            openWindow(id: MainWindow.id)
        }
    }
}
#endif
