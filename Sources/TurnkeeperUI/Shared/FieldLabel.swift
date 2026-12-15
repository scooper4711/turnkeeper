import PaintedSkins
import SwiftUI

extension View {
    /// Keeps a form text field's title on screen on iPhone and iPad, where a form shows it only as a placeholder
    /// that disappears once the field has a value. The Mac's form already draws the title as a label, so a one-line
    /// field is left alone there. A multiline field (`stacked`) gets its title above it on both, and reads from the
    /// leading edge across the row, not right-aligned like a one-line value (#281).
    ///
    /// On a painted page the title is in the face's accent and the field in the skin's well (R11.7). The well goes
    /// around the field alone, so there the Mac's one-line field is labeled as on iOS.
    @ViewBuilder
    func fieldLabel(_ title: String, stacked: Bool = false) -> some View {
        if stacked {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).paintedLabel { $0.font(.caption).foregroundStyle(.secondary) }
                labelsHidden().leadingMultiline().paintedField()
            }
        } else {
            #if os(iOS)
            labeledField(title)
            #else
            modifier(MacFieldLabel(title: title))
            #endif
        }
    }

    /// The field beside its title, in a row of a form.
    fileprivate func labeledField(_ title: String) -> some View {
        LabeledContent {
            labelsHidden().multilineTextAlignment(.trailing).paintedField()
        } label: {
            Text(title).paintedLabel()
        }
    }

    /// A multiline text field whose title is shown elsewhere (a section's heading): its text starts at the leading
    /// edge and takes the row's full width.
    func leadingMultiline() -> some View {
        multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if os(macOS)
/// The Mac's one-line field: as the form draws it, and on a painted page beside its title, so that the well is
/// around the field and not around the title too.
private struct MacFieldLabel: ViewModifier {
    let title: String
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.labeledField(title)
        }
    }
}
#endif
