import TurnkeeperKit
import SwiftUI

/// What a research plan sets beyond its topics: how long a check takes in the story. Research has no rounds to
/// limit: it is kept from session to session.
struct ResearchSections: View {
    let editing: PlanEditing

    var body: some View {
        Section {
            LabeledTextField(title: "Each check takes", prompt: "1 hour", asksFirst: editing.isBeingRun,
                             text: editing.binding(\.roundLength))
        } header: {
            Text("Research")
        } footer: {
            Text("Research is kept from session to session: close its board when the players move on, and Resume "
                + "brings it back. Whatever a topic's points reach, the players learn.")
        }
        if editing.plan.targets.isEmpty {
            Section {
                Label("Add the topics the players can study.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
    }
}
