import FightRules
import TurnkeeperKit
import SwiftUI

// The rows that edit one of a plan's totals. A total is found by its role: a plan not yet saved gets new IDs each
// time it is read.

/// What the points are called.
struct TrackNameField: View {
    let editing: PlanEditing
    let role: TrackRole

    var body: some View {
        LabeledTextField(title: "Points' name", prompt: "Victory Points", asksFirst: editing.isBeingRun,
                         text: editing.binding { $0.track(role)?.name ?? "" } set: { plan, name in
                             plan.editTrack(role) { $0.name = name }
                         })
        .titleEntry()
    }
}

/// A text field whose title stays beside it once something is typed, which an iPad's form doesn't do by itself.
struct LabeledTextField: View {
    let title: String
    let prompt: String
    let asksFirst: Bool
    @Binding var text: String

    var body: some View {
        LabeledContent {
            PlanTextField(title: title, prompt: prompt, axis: .horizontal, asksFirst: asksFirst, text: $text)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                // A field with a prompt is named by its prompt, and a row with a view for its label doesn't hand
                // the field its text as `LabeledContent(title)` does: so the name is given here, in both skins.
                .accessibilityLabel(title)
                .paintedField()
        } label: {
            Text(title).paintedLabel()
        }
    }
}

/// The total at which a track ends.
struct EndPointStepper: View {
    let editing: PlanEditing
    let track: PointTrack

    var body: some View {
        let role = track.role
        let end = track.endPoint ?? 1
        AdjacentStepper(label: "\(track.name) end point: \(end)",
                        value: editing.binding { $0.track(role)?.endPoint ?? end } set: { plan, value in
            plan.editTrack(role) { $0.endPoint = value }
        }, range: 1...200)
    }
}

/// A track's thresholds, each with its points and what happens there.
struct ThresholdRows: View {
    let editing: PlanEditing
    let role: TrackRole

    var body: some View {
        ForEach(editing.plan.track(role)?.thresholds ?? []) { threshold in
            row(threshold)
        }
        Button("Add Threshold", systemImage: "plus") {
            editing.change { $0.editTrack(role) { $0.addThreshold() } }
        }
        .paintedButton()
    }

    private func row(_ threshold: Threshold) -> some View {
        // The note goes under the points, where it has the row's width on a phone too.
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                AdjacentStepper(label: "At \(threshold.points)", value: field(threshold, \.points), range: 1...200)
                Spacer()
                Button("Remove Threshold", systemImage: "minus.circle") { remove(threshold.id) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .paintedDanger()
            }
            PlanTextField(title: "What happens", prompt: "What happens", axis: .vertical,
                          asksFirst: editing.isBeingRun, text: field(threshold, \.note))
                .labelsHidden()
                .leadingMultiline()
                .paintedField()
        }
        .deleteCommand { remove(threshold.id) }
    }

    private func field<Value>(_ threshold: Threshold,
                              _ path: WritableKeyPath<Threshold, Value>) -> Binding<Value> {
        editing.binding { plan in
            let current = plan.track(role)?.thresholds.first { $0.id == threshold.id }
            return (current ?? threshold)[keyPath: path]
        } set: { plan, value in
            plan.editTrack(role) { track in
                guard let index = track.thresholds.firstIndex(where: { $0.id == threshold.id }) else { return }
                track.thresholds[index][keyPath: path] = value
            }
        }
    }

    private func remove(_ id: UUID) {
        editing.change { $0.editTrack(role) { $0.thresholds.removeAll { $0.id == id } } }
    }
}
