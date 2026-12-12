import SwiftUI

extension View {
    /// Keeps a form text field's title on screen on iPhone and iPad, where a form shows it only as a placeholder
    /// that disappears once the field has a value. The Mac's form already draws the title as a label, so a one-line
    /// field is left alone there. A multiline field (`stacked`) gets its title above it on both, and reads from the
    /// leading edge across the row, not right-aligned like a one-line value (#281).
    @ViewBuilder
    func fieldLabel(_ title: String, stacked: Bool = false) -> some View {
        if stacked {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                labelsHidden().leadingMultiline()
            }
        } else {
            #if os(iOS)
            LabeledContent(title) { labelsHidden().multilineTextAlignment(.trailing) }
            #else
            self
            #endif
        }
    }

    /// A multiline text field whose title is shown elsewhere (a section's heading): its text starts at the leading
    /// edge and takes the row's full width.
    func leadingMultiline() -> some View {
        multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}
