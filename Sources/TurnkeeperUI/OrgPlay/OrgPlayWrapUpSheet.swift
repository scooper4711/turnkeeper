import TurnkeeperKit
import SwiftUI

/// Wrap Up Session (R14.7): the A to D boxes, the table's reputation and bonus faction goal in Pathfinder Society,
/// the treasure bundles, and each seat's Slow track, Replay, Died, Infamy and XP. Done keeps them and wraps it up.
struct OrgPlayWrapUpSheet: View {
    let isPathfinder: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var session: OrgPlaySession

    init(session: OrgPlaySession, isPathfinder: Bool) {
        self.isPathfinder = isPathfinder
        _session = State(initialValue: session)
    }

    var body: some View {
        NavigationStack {
            Form {
                outcomeSection
                ForEach($session.seats) { $seat in
                    Section(seat.characterName) { OrgPlaySeatOutcome(seat: $seat) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Wrap Up Session")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: wrapUp) }
            }
        }
        .sheetFrame(minWidth: 440, minHeight: 560)
    }

    private var outcomeSection: some View {
        Section("Outcome") {
            HStack {
                ForEach(ReportFlags.all, id: \.self) { letter in
                    Toggle(letter, isOn: $session.outcome.flags[letter])
                }
            }
            if isPathfinder {
                Picker("Reputation", selection: $session.outcome.tableReputation) {
                    ForEach(ReportDraft.reputationChoices, id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Bonus faction goal met", isOn: $session.outcome.metBonusFactionGoal)
            }
            Stepper("Treasure bundles: \(session.outcome.treasureBundles ?? 0)",
                    value: optionalCount($session.outcome.treasureBundles), in: 0...10)
        }
    }

    private func wrapUp() {
        model.changeOrgPlaySession(session.id) { stored in
            stored.outcome = session.outcome
            for seat in session.seats {
                guard let index = stored.seats.firstIndex(where: { $0.id == seat.id }) else { continue }
                stored.seats[index] = seat
            }
        }
        model.library.wrapUp(orgPlaySession: session.id)
        dismiss()
    }
}

/// One seat's Slow track, Replay, Died, Infamy and XP.
private struct OrgPlaySeatOutcome: View {
    @Binding var seat: Seat

    var body: some View {
        Toggle("Slow track", isOn: $seat.isSlowTrack)
        Toggle("Replay", isOn: $seat.usesReplay)
        Toggle("Died", isOn: $seat.died)
        Toggle("Infamy", isOn: $seat.gainedInfamy)
        Stepper("XP: \(seat.experience ?? defaultExperience)",
                value: optionalCount($seat.experience, default: defaultExperience), in: 0...12)
    }

    private var defaultExperience: Int { seat.isSlowTrack ? 2 : 4 }
}

/// A count that is nil until it is first changed, shown as `default` until then.
private func optionalCount(_ value: Binding<Int?>, default fallback: Int = 0) -> Binding<Int> {
    Binding(get: { value.wrappedValue ?? fallback }, set: { value.wrappedValue = $0 })
}
