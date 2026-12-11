import SwiftUI

extension View {
    /// Keeps a form text field's title on screen on iPhone and iPad, where a form shows it only as a placeholder
    /// that disappears once the field has a value. The Mac's form already draws the title as a label, so the field
    /// is left alone there. A multiline field (`stacked`) gets its title above it, a one-line field gets it beside.
    @ViewBuilder
    func fieldLabel(_ title: String, stacked: Bool = false) -> some View {
        #if os(iOS)
        if stacked {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                labelsHidden()
            }
        } else {
            LabeledContent(title) { labelsHidden().multilineTextAlignment(.trailing) }
        }
        #else
        self
        #endif
    }
}
