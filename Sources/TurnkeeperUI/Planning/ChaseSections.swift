import TurnkeeperKit
import SwiftUI

/// What a chase plan sets beyond its obstacles: who chases whom, where the other side starts, what ends it, the
/// Chase Points and the rounds.
struct ChaseSections: View {
    let editing: PlanEditing

    private var settings: ChaseSettings { editing.plan.chaseSettings }

    var body: some View {
        chaseSection
        pointsSection
        RoundsSection(editing: editing)
    }

    private var chaseSection: some View {
        Section {
            Picker("Style", selection: editing.binding { $0.chaseSettings.style } set: { $0.setChaseStyle($1) }) {
                ForEach(ChaseSettings.Style.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if settings.style != .beatTheClock {
                LabeledTextField(title: "The other side", prompt: settings.style.opponentTitle,
                                 asksFirst: editing.isBeingRun, text: setting(\.opponentName))
                AdjacentStepper(label: settings.startTitle, value: setting(\.opponentStart), range: -10...20)
                    .accessibilityIdentifier("chaseStart")
                Toggle("A lead ends it", isOn: editing.binding { $0.chaseSettings.escapeLead > 0 } set: { plan, isOn in
                    plan.chase = plan.chaseSettings
                    plan.chase?.escapeLead = isOn ? 3 : 0
                })
                if settings.escapeLead > 0 {
                    AdjacentStepper(label: "Ends at a lead of \(settings.escapeLead)", value: setting(\.escapeLead),
                                    range: 1...10)
                }
            }
            if let warning = editing.plan.chaseStartWarning {
                Label(warning, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        } header: {
            Text("Chase")
        } footer: {
            Text(settings.style.explanation)
        }
    }

    private var pointsSection: some View {
        Section {
            Toggle("The players at the table", isOn: setting(\.pointsMatchTable))
            if !settings.pointsMatchTable {
                Menu {
                    ForEach(1...8, id: \.self) { points in
                        Button("\(points)") { editing.change { $0.setChasePoints(points) } }
                    }
                } label: {
                    Text("Set Every Obstacle To…").fillingRow()
                }
                .disabled(editing.plan.targets.isEmpty)
            }
        } header: {
            Text("Chase Points")
        } footer: {
            Text(settings.pointsMatchTable
                 ? "Every obstacle needs as many Chase Points as there are players at the table when you run it."
                 : "GM Core: usually the number of players minus 1 or 2, at least 1. Each obstacle can have its own.")
        }
    }

    /// A chase setting's control, which gives the plan its settings when it had none.
    private func setting<Value>(_ path: WritableKeyPath<ChaseSettings, Value>) -> Binding<Value> {
        editing.binding { $0.chaseSettings[keyPath: path] } set: { plan, value in
            plan.chase = plan.chaseSettings
            plan.chase?[keyPath: path] = value
        }
    }
}

extension ChaseSettings.Style {
    var title: String {
        switch self {
        case .chaseDown: "Chase Down"
        case .runAway: "Run Away"
        case .beatTheClock: "Beat the Clock"
        }
    }

    var explanation: String {
        switch self {
        case .chaseDown: "The party pursues. The quarry moves on at the start of each round."
        case .runAway: "The party is pursued. The pursuers move on at the end of each round."
        case .beatTheClock: "The party races the round limit."
        }
    }
}
