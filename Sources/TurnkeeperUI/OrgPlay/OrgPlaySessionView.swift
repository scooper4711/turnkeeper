import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// One run of a Society scenario (R14): its start, which the GM can change, its step, the GM, the seats, the
/// scenario's encounters at the session's difficulty with its fights, its kept reporting form, and Done Playing,
/// which opens Report to Paizo (R14.7).
struct OrgPlaySessionView: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model
    @State private var isPickingPeople = false
    @State private var isMarkingReported = false
    @State private var formPrompts = KeptFormPrompts()
    @State private var seatPrompts = SeatPrompts()

    var body: some View {
        Form {
            PaintedSection {
                ChipDatePicker(title: "Starts", selection: startsAt, identifier: "sessionStartsAt")
                    .disabled(session.reportID != nil)
                ScenarioPicker(session: session)
                OrgPlayStepStrip(session: session)
                SessionNameReminders(session: session)
            }
            OrgPlayGMSection(session: session).id(session.id)
            OrgPlayFormSection(session: session, prompts: $formPrompts)
            OrgPlaySeatsSection(session: session, prompts: $seatPrompts) { isPickingPeople = true }
            OrgPlayFightsSection(session: session)
            actions
        }
        .formStyle(.grouped)
        // Before the dialogs, alerts and sheets below, which stay the system's or paint themselves.
        .paintedPage()
        .navigationTitle(title)
        .confirmationDialog("Mark this session as reported?", isPresented: $isMarkingReported,
                            titleVisibility: .visible) {
            Button("Mark as Reported", action: markReported)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("For a session reported on paizo.com without Turnkeeper. Its fights are deleted.")
        }
        .takesDroppedForms(for: session.id)
        .showsKeptForm(of: session, isPresented: $formPrompts.isShowingForm)
        .asksBeforeRemovingForm(of: session.id, isPresented: $formPrompts.isRemovingForm)
        .readsKeptForm(of: session, isPresented: $formPrompts.isReadingForm)
        // On the form, not on its Seats section: a sheet on a form's row closes when the row is made again.
        .sheet(isPresented: $isPickingPeople) { WhosHereSheet(sessionID: session.id) }
        // Here for the same reason: what a seat's row asks for is shown by the page.
        .showsSeatPrompts($seatPrompts, pregens: model.tableBuddyChoices(for: session))
        .savesSeatNumbers(of: session.id, whenClosed: isPickingPeople)
    }

    private var scenario: Scenario? { model.scenario(session.scenarioID) }

    /// The session's start, which moves its day; a session moved in from a report shows noon on its day until the GM
    /// sets one. Writes only a change.
    private var startsAt: Binding<Date> {
        let shown = session.startsAt ?? ReportDraft.date(ofDay: session.day) ?? session.createdAt
        return Binding {
            shown
        } set: { date in
            guard date != shown else { return }
            model.changeOrgPlaySession(session.id) { $0.start(at: date) }
        }
    }

    private var title: String {
        "\(session.label()) · \(scenario?.name ?? "Session")"
    }

    private var actions: some View {
        PaintedSection {
            if session.step == .playing {
                Button("Done Playing", systemImage: "checkmark.seal") { model.report(session) }
                    .accessibilityIdentifier("donePlaying")
                    .paintedButton(.primary)
            }
            if session.step == .playing || session.step == .toReport {
                Button("Handed to HQ", systemImage: "tray.and.arrow.up") {
                    model.library.handIn(orgPlaySession: session.id)
                }
                .accessibilityIdentifier("handedToHQ")
                .paintedButton()
            }
            if session.step == .handedIn {
                Button("Not Handed to HQ", systemImage: "arrow.uturn.backward") {
                    model.library.undoHandIn(orgPlaySession: session.id)
                }
                .accessibilityIdentifier("notHandedToHQ")
                .paintedButton()
            }
            if session.reportID == nil {
                Button("Report to Paizo…", systemImage: "paperplane") { model.report(session) }
                    .accessibilityIdentifier("sessionReportToPaizo")
                    .paintedButton()
                Button("Mark as Reported…", systemImage: "checkmark.circle") { isMarkingReported = true }
                    .paintedButton()
            }
        }
    }

    /// Records the session as reported by hand, from what its report sheet would send (R14.9).
    private func markReported() {
        guard let draft = model.library.reportDraft(for: session) else { return }
        model.markReported(orgPlaySession: session.id, with: draft.report())
    }
}

/// The session's scenario, one of its event's, which can be changed until it is reported (R14.1.1).
private struct ScenarioPicker: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        Picker(selection: scenarioID) {
            ForEach(model.library.scenarios(in: session.campaignID)) { Text($0.name).tag($0.id) }
            if model.scenario(session.scenarioID) == nil {
                Text("Deleted scenario").tag(session.scenarioID)
            }
        } label: {
            Text("Scenario").paintedLabel()
        }
        .paintedAccent()
        .disabled(session.reportID != nil)
        .accessibilityIdentifier("sessionScenario")
    }

    private var scenarioID: Binding<UUID> {
        Binding {
            session.scenarioID
        } set: { id in
            model.library.changeScenario(of: session.id, to: id)
        }
    }
}
