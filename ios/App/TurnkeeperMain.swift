import TurnkeeperUI
import UIKit

/// The iPad entry point. The app itself lives in the TurnkeeperUI package target, shared with the Mac.
@main
enum TurnkeeperMain {
    static func main() {
        #if DEBUG
        turnOffAnimationsIfRequested()
        #endif
        TurnkeeperApp.main()
    }

    #if DEBUG
    /// Turns UIKit's animations off for a UI test that asks for it (launch argument `-UITestNoAnimations`). After a
    /// strip's context menu the app never reports its animations finished, and XCUITest then waits 60 s for it to go
    /// idle before the next step (#235). Not for every test: without animations a SwiftUI `Menu` never shows its items.
    private static func turnOffAnimationsIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains("-UITestNoAnimations") else { return }
        UIView.setAnimationsEnabled(false)
    }
    #endif
}
