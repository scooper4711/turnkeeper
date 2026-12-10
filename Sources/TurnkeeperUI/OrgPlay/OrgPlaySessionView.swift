import TurnkeeperKit
import SwiftUI

/// One run of a Society scenario (R14): its day and step, the GM, the seats, the scenario's encounters at the
/// session's difficulty with its fights, and Wrap Up Session.
struct OrgPlaySessionView: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model
    @State private var isWrappingUp = false
    @State private var isMarkingReported = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Day", value: OrgPlayDay.long(session.day))
                LabeledContent("Scenario", value: scenario?.name ?? "Deleted scenario")
                LabeledContent("Step", value: session.step.title)
            }
            OrgPlayGMSection(session: session)
            OrgPlaySeatsSection(session: session)
            OrgPlayFightsSection(session: session)
            actions
        }
        .formStyle(.grouped)
        .navigationTitle(title)
        .sheet(isPresented: $isWrappingUp) {
            OrgPlayWrapUpSheet(session: session, isPathfinder: model.campaign(session.campaignID)?.game == .pathfinder)
                .unpaintedSheet()
        }
    }

    private var scenario: Scenario? { model.scenario(session.scenarioID) }

    private var title: String {
        "\(OrgPlayDay.short(session.day)) · \(scenario?.name ?? "Session")"
    }

    private var actions: some View {
        Section {
            Button("Wrap Up Session", systemImage: "checkmark.seal") { isWrappingUp = true }
            if session.step == .toReport {
                Button("Handed to HQ", systemImage: "tray.and.arrow.up") {
                    model.library.handIn(orgPlaySession: session.id)
                }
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

/// Who reports the session: Me as GM, or another GM's Org Play # for a host reporting for them, and the
/// character # that gets the GM credit.
private struct OrgPlayGMSection: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("GM") {
            LabeledContent("Me as GM", value: meText)
            TextField("Report for another GM (Org Play #)", text: overrideID)
            TextField("Credit to character #", text: creditNumber)
        }
    }

    private var meText: String {
        guard let me = model.library.me else { return "Set your Org Play # in the event" }
        return me.societyID.isEmpty ? me.displayName : me.societyID
    }

    private var overrideID: Binding<String> {
        Binding(get: { session.gmOverride?.societyID ?? "" },
                set: { typed in
                    let trimmed = typed.trimmingCharacters(in: .whitespaces)
                    model.changeOrgPlaySession(session.id) {
                        $0.gmOverride = trimmed.isEmpty ? nil : SessionGM(societyID: trimmed)
                    }
                })
    }

    private var creditNumber: Binding<String> {
        Binding(get: { session.creditCharacterNumber },
                set: { typed in model.changeOrgPlaySession(session.id) { $0.creditCharacterNumber = typed } })
    }
}
