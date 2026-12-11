import TurnkeeperKit
import SwiftUI

/// The session's encounters (R14.21, R14.22): the scenario's grid fed with the seated table, the session's
/// difficulty highlighted and picked above it, and the fights it ran, those in progress with Resume.
struct OrgPlayFightsSection: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if let scenario = model.scenario(session.scenarioID) {
                difficultyPicker(scenario)
                ChallengePointsLine(scenario: scenario, party: table)
                ScenarioGrid(scenario: scenario, party: table, highlighted: difficulty) { encounter, label in
                    model.startFight(encounter: encounter, variantLabel: label, for: session)
                }
            } else {
                Text("This session's scenario was deleted.").foregroundStyle(.secondary)
            }
        } header: {
            Text("Encounters")
        }
        fightsList
    }

    private var table: Party { model.library.table(for: session) }
    private var difficulty: String? { model.library.difficulty(of: session) }

    /// Starts on the difficulty the points pick; choosing another keeps it for later fights.
    private func difficultyPicker(_ scenario: Scenario) -> some View {
        Picker("Difficulty", selection: chosenDifficulty) {
            ForEach(model.shownVariantLabels(of: scenario), id: \.self) { label in
                Text(label == model.library.preselectedDifficulty(of: session) ? "\(label) (from points)" : label)
                    .tag(label)
            }
        }
    }

    private var chosenDifficulty: Binding<String> {
        Binding(get: { difficulty ?? "" },
                set: { label in
                    let preselected = model.library.preselectedDifficulty(of: session)
                    model.changeOrgPlaySession(session.id) { $0.difficulty = label == preselected ? "" : label }
                })
    }

    @ViewBuilder
    private var fightsList: some View {
        let fights = model.library.fights(of: session)
        if !fights.isEmpty {
            Section("Fights") {
                ForEach(fights.inProgress) { fight in
                    LabeledContent("\(fight.name) · round \(max(fight.round, 1))") {
                        Button("Resume") { model.resumeCombat(fight.id) }
                    }
                }
                ForEach(fights.finished) { fight in
                    LabeledContent(fight.name, value: "over")
                }
            }
        }
    }
}
