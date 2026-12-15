import DocumentCapture
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// What a kept form's row asks its page to show: the page presents them, since a sheet on a form's row closes when
/// the row is made again.
struct KeptFormPrompts {
    var isShowingForm = false
    var isRemovingForm = false
    var isReadingForm = false
}

/// The session's paper reporting form on its page (R14.28): Scan Form at any step, and once a form is kept one row
/// with how many pages since when, Open, and a menu of Read Form… (R14.29.6), Scan Form Again and Remove. The page
/// presents what the row asks for (`KeptFormPrompts`).
struct OrgPlayFormSection: View {
    let session: OrgPlaySession
    @Binding var prompts: KeptFormPrompts
    @Environment(AppModel.self) private var model

    var body: some View {
        PaintedSection {
            if let form = model.orgPlayForm(of: session.id) {
                keptRow(form)
            } else {
                ScanFormMenu(sessionID: session.id).paintedMenu()
            }
        } header: {
            Text("Reporting form")
        } footer: {
            Text(footer)
        }
    }

    /// The kept form in one row: what is kept, Open, and the rest in a menu.
    private func keptRow(_ form: OrgPlayForm) -> some View {
        HStack(spacing: 12) {
            keptLabel(form)
            Spacer(minLength: 0)
            // Painted first, so that the plate is the button's own style and the bordered one is Flat's.
            Button("Open") { prompts.isShowingForm = true }
                .paintedButton()
                .buttonStyle(.bordered)
                .disabled(model.pdf(of: form) == nil)
                .accessibilityIdentifier("openForm")
            Menu {
                // Off when no seat lacks a number, and while the pages aren't on this device.
                Button("Read Form…", systemImage: "text.viewfinder") { prompts.isReadingForm = true }
                    .disabled(session.seatsLackingNumbers.isEmpty || model.pdf(of: form) == nil)
                    .accessibilityIdentifier("readForm")
                // A section, not a submenu: one tap fewer, as Report to Paizo's Form menu.
                Section("Scan Form Again") { ScanFormItems(sessionID: session.id) }
                Button("Remove Form…", systemImage: "trash", role: .destructive) { prompts.isRemovingForm = true }
                    .accessibilityIdentifier("removeForm")
            } label: {
                Label("More", systemImage: "ellipsis.circle").labelStyle(.iconOnly)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .paintedAccent()
            .fixedSize()
            .accessibilityLabel("Form actions")
            .accessibilityIdentifier("formActions")
        }
        // Two controls in one row of a list: without this a tap anywhere on the row presses both.
        .buttonStyle(.borderless)
    }

    private func keptLabel(_ form: OrgPlayForm) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Form kept").paintedValue()
                Text(summary(of: form)).font(.caption).quiet()
                    .accessibilityIdentifier("sessionFormPages")
            }
        } icon: {
            Image(systemName: "doc.text").paintedValue()
        }
    }

    private func summary(of form: OrgPlayForm) -> String {
        "\(FormPages.count(form.pageCount)) · \(form.keptAt.formatted(date: .abbreviated, time: .shortened))"
    }

    private var footer: String {
        guard let form = model.orgPlayForm(of: session.id) else {
            return "Keep a picture of the paper form with the session, to read the handwriting when you report."
        }
        return model.pdf(of: form) == nil ? "The form's pages haven't arrived on this device yet." : ""
    }
}

extension View {
    /// Asks before removing a session's kept form (R14.28.5).
    func asksBeforeRemovingForm(of sessionID: UUID, isPresented: Binding<Bool>) -> some View {
        modifier(RemoveFormAlert(sessionID: sessionID, isPresented: isPresented))
    }

    /// Takes PDFs and pictures dropped on a session's page as its form, as Scan Form does (R14.28.1).
    func takesDroppedForms(for sessionID: UUID) -> some View {
        modifier(FormDropTarget(sessionID: sessionID))
    }
}

private struct RemoveFormAlert: ViewModifier {
    let sessionID: UUID
    @Binding var isPresented: Bool
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.alert("Remove this session's form?", isPresented: $isPresented) {
            Button("Remove Form", role: .destructive) { model.removeForm(of: sessionID) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its pages are deleted here and on your other devices. The session stays as it is.")
        }
    }
}

private struct FormDropTarget: ViewModifier {
    let sessionID: UUID
    @Environment(FormScan.self) private var scan
    @Environment(AppModel.self) private var model
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .documentDropTarget(sources: .files, isTargeted: { isTargeted = $0 }, onDrop: { document in
                scan.take(document, for: sessionID, in: model)
            })
            .overlay {
                if isTargeted {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: 3)
                        .padding(4)
                        .allowsHitTesting(false)
                }
            }
    }
}
