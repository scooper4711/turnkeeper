import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Picks any two people to merge (R14.13.2) and asks only what they disagree on: whose name, Org Play ID and
/// notes, and the name of a character number both have under two names. Then asks before merging them.
struct MergePeopleForm: View {
    /// Called with the merge and the ID of the person removed.
    let merged: (PeopleMerge, UUID) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var choices: PeopleMergeChoices?
    @State private var confirming: PeopleMergeChoices?

    /// `first` and `second` are the people the form starts on: the one whose page it was opened from, or a
    /// suggestion's two.
    init(first: UUID? = nil, second: UUID? = nil, merged: @escaping (PeopleMerge, UUID) -> Void) {
        self.merged = merged
        _firstID = State(initialValue: first)
        _secondID = State(initialValue: second)
    }

    var body: some View {
        Form {
            PaintedSection {
                personPicker("Person", selection: $firstID)
                personPicker("Same person as", selection: $secondID)
            } footer: {
                if let choices, !choices.hasConflicts {
                    Text("Nothing conflicts: their characters, sessions and events are combined.")
                }
            }
            if let binding = Binding($choices), binding.wrappedValue.hasConflicts {
                MergeConflictsSection(choices: binding)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Merge Two People")
        .onAppear(perform: pickChoices)
        .onChange(of: [firstID, secondID]) { pickChoices() }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
            ToolbarItem(placement: .confirmationAction) {
                Button("Merge…") { confirming = choices }.paintedButton(.primary).disabled(choices == nil)
            }
        }
        // After the toolbar, for its plates, and before the confirmation, which stays the system's (R11.7).
        .paintedSheet()
        .asksBeforeMerging($confirming, then: merged)
    }

    private var people: [OrgPlayPlayer] { model.library.activeOrgPlayPlayers }

    /// Starts the choices anew for the two people picked, or none while they aren't two.
    private func pickChoices() {
        guard firstID != secondID,
              let first = people.first(where: { $0.id == firstID }),
              let second = people.first(where: { $0.id == secondID }) else {
            choices = nil
            return
        }
        choices = PeopleMergeChoices(first, second)
    }

    private func personPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(selection: selection) {
            Text("None").tag(UUID?.none)
            ForEach(people) { player in
                Text(player.listingText).tag(UUID?.some(player.id))
            }
        } label: {
            Text(title).paintedLabel()
        }
        .paintedAccentControl()
    }
}

/// "Keep whose?": a menu for each thing the two people disagree on, each offering both values.
private struct MergeConflictsSection: View {
    @Binding var choices: PeopleMergeChoices

    var body: some View {
        PaintedSection("They differ: keep whose?") {
            if choices.namesConflict {
                sidePicker("Name", $choices.name, choices.first.name, choices.second.name)
            }
            if choices.societyIDsConflict {
                sidePicker("Org Play ID", $choices.societyID, choices.first.societyID, choices.second.societyID)
            }
            if choices.notesConflict { notesPicker }
            ForEach(choices.characterConflicts) { conflict in
                sidePicker("Character \(conflict.number)", characterName(conflict.number),
                           conflict.firstName, conflict.secondName)
            }
        } footer: {
            Text("Everything else is combined: both's characters, sessions and events.")
        }
    }

    private func sidePicker(_ title: String, _ side: Binding<PeopleMergeChoices.Side>,
                            _ first: String, _ second: String) -> some View {
        Picker(selection: side) {
            Text(first).tag(PeopleMergeChoices.Side.first)
            Text(second).tag(PeopleMergeChoices.Side.second)
        } label: {
            Text(title).paintedLabel()
        }
        .paintedAccentControl()
    }

    private var notesPicker: some View {
        Picker(selection: $choices.notes) {
            Text("Both").tag(PeopleMergeChoices.Notes.both)
            Text(choices.first.notes).lineLimit(1).tag(PeopleMergeChoices.Notes.first)
            Text(choices.second.notes).lineLimit(1).tag(PeopleMergeChoices.Notes.second)
        } label: {
            Text("Notes").paintedLabel()
        }
        .paintedAccentControl()
    }

    private func characterName(_ number: String) -> Binding<PeopleMergeChoices.Side> {
        Binding {
            choices.characterNames[number] ?? .first
        } set: { side in
            choices.characterNames[number] = side
        }
    }
}
