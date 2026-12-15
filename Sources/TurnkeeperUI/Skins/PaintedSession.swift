import PaintedSkins
import SwiftUI

// What the session's page and its sheets add to the painted pages' helpers (#336, R11.7). The guide is in
// `PaintedDetail.swift`. Flat, each returns what it was given.

extension View {
    /// A control the system tints, in the face's accent and the painted rows' type: a menu `Picker` in a row (its
    /// label a `Text(…).paintedLabel()`), whose chosen value then reads as a painted menu's, or an icon-only `Menu`.
    /// Flat, as it is.
    func paintedAccent() -> some View {
        modifier(PaintedAccent())
    }
}

/// A row with a label and a value nobody types: "Org Play ID, 123456". Painted, the label in the accent and the
/// value in full ink, read as one element with both, as the system's own row is. Flat, `LabeledContent` itself.
struct PaintedLabeledValue: View {
    let title: String
    let value: String
    @PageSkin private var skin

    init(_ title: String, value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        if skin == nil {
            LabeledContent(title, value: value)
        } else {
            LabeledContent {
                Text(value).paintedValue()
            } label: {
                Text(title).paintedLabel()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private struct PaintedAccent: ViewModifier {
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
