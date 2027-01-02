import SwiftUI

extension ToolbarItemPlacement {
    /// For a sheet's buttons besides the one that ends it. A Mac sheet shows one button of the primary and
    /// confirmation places together and drops the others without a word (#441), so there these stand at its lower
    /// left; on an iPhone or iPad they are in the bar, as primary actions.
    static var besideSheetButtons: ToolbarItemPlacement {
        #if os(macOS)
        .automatic
        #else
        .primaryAction
        #endif
    }
}
