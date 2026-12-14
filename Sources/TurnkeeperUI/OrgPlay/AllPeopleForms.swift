import PaintedSkins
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
            AddPersonFields(person: $person)
        }
        .formStyle(.grouped)
        .navigationTitle("Add Person")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: add).paintedButton(.primary).disabled(!person.isComplete)
            }
        }
        // After the toolbar, so that its buttons are on the skin's plates (R11.7).
        .paintedSheet()
    }

    private func add() {
        guard let player = model.library.addPerson(person) else { return }
        added(player)
    }
}

/// Add Person's fields: the person, then their first character. A view of its own, inside the painted form, for the
/// prompts' skin.
private struct AddPersonFields: View {
    @Binding var person: NewPerson
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField("Name", text: $person.name, prompt: Text("Name").paintedPrompt(on: skin))
                .accessibilityIdentifier("newPersonName")
                .nameEntry()
                .fieldLabel("Name")
            LabeledContent {
                DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                            value: $person.societyID)
                    .accessibilityIdentifier("newPersonSocietyID")
                    .paintedField()
            } label: {
                Text("Org Play ID").paintedLabel()
            }
            // Flat has no prompt of its own here: iOS shows the title in its gray, which a well makes too faint.
            TextField("Notes", text: $person.notes, prompt: skin.map { Text("Notes").paintedPrompt(on: $0) },
                      axis: .vertical)
                .lineLimit(2...5)
                .fieldLabel("Notes", stacked: true)
        }
        PaintedSection("First character") {
            TextField("Character name", text: $person.characterName,
                      prompt: Text("Character name").paintedPrompt(on: skin))
                .accessibilityIdentifier("newPersonCharacter")
                .nameEntry()
                .fieldLabel("Character")
            LabeledContent {
                DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                            value: $person.characterNumber)
                    .accessibilityIdentifier("newPersonCharacterNumber")
                    .paintedField()
            } label: {
                Text("Character number").paintedLabel()
            }
            levelRow
        } footer: {
            Text("Optional. More characters are added on the person's page.")
        }
    }

    /// Flat, the level menu is the row; painted, the row is labeled Level, with the level's number box at its end.
    @ViewBuilder private var levelRow: some View {
        if skin == nil {
            LevelMenuRow(level: $person.characterLevel)
                .accessibilityIdentifier("newPersonLevel")
        } else {
            LabeledContent {
                LevelMenu(level: $person.characterLevel)
                    .accessibilityIdentifier("newPersonLevel")
            } label: {
                Text("Level").paintedLabel()
            }
        }
    }
}

extension View {
    /// A form of People as a sheet of its own: in a navigation stack, for its title and buttons. The form paints
    /// itself (`paintedSheet()`); what it doesn't paint stays Flat.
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
