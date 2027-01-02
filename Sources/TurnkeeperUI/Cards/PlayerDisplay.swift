import FightRules
import TurnkeeperKit
import Observation
import PaintedSkins
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// What the players are being shown, and whether there is a second screen to show it on: an external
/// display or AirPlay screen on the iPad, or the Players window on the Mac.
@Observable
@MainActor
final class PlayerDisplay {
    static let shared = PlayerDisplay()

    /// The app's model, so the second screen finds creatures, art and handouts the way the GM's screen does.
    var model: AppModel?
    /// The fight on the board, for the player screen; nil when no board is open. Setting it replaces any handout.
    var fight: PlayerScreenFight? {
        didSet {
            if fight != nil { handout = nil }
            if fight != oldValue { TableSharing.shared.refresh() }
        }
    }
    /// The subsystem on the board, for the player screen; nil when no such board is open. Setting it replaces any
    /// handout.
    var subsystem: PlayerScreenSubsystem? {
        didSet {
            if subsystem != nil { handout = nil }
            if subsystem != oldValue { TableSharing.shared.refresh() }
        }
    }
    /// The GM's Player Screen toggle: whether the board's fight or subsystem shows on the second screen.
    var isPlayerScreenOn = false
    /// The handout on show, as its name and image path.
    private(set) var handout: (name: String, imagePath: String)?
    var hasSecondScreen = false

    private init() {}

    /// Shows the players nothing, as when no board or handout is open.
    func clear() {
        handout = nil
        fight = nil
        subsystem = nil
    }

    func show(handout: Handout) {
        self.handout = (handout.name, handout.imagePath)
        TableSharing.shared.refresh()
    }
}

/// The second screen's content: a handout, the fight or subsystem while the player screen is on, or a dark screen.
struct PlayerScreen: View {
    @State private var display = PlayerDisplay.shared

    var body: some View {
        Group {
            if let model = display.model {
                ZStack {
                    // A fight is drawn on the board's own surface (R4.14.1); a handout and a dark screen on black.
                    if showsFight { PadBackground() } else { Color.black.ignoresSafeArea() }
                    content.battleCardEnvironment(model)
                }
                .boardSkin(for: model.game)
                .skinAppearance(for: model.game)
                .environment(model)
            } else {
                Color.black.ignoresSafeArea()
            }
        }
        .animation(.easeInOut, value: display.fight?.activeKey)
    }

    private var showsFight: Bool { display.handout == nil && display.isPlayerScreenOn && display.fight != nil }

    @ViewBuilder
    private var content: some View {
        if let handout = display.handout {
            HandoutPlayerView(name: handout.name, imagePath: handout.imagePath).transition(.opacity)
        } else if display.isPlayerScreenOn, let fight = display.fight {
            LocalPlayerScreen(fight: fight)
        } else if display.isPlayerScreenOn, let subsystem = display.subsystem {
            SubsystemPlayerScreen(screen: subsystem)
        }
    }
}

#if os(iOS)
/// Routes an external display or AirPlay screen to the player screen; other scenes use SwiftUI's own.
final class TurnkeeperAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _: UIApplication, configurationForConnecting session: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        guard session.role == .windowExternalDisplayNonInteractive else {
            return UISceneConfiguration(name: nil, sessionRole: session.role)
        }
        let configuration = UISceneConfiguration(name: "Players", sessionRole: session.role)
        configuration.delegateClass = ExternalDisplaySceneDelegate.self
        return configuration
    }
}

/// Shows the player screen on an external display while it is connected.
final class ExternalDisplaySceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options _: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: PlayerScreen())
        window.isHidden = false
        self.window = window
        MainActor.assumeIsolated { PlayerDisplay.shared.hasSecondScreen = true }
    }

    func sceneDidDisconnect(_: UIScene) {
        window = nil
        MainActor.assumeIsolated { PlayerDisplay.shared.hasSecondScreen = false }
    }
}
#endif

/// A board's Player Screen toggle. On the Mac it opens and closes the Players window; on the iPad the board's player
/// screen goes to an external display, or covers this screen, to be held up to the table, until its X is tapped.
struct PlayerScreenToggle: View {
    @State private var display = PlayerDisplay.shared
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    #endif

    var body: some View {
        Toggle("Player Screen", systemImage: "tv", isOn: isOn)
            .skinToggle { $0.toggleStyle(.button) }
            .help("Show the players what is happening on this board, without what is only for the GM.")
            #if os(iOS)
            .fullScreenCover(isPresented: isCoveringThisScreen) {
                CoveringPlayerScreen { display.isPlayerScreenOn = false }
            }
            #endif
    }

    private var isOn: Binding<Bool> {
        Binding(get: { display.isPlayerScreenOn }, set: { isOn in
            display.isPlayerScreenOn = isOn
            #if os(macOS)
            if isOn { openWindow(id: PlayerWindow.id) } else { dismissWindow(id: PlayerWindow.id) }
            #endif
        })
    }

    #if os(iOS)
    private var isCoveringThisScreen: Binding<Bool> {
        Binding(get: { display.isPlayerScreenOn && !display.hasSecondScreen },
                set: { if !$0 { display.isPlayerScreenOn = false } })
    }
    #endif
}

#if os(iOS)
/// The player screen over the GM's own, with an X in the corner of the one that leaves a followed table. Only the X
/// closes it: a player who touches the screen would otherwise see the GM's board.
private struct CoveringPlayerScreen: View {
    let close: () -> Void
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        PlayerScreen()
            // On an iPad the X fits in the margin. An iPhone has none, so the X would cover the first strip.
            .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: hasMargin ? 0 : 28) }
            .overlay(alignment: .topLeading) { closeButton.padding(hasMargin ? 4 : 0) }
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
    }

    private var hasMargin: Bool { width == .regular && height == .regular }

    /// On a disc of its own, since the board under it is light or dark.
    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 28, height: 28)
                .background(.black.opacity(0.45), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close Player Screen")
    }
}
#endif

extension View {
    /// A handout takes the whole screen on the iPad, so it can be held up to the table. The Mac shows it as a
    /// sheet; the Players window is the full-size option there.
    @ViewBuilder
    func playerPresentation<Content: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}
