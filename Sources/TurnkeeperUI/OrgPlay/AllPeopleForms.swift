import TurnkeeperKit
import SwiftUI

/// Adds a person ahead of their first session (R14.13.4): a name, an Org Play ID and notes, and optionally their
/// first character.
struct AddPersonForm: View {
    /// Called with the person added.
    let added: (OrgPlayPlayer) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var person = NewPerson()

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $person.name)
                    .accessibilityIdentifier("newPersonName")
                    .nameEntry()
                    .fieldLabel("Name")
                LabeledContent("Org Play ID") {
                    DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                                value: $person.societyID)
                        .accessibilityIdentifier("newPersonSocietyID")
                }
                TextField("Notes", text: $person.notes, axis: .vertical)
                    .lineLimit(2...5)
                    .fieldLabel("Notes", stacked: true)
            }
            Section {
                TextField("Character name", text: $person.characterName)
                    .accessibilityIdentifier("newPersonCharacter")
                    .nameEntry()
                    .fieldLabel("Character")
                LabeledContent("Character number") {
                    DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                                value: $person.characterNumber)
                        .accessibilityIdentifier("newPersonCharacterNumber")
                }
                LevelMenuRow(level: $person.characterLevel)
                    .accessibilityIdentifier("newPersonLevel")
            } header: {
                Text("First character")
            } footer: {
                Text("Optional. More characters are added on the person's page.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Add Person")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: add).disabled(!person.isComplete)
            }
        }
    }

    private func add() {
        guard let player = model.library.addPerson(person) else { return }
        added(player)
    }
}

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
            Section {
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
        .asksBeforeMerging($confirming, then: merged)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Merge…") { confirming = choices }.disabled(choices == nil)
            }
        }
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
        Picker(title, selection: selection) {
            Text("None").tag(UUID?.none)
            ForEach(people) { player in
                Text(player.listingText).tag(UUID?.some(player.id))
            }
        }
    }
}

/// "Keep whose?": a menu for each thing the two people disagree on, each offering both values.
private struct MergeConflictsSection: View {
    @Binding var choices: PeopleMergeChoices

    var body: some View {
        Section {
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
        } header: {
            Text("They differ: keep whose?")
        } footer: {
            Text("Everything else is combined: both's characters, sessions and events.")
        }
    }

    private func sidePicker(_ title: String, _ side: Binding<PeopleMergeChoices.Side>,
                            _ first: String, _ second: String) -> some View {
        Picker(title, selection: side) {
            Text(first).tag(PeopleMergeChoices.Side.first)
            Text(second).tag(PeopleMergeChoices.Side.second)
        }
    }

    private var notesPicker: some View {
        Picker("Notes", selection: $choices.notes) {
            Text("Both").tag(PeopleMergeChoices.Notes.both)
            Text(choices.first.notes).lineLimit(1).tag(PeopleMergeChoices.Notes.first)
            Text(choices.second.notes).lineLimit(1).tag(PeopleMergeChoices.Notes.second)
        }
    }

    private func characterName(_ number: String) -> Binding<PeopleMergeChoices.Side> {
        Binding {
            choices.characterNames[number] ?? .first
        } set: { side in
            choices.characterNames[number] = side
        }
    }
}

extension View {
    /// A form of People as a sheet of its own: in a navigation stack, for its title and buttons, and unpainted.
    func peopleSheet() -> some View {
        NavigationStack { self }
            .sheetFrame(minWidth: 360, minHeight: 420)
            .unpaintedSheet()
    }

    /// Asks before merging two people, saying what they become; `then` gets the merge and the ID of the one
    /// removed.
    func asksBeforeMerging(_ pair: Binding<PeopleMergeChoices?>,
                           then merged: @escaping (PeopleMerge, UUID) -> Void) -> some View {
        modifier(MergePeopleDialog(pair: pair, merged: merged))
    }

    /// Asks before deleting a person; `then` gets their ID once deleted.
    func asksBeforeDeletingPerson(_ player: Binding<OrgPlayPlayer?>,
                                  then deleted: @escaping (UUID) -> Void) -> some View {
        modifier(DeletePersonDialog(player: player, deleted: deleted))
    }
}

private struct MergePeopleDialog: ViewModifier {
    @Binding var pair: PeopleMergeChoices?
    let merged: (PeopleMerge, UUID) -> Void
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.confirmationDialog("Merge these two people?", isPresented: isAsking,
                                   titleVisibility: .visible, presenting: pair) { pair in
            Button("Merge People") { merge(pair) }
            Button("Cancel", role: .cancel) {}
        } message: { pair in
            Text(message(for: pair))
        }
    }

    private func message(for choices: PeopleMergeChoices) -> String {
        let merged = [choices.mergedName, choices.mergedSocietyID].filter { !$0.isEmpty }.joined(separator: " · ")
        var message = "\(choices.first.listingText) and \(choices.second.listingText) become one person"
        message += merged.isEmpty ? "" : ", \(merged)"
        message += ", with both's characters, sessions and events."
        if let dropped = choices.droppedSocietyID { message += " The Org Play ID \(dropped) is dropped." }
        return message
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { pair != nil }, set: { isShown in if !isShown { pair = nil } })
    }

    private func merge(_ choices: PeopleMergeChoices) {
        guard let merge = model.library.merge(choices) else { return }
        let removed = merge.player.id == choices.first.id ? choices.second.id : choices.first.id
        merged(merge, removed)
    }
}

private struct DeletePersonDialog: ViewModifier {
    @Binding var player: OrgPlayPlayer?
    let deleted: (UUID) -> Void
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.confirmationDialog("Delete this person?", isPresented: isAsking,
                                   titleVisibility: .visible, presenting: player) { player in
            Button("Delete \(player.distinctName)", role: .destructive) {
                model.library.deleteOrgPlayPlayer(player.id)
                deleted(player.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Their characters and notes are deleted. Sessions they played keep their seats.")
        }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { player != nil }, set: { isShown in if !isShown { player = nil } })
    }
}
