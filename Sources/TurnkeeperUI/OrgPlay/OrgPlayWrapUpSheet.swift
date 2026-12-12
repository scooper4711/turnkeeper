import TurnkeeperKit
import SwiftUI

/// Wrap Up Session (R14.7): the A to D boxes, the table's reputation, bonus faction goal and treasure bundles in
/// Pathfinder Society, and each seat's Slow track, Replay, Died, Infamy and XP. Done keeps them and wraps it up.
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
                // A Table Buddy plays for no one's credit, so it has no outcome to record (R14.27).
                ForEach($session.seats) { $seat in
                    if !seat.isTableBuddy {
                        Section(seat.characterName) { OrgPlaySeatOutcome(seat: $seat) }
                    }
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
                // Starfinder Society doesn't use treasure bundles, and no report to Paizo reads them.
                Stepper("Treasure bundles: \(session.outcome.shownTreasureBundles)",
                        value: shown($session.outcome.treasureBundles, as: session.outcome.shownTreasureBundles),
                        in: 0...10)
            }
        }
    }

    /// Keeps what the sheet shows, entered or not, and wraps the session up.
    private func wrapUp() {
        let session = session.fillingShownOutcome()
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
        Stepper("XP: \(seat.shownExperience)", value: shown($seat.experience, as: seat.shownExperience), in: 0...12)
    }
}

/// A count that is nil until it is first changed, shown as `shownValue` until then.
private func shown(_ value: Binding<Int?>, as shownValue: Int) -> Binding<Int> {
    Binding(get: { value.wrappedValue ?? shownValue }, set: { value.wrappedValue = $0 })
}
