import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// What a Victory Points plan sets beyond its obstacles: the party's points, an opposition's, what each result does
/// and the rounds.
struct VictoryPointSections: View {
    let editing: PlanEditing

    var body: some View {
        pointsSection
        oppositionSection
        PaintedSection {
            ResultsGroup(editing: editing)
        }
        RoundsSection(editing: editing)
    }

    private var pointsSection: some View {
        PaintedSection("Points") {
            TrackNameField(editing: editing, role: .party)
            Picker("Counting", selection: counting) {
                ForEach(VictoryPointStyle.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .paintedLabeledChoice("Counting", counting, options: VictoryPointStyle.allCases.map {
                PaintedOption(value: $0, title: $0.title)
            })
            goalStepper
            Menu {
                ForEach(VictoryPointPreset.all) { preset in
                    Button("\(preset.title): \(preset.points)") { editing.change { $0.apply(preset) } }
                }
            } label: {
                PaintedMenuTitle("Presets")
            }
            .paintedMenu()
            ThresholdRows(editing: editing, role: .party)
        }
    }

    private var counting: Binding<VictoryPointStyle> {
        editing.binding { $0.victoryPointStyle } set: { $0.setVictoryPointStyle($1) }
    }

    private var goalStepper: some View {
        let isDiminishing = editing.plan.victoryPointStyle == .diminishing
        let title = isDiminishing ? "Starting points" : "End point"
        return AdjacentStepper(label: "\(title): \(editing.plan.victoryPointGoal)",
                               value: editing.binding { $0.victoryPointGoal } set: { $0.setVictoryPointGoal($1) },
                               range: 1...200)
            .accessibilityIdentifier("victoryPointGoal")
    }

    private var oppositionSection: some View {
        PaintedSection {
            PaintedToggle("Opposition", isOn: editing.binding { $0.track(.opposition) != nil } set: { plan, isOn in
                if isOn { plan.addOpposition() } else { plan.removeOpposition() }
            })
            if let opposition = editing.plan.track(.opposition) {
                TrackNameField(editing: editing, role: .opposition)
                EndPointStepper(editing: editing, track: opposition)
            }
        } footer: {
            Text("Another side racing the party. Set what each result gives it below.")
        }
    }
}

/// What each degree of success adds to each total.
private struct ResultsGroup: View {
    let editing: PlanEditing

    var body: some View {
        DisclosureGroup {
            ForEach(DegreeOfSuccess.allCases, id: \.self) { degree in
                stepper(degree.title, for: degree, \.party)
            }
            if let opposition = editing.plan.track(.opposition) {
                ForEach(DegreeOfSuccess.allCases, id: \.self) { degree in
                    stepper("\(opposition.name), \(degree.title)", for: degree, \.opposition)
                }
            }
        } label: {
            Text("What each result does").paintedLabel()
        }
        .paintedAccent(font: .system)
    }

    private func stepper(_ title: String, for degree: DegreeOfSuccess,
                         _ side: WritableKeyPath<PointChange, Int>) -> some View {
        let points = editing.plan.outcomes[degree][keyPath: side]
        let shown = points.formatted(.number.sign(strategy: .always(includingZero: false)))
        return AdjacentStepper(label: "\(title): \(shown)", value: editing.binding {
            $0.outcomes[degree][keyPath: side]
        } set: {
            $0.outcomes[degree][keyPath: side] = $1
        }, range: -10...10)
    }
}

/// An optional limit on the rounds, and how long each one is in the story.
struct RoundsSection: View {
    let editing: PlanEditing

    var body: some View {
        PaintedSection("Rounds") {
            PaintedToggle("Limit the rounds", isOn: editing.binding { $0.roundLimit != nil } set: { plan, isOn in
                plan.roundLimit = isOn ? 3 : nil
            })
            if let limit = editing.plan.roundLimit {
                AdjacentStepper(label: "Rounds: \(limit)",
                                value: editing.binding { $0.roundLimit ?? limit } set: { $0.roundLimit = $1 },
                                range: 1...50)
            }
            LabeledTextField(title: "Round length", prompt: "10 minutes", asksFirst: editing.isBeingRun,
                             text: editing.binding(\.roundLength))
        }
    }
}
