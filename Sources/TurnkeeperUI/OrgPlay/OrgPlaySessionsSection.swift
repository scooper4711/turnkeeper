import TurnkeeperKit
import SwiftUI

/// A Society event's sessions (R14.2), the ones being played pinned first, then the newest day first, with
/// + New Session, which first asks for one of the event's scenarios.
struct OrgPlaySessionsSection: View {
    let campaign: Campaign
    @Environment(AppModel.self) private var model
    @State private var isPickingScenario = false

    var body: some View {
        Section {
            ForEach(sessions) { session in
                OrgPlaySessionRow(session: session)
                    .plannerRow(selected: model.selection == .orgPlaySession(session.id))
                    .tag(PlannerSelection.orgPlaySession(session.id))
                    .contextMenu {
                        if session.reportID == nil {
                            Button("Report to Paizo…", systemImage: "paperplane") { model.report(session) }
                        }
                        Button("Delete Session", systemImage: "trash", role: .destructive) {
                            model.library.deleteOrgPlaySession(session.id)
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

/// "▶ Sat, Dec 12 · The Handmaiden's Gaze", with its step or the round of a fight in progress.
private struct OrgPlaySessionRow: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        LabeledContent {
            Text(detail).quiet()
                .accessibilityIdentifier("sessionRowStep")
        } label: {
            Label {
                PlannerName("\(OrgPlayDay.short(session.day)) · \(scenarioName)")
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

/// A session's day, stored as "2026-12-04", as the planner shows it.
enum OrgPlayDay {
    /// "Fri, Dec 4"; the stored text when it isn't a day.
    static func short(_ day: String) -> String {
        guard let date = ReportDraft.date(ofDay: day) else { return day }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Friday, December 4, 2026"; the stored text when it isn't a day.
    static func long(_ day: String) -> String {
        guard let date = ReportDraft.date(ofDay: day) else { return day }
        return date.formatted(date: .complete, time: .omitted)
    }
}
