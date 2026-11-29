import SwiftUI

extension View {
    /// On the iPad and iPhone, as wide as its row, so that as a menu's label in a form or a list it opens the menu
    /// from anywhere along the row, not only from its words. A Mac's menu is a button of its own size.
    func fillingRow() -> some View {
        #if os(iOS)
        frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        #else
        self
        #endif
    }
}
