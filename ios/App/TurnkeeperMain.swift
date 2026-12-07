#if DEBUG
import UIKit
#endif
import TurnkeeperUI

/// The iPad entry point. The app itself lives in the TurnkeeperUI package target, shared with the Mac.
@main
enum TurnkeeperMain {
    static func main() {
        #if DEBUG
        // The UI tests launch with this: XCUITest waits for animations to finish after a menu closes, and when the
        // notification never comes each wait times out at 60 seconds (#235).
        if CommandLine.arguments.contains("-UITestNoAnimations") {
            UIView.setAnimationsEnabled(false)
        }
        #endif
        TurnkeeperApp.main()
    }
}
