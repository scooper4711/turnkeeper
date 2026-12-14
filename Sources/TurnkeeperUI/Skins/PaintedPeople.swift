import PaintedSkins
import SwiftUI

// What People's sheets, the table-sharing sheets and the board's popovers add to the painted pages' helpers (#336,
// R11.7). The guide is in `PaintedDetail.swift`. Flat, each returns what it was given.

extension View {
    /// A control the system tints, in the face's accent and the painted rows' type: a menu `Picker` in a form's row,
    /// whose choice then reads as a painted menu's with the system's chevron, a `Toggle`'s switch, a row's button.
    /// Give a picker or a toggle a label of `Text(…).paintedLabel()`. Flat, as it is.
    func paintedAccentControl() -> some View {
        modifier(PaintedAccentControl())
    }
}

private struct PaintedAccentControl: ViewModifier {
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            content.font(PaintedType.label).tint(ink.accent.color)
        } else {
            content
        }
    }
}
