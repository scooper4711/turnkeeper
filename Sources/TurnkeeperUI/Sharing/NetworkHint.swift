import PaintedSkins
import SwiftUI
import TurnkeeperKit
#if os(iOS)
import UIKit
#endif

/// Says what to check when the devices at a table don't find each other. It doesn't say that Turnkeeper isn't
/// allowed to use the local network, since the system doesn't tell: without a network it looks the same.
struct NetworkHint: View {
    let text: String
    #if os(iOS)
    @Environment(\.openURL) private var openURL
    #endif

    var body: some View {
        PaintedSection {
            Text(text).paintedValue()
                .accessibilityIdentifier("networkHint")
            #if os(iOS)
            Button("Open Settings", action: openSettings).paintedAccent()
            #endif
        }
    }

    /// For the GM, whose table isn't announced.
    static var forSharing: String {
        #if os(macOS)
        "Other devices can't find this table yet. Check that this Mac is on the same network as they are, and that "
            + "Turnkeeper is allowed in System Settings > Privacy & Security > Local Network."
        #else
        "Other devices can't find this table yet. Check that this \(UIDevice.current.model) is on Wi-Fi and that "
            + "Turnkeeper may use the local network."
        #endif
    }

    /// For a player, who sees no table.
    static var forFollowing: String {
        let start = "No table found yet. Ask your GM to choose Share with Players, and join the same network. "
        #if os(macOS)
        return start + "Turnkeeper must also be allowed in System Settings > Privacy & Security > Local Network."
        #else
        return start + "Turnkeeper also needs to use the local network."
        #endif
    }

    #if os(iOS)
    /// Turnkeeper's own page in Settings.
    private func openSettings() {
        if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
    }
    #endif
}

extension View {
    /// Has VoiceOver read the hint once, as it appears.
    func announcesNetworkHint(_ text: String, when isShown: Bool) -> some View {
        onChange(of: isShown) { _, isShown in
            if isShown { AccessibilityNotification.Announcement(text).post() }
        }
    }

    /// Stops the wait's time while something covers the app on an iPhone or iPad, such as the system's question
    /// about the local network. A Mac's app is also inactive when another window is in front, so there it goes on.
    func pausesWhenCovered(_ wait: NetworkWait) -> some View {
        modifier(PausingWhenCovered(wait: wait))
    }
}

private struct PausingWhenCovered: ViewModifier {
    let wait: NetworkWait
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        #if os(iOS)
        content.onChange(of: scenePhase, initial: true) { _, phase in wait.isCounting = phase == .active }
        #else
        content
        #endif
    }
}
