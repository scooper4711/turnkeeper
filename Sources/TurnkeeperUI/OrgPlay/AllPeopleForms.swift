import TurnkeeperKit
import SwiftUI

/// Adds a person ahead of their first session (R14.13.4): a name, an Org Play ID and notes.
struct AddPersonForm: View {
    let done: () -> Void
    @Environment(AppModel.self) private var model
    @State private var person = NewPerson()

    var body: some View {
        Form {
            TextField("Name", text: $person.name)
                .fieldLabel("Name")
            LabeledContent("Org Play ID") {
                DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                            value: $person.societyID)
            }
            TextField("Notes", text: $person.notes, axis: .vertical)
                .lineLimit(2...5)
                .fieldLabel("Notes", stacked: true)
        }
        .formStyle(.grouped)
        .navigationTitle("Add Person")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: add).disabled(!person.isComplete)
            }
        }
    }

    private func add() {
        model.library.addPerson(person)
        done()
    }
}

/// Picks any two people to merge (R14.13.2), showing which one is kept, and asks before merging them.
struct MergePeopleForm: View {
    /// Called with the merge and the ID of the person removed.
    let merged: (PeopleMerge, UUID) -> Void
    @Environment(AppModel.self) private var model
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var confirming: PeoplePair?

    var body: some View {
        Form {
            personPicker("Person", selection: $firstID)
            personPicker("Same person as", selection: $secondID)
            if let pair {
                Text("\(pair.kept.keep.displayName) is kept; \(pair.kept.other.displayName) is merged into them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Merge Two People")
        .asksBeforeMerging($confirming, then: merged)
        .toolbar {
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
                Text(label(player)).tag(UUID?.some(player.id))
            }
        }
    }

    private func label(_ player: OrgPlayPlayer) -> String {
        player.societyID.isEmpty ? player.displayName : "\(player.displayName) · \(player.societyID)"
    }
}

extension View {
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
        let (keep, other) = (pair.kept.keep.displayName, pair.kept.other.displayName)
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
            Button("Delete \(player.displayName)", role: .destructive) {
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
