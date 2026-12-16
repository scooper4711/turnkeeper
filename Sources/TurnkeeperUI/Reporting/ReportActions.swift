import SwiftUI

/// The two buttons the report sheet ends in (R14.7): Save, which keeps what the sheet holds and makes the session To
/// report, and Report to Paizo, which sends it. On the Mac they are the sheet's buttons, beside Cancel; on an iPhone
/// and an iPad they are a bar along the sheet's bottom, since a navigation bar has no room for both beside the
/// title, Cancel and the Form menu.
struct ReportActions {
    /// Whether there is a session to keep the sheet's entries on, and no report under way.
    let canSave: Bool
    /// Whether the report has all paizo.com needs (R13.6), and none is under way.
    let canReport: Bool
    let save: () -> Void
    let report: () -> Void

    var saveButton: some View {
        Button("Save", action: save)
            .disabled(!canSave)
            .help("Keeps what you entered and marks the session To report")
            .accessibilityIdentifier("saveReport")
    }

    var reportButton: some View {
        Button("Report to Paizo", action: report)
            .disabled(!canReport)
            .accessibilityIdentifier("reportSubmit")
    }
}

#if os(iOS)
/// Save and Report to Paizo along the bottom of the report sheet. As a safe area's inset it stays above the
/// keyboard, so a number typed last doesn't hide the buttons.
struct ReportActionBar: View {
    let actions: ReportActions

    var body: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            // Return saves with a keyboard, as on the Mac; Report to Paizo is always a tap (R14.7).
            // Painted first, so that the plate is the button's own style and the bordered one is Flat's.
            actions.saveButton.paintedButton().buttonStyle(.bordered).keyboardShortcut(.defaultAction)
            actions.reportButton.paintedButton(.primary).buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.vertical, 10)
        .paintedBottomBar { $0.background(.bar) }
    }
}
#endif

/// A report sheet's keeps of its edits, counted, with the session of the last one: a session's page watches it to
/// begin its sitting again, and only for its own session.
struct ReportEditsKept: Equatable {
    private(set) var sessionID: UUID?
    private(set) var count = 0

    mutating func note(_ sessionID: UUID) {
        self.sessionID = sessionID
        count += 1
    }
}
