import TurnkeeperKit
import SwiftUI

/// A Society event's sessions (R14.2), the ones being played pinned first, then the newest day first, with
/// + New Session, which first asks for one of the event's scenarios. Delete Session asks first, from the list
/// (see `asksBeforeDeletingSession(_:)`).
struct OrgPlaySessionsSection: View {
    let campaign: Campaign
    @Binding var deleting: OrgPlaySession?
    @Environment(AppModel.self) private var model
    @State private var isPickingScenario = false

    var body: some View {
        Section {
            ForEach(sessions) { session in
                OrgPlaySessionRow(session: session)
                    .plannerRow(selected: model.selection == .orgPlaySession(session.id))
                    .tag(PlannerSelection.orgPlaySession(session.id))
                    .contextMenu {
                        if session.step == .playing {
                            Button("Done Playing", systemImage: "checkmark.seal") { model.report(session) }
                        }
                        if session.reportID == nil {
                            Button("Report to Paizo…", systemImage: "paperplane") { model.report(session) }
                        }
                        ScanFormMenu(sessionID: session.id)
                        Button("Delete Session…", systemImage: "trash", role: .destructive) {
                            deleting = session
                        }
                    }
            }
            newSessionMenu.plannerAddRow()
        } header: {
            Text("Sessions").plannerListTitle()
        }
    }

    /// Playing ones first; the kit already orders each group by day, the newest first.
    private var sessions: [OrgPlaySession] {
        let all = model.library.orgPlaySessions(in: campaign.id)
        return all.filter { $0.step == .playing } + all.filter { $0.step != .playing }
    }

    private var newSessionMenu: some View {
        Menu {
            ForEach(model.library.scenarios(in: campaign.id)) { scenario in
                Button(scenario.name) { model.startOrgPlaySession(scenarioID: scenario.id) }
            }
        } label: {
            Label("New Session", systemImage: "plus").fillingRow()
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .disabled(model.library.scenarios(in: campaign.id).isEmpty)
    }
}

extension View {
    /// Asks before deleting a session, saying that its fights go too. On the list, not on its Sessions section,
    /// where the dialog would close itself on the iPad when the section is made again.
    func asksBeforeDeletingSession(_ session: Binding<OrgPlaySession?>) -> some View {
        modifier(DeleteSessionDialog(session: session))
    }
}

private struct DeleteSessionDialog: ViewModifier {
    @Binding var session: OrgPlaySession?
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.confirmationDialog("Delete this session?", isPresented: isAsking, titleVisibility: .visible,
                                   presenting: session) { session in
            Button("Delete Session", role: .destructive) { model.deleteOrgPlaySession(session.id) }
            Button("Cancel", role: .cancel) {}
        } message: { session in
            Text(message(for: session))
        }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { session != nil }, set: { isShown in if !isShown { session = nil } })
    }

    private func message(for session: OrgPlaySession) -> String {
        let fights = model.library.fights(of: session)
        let count = fights.inProgress.count + fights.finished.count
        let seats = "Its seats and outcome are deleted"
        switch count {
        case 0: return seats + "."
        case 1: return seats + ", and so is its fight."
        default: return seats + ", and so are its \(count) fights."
        }
    }
}

/// "▶ Sat, Dec 12, 2:00 PM · The Handmaiden's Gaze", with its step or the round of a fight in progress, and a form
/// mark when its paper form is kept.
private struct OrgPlaySessionRow: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                if model.orgPlayForm(of: session.id) != nil {
                    // The paper form is kept with the session (R14.28.3).
                    Image(systemName: "doc.text").foregroundStyle(.secondary)
                        .accessibilityLabel("Form kept")
                        .accessibilityIdentifier("sessionRowForm")
                }
                Text(detail).quiet()
                    .accessibilityIdentifier("sessionRowStep")
            }
        } label: {
            Label {
                PlannerName("\(session.label()) · \(scenarioName)")
            } icon: {
                Image(systemName: session.step == .playing ? "play.fill" : "checkmark.circle")
            }
        }
    }

    private var scenarioName: String { model.scenario(session.scenarioID)?.name ?? "Deleted scenario" }

    private var detail: String {
        if session.step == .playing, let fight = model.library.fights(of: session).inProgress.last {
            return "Fight in progress · round \(max(fight.round, 1))"
        }
        return session.step.title
    }
}

/// How the board names a session, by its scenario and when it was played.
enum OrgPlayDay {
    /// "#7-22 · Sat 2:00 PM": the scenario's code, else its name, and the session's weekday and start, else its
    /// weekday, else its stored day.
    static func sessionLabel(_ session: OrgPlaySession, scenario: Scenario?) -> String {
        let code = scenario.map { $0.code.isEmpty ? $0.name : $0.code } ?? "Session"
        return "\(code) · \(when(session))"
    }

    private static func when(_ session: OrgPlaySession) -> String {
        if let startsAt = session.startsAt {
            return startsAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        }
        return ReportDraft.date(ofDay: session.day)?.formatted(.dateTime.weekday(.abbreviated)) ?? session.day
    }
}
