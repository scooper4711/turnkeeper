import TurnkeeperKit
import SwiftUI

/// One run of a Society scenario (R14): its start, which the GM can change, its step, the GM, the seats, the
/// scenario's encounters at the session's difficulty with its fights, its kept reporting form, and Wrap Up
/// Session.
struct OrgPlaySessionView: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model
    @State private var isWrappingUp = false
    @State private var isPickingPeople = false
    @State private var isMarkingReported = false
    @State private var isShowingForm = false
    @State private var isRemovingForm = false
    @State private var seatPrompts = SeatPrompts()

    var body: some View {
        Form {
            Section {
                DatePicker("Starts", selection: startsAt)
                    .disabled(session.reportID != nil)
                    .accessibilityIdentifier("sessionStartsAt")
                ScenarioPicker(session: session)
                OrgPlayStepStrip(session: session)
            }
            OrgPlayGMSection(session: session).id(session.id)
            OrgPlayFormSection(session: session, isShowingForm: $isShowingForm, isRemovingForm: $isRemovingForm)
            OrgPlaySeatsSection(session: session, prompts: $seatPrompts) { isPickingPeople = true }
            OrgPlayFightsSection(session: session)
            actions
        }
        .formStyle(.grouped)
        .navigationTitle(title)
        .takesDroppedForms(for: session.id)
        .showsKeptForm(of: session, isPresented: $isShowingForm)
        .asksBeforeRemovingForm(of: session.id, isPresented: $isRemovingForm)
        .sheet(isPresented: $isWrappingUp) {
            OrgPlayWrapUpSheet(session: session, isPathfinder: model.campaign(session.campaignID)?.game == .pathfinder)
                .unpaintedSheet()
        }
        // On the form, not on its Seats section: a sheet on a form's row closes when the row is made again.
        .sheet(isPresented: $isPickingPeople) { WhosHereSheet(sessionID: session.id).unpaintedSheet() }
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
        Section {
            Button("Wrap Up Session", systemImage: "checkmark.seal") { isWrappingUp = true }
                .accessibilityIdentifier("wrapUpSession")
            if session.step == .toReport {
                Button("Handed to HQ", systemImage: "tray.and.arrow.up") {
                    model.library.handIn(orgPlaySession: session.id)
                }
                .accessibilityIdentifier("handedToHQ")
            }
            if session.step == .handedIn {
                Button("Not Handed to HQ", systemImage: "arrow.uturn.backward") {
                    model.library.undoHandIn(orgPlaySession: session.id)
                }
                .accessibilityIdentifier("notHandedToHQ")
            }
            if session.reportID == nil {
                Button("Report to Paizo…", systemImage: "paperplane") { model.report(session) }
                    .accessibilityIdentifier("sessionReportToPaizo")
                Button("Mark as Reported…", systemImage: "checkmark.circle") { isMarkingReported = true }
            }
        }
        .confirmationDialog("Mark this session as reported?", isPresented: $isMarkingReported,
                            titleVisibility: .visible) {
            Button("Mark as Reported", action: markReported)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("For a session reported on paizo.com without Turnkeeper. Its fights are deleted.")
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
        Picker("Scenario", selection: scenarioID) {
            ForEach(model.library.scenarios(in: session.campaignID)) { Text($0.name).tag($0.id) }
            if model.scenario(session.scenarioID) == nil {
                Text("Deleted scenario").tag(session.scenarioID)
            }
        }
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

/// Who reports the session: Me as GM, or another GM's Org Play # for a host reporting for them, and the
/// character # that gets the GM credit. Each field reads from the session and writes to it as the GM types, so the
/// number pad, which has no Return, can't leave Report to Paizo or Mark as Reported with old values (#301), and an
/// edit kept from the report sheet shows here at once. The model saves the library a moment after the last change.
private struct OrgPlayGMSection: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("GM") {
            if let eventGMID {
                LabeledContent("Event's default GM", value: eventGMID)
            } else {
                LabeledContent("Me as GM", value: meText)
            }
            LabeledContent("Report for another GM (Org Play #)") {
                DigitsField(prompt: "Org Play #", limit: SocietyNumber.organizedPlayIDLength, value: overrideID)
            }
            LabeledContent("Credit to character #") {
                DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: creditNumber)
            }
        }
    }

    /// The event's own Default GM Org Play ID when it names someone other than Me as GM: the session reports
    /// from it (R13.4). Nil when the event has none or it is Me's.
    private var eventGMID: String? {
        guard let own = model.campaign(session.campaignID)?.defaultGMID, !own.isEmpty,
              own != model.library.me?.societyID else { return nil }
        return own
    }

    private var meText: String {
        guard let me = model.library.me else { return "Set your Org Play # in the event" }
        return me.societyID.isEmpty ? me.name : me.societyID
    }

    /// The other GM's Org Play #. Writes only a change from the live session, so showing the page writes nothing.
    private var overrideID: Binding<String> {
        Binding {
            session.gmOverride?.societyID ?? ""
        } set: { typed in
            guard let live = model.orgPlaySession(session.id), typed != live.gmOverride?.societyID ?? "" else { return }
            model.changeOrgPlaySession(session.id) { $0.reportFor(gmSocietyID: typed) }
        }
    }

    /// The character # that gets the GM credit; writes only a change from the live session.
    private var creditNumber: Binding<String> {
        Binding {
            session.creditCharacterNumber
        } set: { typed in
            guard let live = model.orgPlaySession(session.id), typed != live.creditCharacterNumber else { return }
            model.changeOrgPlaySession(session.id) { $0.creditCharacterNumber = typed }
        }
    }
}
