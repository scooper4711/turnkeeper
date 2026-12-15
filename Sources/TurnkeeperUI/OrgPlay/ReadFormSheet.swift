import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Read Form… (R14.29.7): reads the session's kept form for the Org Play IDs and character numbers its seats lack,
/// and shows every number it read for the GM to confirm. Fill In writes the ones left on to the seats, as typing
/// them does; Cancel changes nothing, and stops a reading under way. Painted in the event's skin (R11.7).
struct ReadFormSheet: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// What the form's reading found and what the GM chose of it; nil while it is being read.
    @State private var choices: FormFillChoices?
    /// Why the pages couldn't be read, when they couldn't.
    @State private var failure: String?
    @State private var isShowingForm = false

    var body: some View {
        NavigationStack {
            Form { rows }
                .formStyle(.grouped)
                .navigationTitle("Read Form")
                .toolbar {
                    PaintedBarItem(.cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                    PaintedBarItem(.confirmationAction) {
                        Button("Fill In", action: fillIn)
                            .disabled(choices?.isAnythingOn != true)
                            .accessibilityIdentifier("readFormFillIn")
                            .paintedButton(.primary)
                    }
                }
                // After the toolbar, so that its buttons are on the skin's plates.
                .paintedSheet()
        }
        .sheetFrame(minWidth: 460, minHeight: 440)
        // Canceled with the sheet: Cancel stops the reading.
        .task { await read() }
        .showsKeptForm(of: session, isPresented: $isShowingForm)
    }

    @ViewBuilder private var rows: some View {
        if let choices, !choices.reading.isEmpty {
            FormFindingsSection(session: session, choices: bound(choices))
            UnassignedNumbersSection(session: session, choices: bound(choices))
        } else if choices != nil || failure != nil {
            nothingRead
        } else {
            PaintedSection {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Reading the form…").paintedValue()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("readFormReading")
            }
        }
    }

    /// Nothing to confirm: the GM types the numbers, with the form to read them from.
    private var nothingRead: some View {
        PaintedSection {
            Text(nothingReadText).paintedValue()
                .accessibilityIdentifier("readFormNothing")
            Button("Open Form", systemImage: "doc.text") { isShowingForm = true }
                // Off once the form is removed, as from the opened form itself, or its pages aren't here.
                .disabled(model.orgPlayForm(of: session.id).flatMap(model.pdf(of:)) == nil)
                .accessibilityIdentifier("readFormOpenForm")
                .paintedButton()
        }
    }

    private var nothingReadText: String {
        let reason = failure ?? "Nothing on the form could be read with confidence."
        return "\(reason) Type the numbers from the form."
    }

    /// The choices as the rows change them.
    private func bound(_ shown: FormFillChoices) -> Binding<FormFillChoices> {
        Binding { choices ?? shown } set: { choices = $0 }
    }

    private func read() async {
        do {
            choices = FormFillChoices(try await model.readForm(of: session.id))
        } catch is CancellationError {
            // The sheet is closing.
        } catch {
            failure = error.localizedDescription
        }
    }

    private func fillIn() {
        guard let choices else { return }
        model.fillIn(choices.fillings, of: session.id)
        dismiss()
    }
}

extension View {
    /// Shows Read Form… for a session over its page (R14.29.6).
    func readsKeptForm(of session: OrgPlaySession, isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) { ReadFormSheet(session: session) }
    }
}
