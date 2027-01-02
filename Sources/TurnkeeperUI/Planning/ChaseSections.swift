import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// What a chase plan sets beyond its obstacles: who chases whom, where the other side starts, what ends it, the
/// Chase Points and the rounds.
struct ChaseSections: View {
    let editing: PlanEditing

    private var settings: ChaseSettings { editing.plan.chaseSettings }

    var body: some View {
        chaseSection
        ChasePointsSection(editing: editing)
        RoundsSection(editing: editing)
    }

    private var chaseSection: some View {
        PaintedSection("Chase") {
            Picker("Style", selection: style) {
                ForEach(ChaseSettings.Style.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .paintedMenuPicker("Style", selection: style, options: ChaseSettings.Style.allCases.map {
                PaintedOption(value: $0, title: $0.title)
            })
            // Right under the choice it explains.
            Text(settings.style.explanation).font(.callout).quiet()
                .accessibilityIdentifier("chaseStyleExplanation")
            if settings.style != .beatTheClock {
                LabeledTextField(title: "The other side", prompt: settings.style.opponentTitle,
                                 asksFirst: editing.isBeingRun, text: setting(\.opponentName))
                AdjacentStepper(label: settings.startTitle, value: setting(\.opponentStart), range: -10...20)
                    .accessibilityIdentifier("chaseStart")
                PaintedToggle("A lead ends it", isOn: leadEndsIt)
                if settings.escapeLead > 0 {
                    AdjacentStepper(label: "Ends at a lead of \(settings.escapeLead)", value: setting(\.escapeLead),
                                    range: 1...10)
                }
            }
            if let warning = editing.plan.chaseStartWarning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .paintedWarning()
                    .foregroundStyle(.orange)
            }
        }
    }

    private var leadEndsIt: Binding<Bool> {
        editing.binding { $0.chaseSettings.escapeLead > 0 } set: { plan, isOn in
            plan.chase = plan.chaseSettings
            plan.chase?.escapeLead = isOn ? 3 : 0
        }
    }

    private var style: Binding<ChaseSettings.Style> {
        editing.binding { $0.chaseSettings.style } set: { $0.setChaseStyle($1) }
    }

    /// A chase setting's control, which gives the plan its settings when it had none.
    private func setting<Value>(_ path: WritableKeyPath<ChaseSettings, Value>) -> Binding<Value> {
        editing.binding { $0.chaseSettings[keyPath: path] } set: { plan, value in
            plan.chase = plan.chaseSettings
            plan.chase?[keyPath: path] = value
        }
    }
}

/// Every obstacle's Chase Points at once, with an Undo for that until the next time.
private struct ChasePointsSection: View {
    let editing: PlanEditing
    @State private var lastSet: LastSet?

    /// What the last Set Every Obstacle replaced.
    private struct LastSet {
        let previous: [ChasePointsOfObstacle]
        let points: ChasePoints
    }

    var body: some View {
        PaintedSection {
            Menu {
                Section("Players at the table") { choices(ChasePoints.tableChoices) }
                Section("A number") { choices(ChasePoints.fixedChoices) }
            } label: {
                PaintedMenuTitle("Set Every Obstacle To…")
            }
            .paintedMenu()
            .disabled(editing.plan.targets.isEmpty)
            if let lastSet, editing.plan.hasObstacle(with: lastSet.points) {
                HStack {
                    Text("Every obstacle: \(lastSet.points.title)").quiet()
                    Spacer()
                    Button("Undo", systemImage: "arrow.uturn.backward") { undo(lastSet) }
                        .accessibilityIdentifier("chasePoints.undo")
                        .paintedButton()
                }
            }
        } header: {
            Text("Chase Points")
        } footer: {
            Text("“Party” is the players at the table when you run it. GM Core: usually half the obstacles need "
                + "Party − 1 and half Party − 2, at least 1. Each obstacle can have its own.")
        }
    }

    private func choices(_ points: [ChasePoints]) -> some View {
        ForEach(points, id: \.self) { choice in
            Button(choice.title) { set(choice) }
        }
    }

    private func set(_ points: ChasePoints) {
        let previous = editing.plan.chasePointsByObstacle
        editing.change { $0.setChasePoints(points) }
        lastSet = LastSet(previous: previous, points: points)
    }

    private func undo(_ last: LastSet) {
        editing.change { $0.restoreChasePoints(last.previous, replacing: last.points) }
        lastSet = nil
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
        case .chaseDown: "The party pursues. The quarry moves at the start of each round."
        case .runAway: "The party is pursued. The pursuers move at the end of each round."
        case .beatTheClock: "The party races the round limit."
        }
    }
}
