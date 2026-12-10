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

    private var sessions: [OrgPlaySession] {
        model.library.orgPlaySessions(in: scenario.campaignID).filter { $0.scenarioID == scenario.id }
    }
}
