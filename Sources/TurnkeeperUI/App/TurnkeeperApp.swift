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
    @State private var shown: ShownLibrary
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        let model = AppModel.live()
        Fonts.register(from: BestiaryStore.locateGeneratedDirectory())
        model.saveWhenQuitting()
        _shown = State(initialValue: ShownLibrary(own: model))
    }

    private var model: AppModel { shown.model }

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
                LibraryCommands(shown: shown)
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
        Settings { TurnkeeperSettings(shown: shown) }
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
        VStack(spacing: 0) {
            #if os(iOS)
            DemoBar()
            #endif
            // A view of its own for each library, so no selection or open sheet crosses over.
            RootView().id(ObjectIdentifier(model))
        }
            .environment(model)
            .environment(shown)
            .onOpenURL(perform: shown.open)
            #if os(macOS)
            .background(MainWindowReporter())
            .background(DemoBarInTitle(shown: shown, isOn: shown.demo != nil))
            // At launch and each time the app comes forward, so installing Pawn Shop shows its menu item (R3.9).
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.lookForPawnShop()
            }
            #endif
            .pausesWhenCovered(TableSharing.shared.announcement)
            .onChange(of: scenePhase) { old, phase in
                shown.follow(phase)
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
