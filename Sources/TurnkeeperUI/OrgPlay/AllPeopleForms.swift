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

/// Picks any two people to merge (R14.13.2), showing which one is kept, and asks before merging them.
struct MergePeopleForm: View {
    /// Called with the merge and the ID of the person removed.
    let merged: (PeopleMerge, UUID) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var confirming: PeoplePair?

    /// `first` is the person the form starts on, as the one whose page it was opened from.
    init(first: UUID? = nil, merged: @escaping (PeopleMerge, UUID) -> Void) {
        self.merged = merged
        _firstID = State(initialValue: first)
    }

    var body: some View {
        Form {
            personPicker("Person", selection: $firstID)
            personPicker("Same person as", selection: $secondID)
            if let pair {
                Text("\(pair.kept.keep.distinctName) is kept; \(pair.kept.other.distinctName) is merged into them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Merge Two People")
        .asksBeforeMerging($confirming, then: merged)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Merge…") { confirming = pair }.disabled(pair == nil)
            }
        }
    }

    private var people: [OrgPlayPlayer] { model.library.activeOrgPlayPlayers }

    private var pair: PeoplePair? {
        guard firstID != secondID,
              let first = people.first(where: { $0.id == firstID }),
              let second = people.first(where: { $0.id == secondID }) else { return nil }
        return PeoplePair(first, second)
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

/// Two people about to be merged.
struct PeoplePair: Hashable {
    var first: OrgPlayPlayer
    var second: OrgPlayPlayer

    init(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) {
        self.first = first
        self.second = second
    }

    /// The other's Org Play ID when both have one and they differ: the one kept keeps theirs, and this is dropped.
    var droppedSocietyID: String? {
        let (keep, other) = kept
        let differ = !keep.societyID.isEmpty && !other.societyID.isEmpty && keep.societyID != other.societyID
        return differ ? other.societyID : nil
    }

    /// The one a merge keeps and the one it deletes.
    var kept: (keep: OrgPlayPlayer, other: OrgPlayPlayer) {
        OrgPlayPlayer.keeps(first, over: second) ? (first, second) : (second, first)
    }
}

extension View {
    /// A form of People as a sheet of its own: in a navigation stack, for its title and buttons, and unpainted.
    func peopleSheet() -> some View {
        NavigationStack { self }
            .sheetFrame(minWidth: 360, minHeight: 420)
            .unpaintedSheet()
    }

    /// Asks before merging two people, naming the one kept; `then` gets the merge and the ID of the one removed.
    func asksBeforeMerging(_ pair: Binding<PeoplePair?>,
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
    @Binding var pair: PeoplePair?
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

    private func message(for pair: PeoplePair) -> String {
        let (keep, other) = (pair.kept.keep.distinctName, pair.kept.other.distinctName)
        var message = "\(keep) is kept, with \(other)'s characters and notes. Their sessions move to \(keep)."
        if let dropped = pair.droppedSocietyID {
            message += " \(keep) keeps their own Org Play ID; \(other)'s \(dropped) is dropped."
        }
        return message
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { pair != nil }, set: { isShown in if !isShown { pair = nil } })
    }

    private func merge(_ pair: PeoplePair) {
        let removed = pair.kept.other.id
        if let merge = model.library.merge(pair.first.id, pair.second.id) { merged(merge, removed) }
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
