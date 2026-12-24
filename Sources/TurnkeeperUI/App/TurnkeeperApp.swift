import AppNotices
import BattleCards
import Bestiary
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The app, shared by the iPad and Mac entry points.
public struct TurnkeeperApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(TurnkeeperAppDelegate.self) private var appDelegate
    #endif
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        #if DEBUG && os(iOS)
        UITestAnimations.turnOffIfRequested()
        #endif
        let model = AppModel.live()
        Fonts.register(from: BestiaryStore.locateGeneratedDirectory())
        PlayerDisplay.shared.model = model
        TableSharing.shared.model = model
        _model = State(initialValue: model)
    }

    public var body: some Scene {
        mainWindow
            .defaultSize(width: 1280, height: 860)
            .commands {
                AboutCommands(info: .turnkeeper)
                #if os(macOS)
                PrivacyCommands()
                MainWindowCommands()
                // Style in the View menu; the iPad has it in the Campaigns ⋯ menu and the board's.
                SkinStyleCommands(AppSkins.style, isOffered: model.offersStyle)
                #endif
                LibraryCommands(model: model)
            }
        #if os(iOS)
        AboutWindow(info: .turnkeeper)
        #endif
        #if os(macOS)
        Window("Players", id: PlayerWindow.id) {
            PlayerScreen()
                .bringsBackMainWindow()
                // The window is the player screen: open is on, closed is off.
                .onAppear {
                    PlayerDisplay.shared.hasSecondScreen = true
                    PlayerDisplay.shared.isPlayerScreenOn = true
                }
                .onDisappear {
                    PlayerDisplay.shared.hasSecondScreen = false
                    PlayerDisplay.shared.isPlayerScreenOn = false
                }
        }
        .defaultSize(width: 1280, height: 720)
        Settings { TurnkeeperSettings(model: model) }
        #endif
    }

    private var mainWindow: some Scene {
        #if os(macOS)
        WindowGroup(id: MainWindow.id) { mainContent }
        #else
        WindowGroup { mainContent }
        #endif
    }

    private var mainContent: some View {
        RootView()
            .environment(model)
            .onOpenURL { url in model.importLibraryFile(url) }
            #if os(macOS)
            .background(MainWindowReporter())
            // At launch and each time the app comes forward, so installing Pawn Shop shows its menu item (R3.9).
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.lookForPawnShop()
            }
            #endif
            .pausesWhenCovered(TableSharing.shared.announcement)
            .onChange(of: scenePhase) { old, phase in
                if phase != .active { model.saveAndCloseSharedLibrary() }
                if phase == .active { model.resumeCloudSync() }
                // iOS closes the listener in the background; the followers come back on their own.
                if phase == .active, old == .background { Task { await TableSharing.shared.resume() } }
            }
    }
}

enum PlayerWindow {
    static let id = "players"
}

#if os(macOS)
/// The privacy policy, in the Help menu.
struct PrivacyCommands: Commands {
    // A literal URL that is known to parse.
    // swiftlint:disable:next force_unwrapping
    private static let policy = URL(string: "https://github.com/scooper4711/turnkeeper/blob/main/PRIVACY.md")!

    var body: some Commands {
        CommandGroup(after: .help) {
            Link("Turnkeeper Privacy Policy", destination: Self.policy)
        }
    }
}
#endif
