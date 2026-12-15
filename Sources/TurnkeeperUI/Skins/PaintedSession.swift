import PaintedSkins
import SwiftUI

// What the session's page and its sheets add to the painted pages' helpers (#336, R11.7). The guide is in
// `PaintedDetail.swift`. Flat, each returns what it was given.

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
