import DemoContent
import Observation
import SwiftUI

/// Which library the app shows: the GM's own, or the demo, which anyone can open with Try the Demo and leave again.
/// The GM's own model stays alive behind the demo and is the only one that saves and syncs; the demo's has no file, no
/// shared library and no iCloud, and its pictures go with it. That a demo is open is stored nowhere, so quitting leaves
/// it.
@Observable
@MainActor
final class ShownLibrary {
    let own: AppModel
    private(set) var demo: AppModel?
    @ObservationIgnored private var demoFolder: URL?

    init(own: AppModel) {
        self.own = own
        connect()
    }

    var model: AppModel { demo ?? own }

    /// Not while players are watching: their screens would go dark without a word.
    var offersDemo: Bool { demo == nil && !TableSharing.shared.isOn && !PlayerDisplay.shared.isPlayerScreenOn }

    func startDemo() {
        guard demo == nil else { return }
        own.savePersonDraft()
        own.saveNow()
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TurnkeeperDemo-\(UUID().uuidString)", isDirectory: true)
        demoFolder = folder
        show(DemoLibrary.tour(bestiary: own.bestiary, folder: folder))
    }

    func leaveDemo() {
        guard demo != nil else { return }
        show(nil)
        if let demoFolder { try? FileManager.default.removeItem(at: demoFolder) }
    }

    /// A file opened from outside the app is meant for the GM's own library, so it leaves the demo first.
    func open(_ file: URL) {
        leaveDemo()
        own.importLibraryFile(file)
    }

    /// Saves and closes the GM's own library when the app leaves the foreground, whichever library shows: iOS may end
    /// the app then, and does while the shared database is open.
    func follow(_ phase: ScenePhase) {
        if phase == .active { own.resumeCloudSync() } else { own.saveAndCloseSharedLibrary() }
    }

    /// The players see nothing of the library that goes: sharing stops, and the player screen is dark.
    private func show(_ demo: AppModel?) {
        TableSharing.shared.stop()
        PlayerDisplay.shared.clear()
        self.demo = demo
        connect()
    }

    private func connect() {
        PlayerDisplay.shared.model = model
        TableSharing.shared.model = model
    }
}

/// Over everything while the demo is open: what it is, and the way out.
struct DemoBar: View {
    static let color = Color(red: 0.95, green: 0.78, blue: 0.35)
    var margin: CGFloat = 6
    @Environment(ShownLibrary.self) private var shown

    var body: some View {
        if shown.demo != nil {
            HStack {
                Text(DemoOptions.barText).font(.callout)
                Spacer()
                Button("Leave the Demo", action: shown.leaveDemo).buttonStyle(.bordered)
            }
            .foregroundStyle(.black)
            .tint(.black)
            .padding(.horizontal, 12)
            .padding(.vertical, margin)
            // With larger text the bar would leave no room for a single combatant on a small iPhone.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // Not under the clock, whose light signs can't be read on it.
            .background(Self.color, ignoresSafeAreaEdges: .horizontal)
        }
    }
}

/// Opens the demo; gone while it is open, and while the players are shown something.
struct TryDemoButton: View {
    @Environment(ShownLibrary.self) private var shown: ShownLibrary?

    var body: some View {
        if let shown, shown.offersDemo {
            Button("Try the Demo", systemImage: "sparkles", action: shown.startDemo)
                .accessibilityIdentifier("tryDemo")
        }
    }
}
