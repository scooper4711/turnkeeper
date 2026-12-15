import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The session's encounters (R14.21, R14.22): the scenario's grid fed with the seated table, the session's
/// difficulty highlighted and picked above it, and the fights it ran, those in progress with Resume.
struct OrgPlayFightsSection: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        PaintedSection("Encounters") {
            if let scenario = model.scenario(session.scenarioID) {
                difficultyPicker(scenario)
                ChallengePointsLine(scenario: scenario, party: table)
                ScenarioGrid(scenario: scenario, party: table, highlighted: difficulty) { encounter, label in
                    model.startFight(encounter: encounter, variantLabel: label, for: session)
                }
            } else {
                Text("This session's scenario was deleted.").quiet()
            }
        }
        fightsList
    }

    private var table: Party { model.library.table(for: session) }
    private var difficulty: String? { model.library.difficulty(of: session) }

    /// Starts on the difficulty the points pick; choosing another keeps it for later fights.
    private func difficultyPicker(_ scenario: Scenario) -> some View {
        Picker(selection: chosenDifficulty) {
            ForEach(model.shownVariantLabels(of: scenario), id: \.self) { label in
                Text(label == model.library.preselectedDifficulty(of: session) ? "\(label) (from points)" : label)
                    .tag(label)
            }
        } label: {
            Text("Difficulty").paintedLabel()
        }
        .paintedAccent()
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
            PaintedSection("Fights") {
                ForEach(fights.inProgress) { fight in
                    LabeledContent {
                        Button("Resume") { model.resumeCombat(fight.id) }.paintedButton()
                    } label: {
                        Text("\(fight.name) · round \(max(fight.round, 1))").paintedLabel()
                    }
                }
                ForEach(fights.finished) { fight in
                    LabeledContent {
                        Text("over").paintedValue()
                    } label: {
                        Text(fight.name).paintedLabel()
                    }
                    // One element, "A: … · 16–18 CP, over", as Flat's row reads: the painted styles split it.
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
