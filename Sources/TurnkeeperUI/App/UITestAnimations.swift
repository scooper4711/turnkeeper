#if DEBUG && os(iOS)
import Foundation
import UIKit

/// Turns UIKit's animations off for a UI test that asks for it (launch argument `-UITestNoAnimations`). After a strip's
/// context menu the app never reports its animations finished, and XCUITest then waits 60 s for it to go idle before
/// the next step (#235). Not for every test: without animations a SwiftUI `Menu` never shows its items.
enum UITestAnimations {
    @MainActor
    static func turnOffIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains("-UITestNoAnimations") else { return }
        UIView.setAnimationsEnabled(false)
    }
}
#endif
