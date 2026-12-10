import TurnkeeperKit
import SwiftUI

/// A Society scenario's sessions on its page, with Start Session, which starts one today (R14.2).
struct ScenarioSessionsSection: View {
    let scenario: Scenario
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(sessions) { session in
                Button {
                    model.selection = .orgPlaySession(session.id)
                } label: {
                    LabeledContent(OrgPlayDay.short(session.day), value: session.step.title)
                }
                .buttonStyle(.borderless)
            }
            Button("Start Session", systemImage: "play.circle") {
                model.startOrgPlaySession(scenarioID: scenario.id)
            }
            .accessibilityIdentifier("startSession")
        } header: {
            Text("Sessions")
        }
    }

    private var sessions: [OrgPlaySession] { model.orgPlaySessions(of: scenario) }
}

/// How many sessions a Society scenario has, and how many wait to be reported: "3 sessions · 1 to report".
enum ScenarioSessionCount {
    /// Empty when the scenario has no sessions.
    static func text(_ sessions: [OrgPlaySession]) -> String {
        guard !sessions.isEmpty else { return "" }
        let count = sessions.count == 1 ? "1 session" : "\(sessions.count) sessions"
        let toReport = sessions.filter { $0.step == .toReport }.count
        return toReport == 0 ? count : "\(count) · \(toReport) to report"
    }
}
