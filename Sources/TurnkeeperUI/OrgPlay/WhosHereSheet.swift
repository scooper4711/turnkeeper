import TurnkeeperKit
import SwiftUI

/// Who's here? (R14.12): the event's regulars first, then people seen lately, then everyone else, with a search.
/// A tap seats a person on their last character; New player makes one from a name, a character and a level; Add a
/// Table Buddy seats an iconic pregen at the Guide's level (R14.26).
struct WhosHereSheet: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var newPlayer = NewPlayer(name: "", characterName: "")
    @State private var isPickingTableBuddy = false

    var body: some View {
        NavigationStack {
            Form {
                newPlayerSection
                tableBuddySection
                if let session {
                    let choices = model.library.whosHereChoices(in: session, search: search)
                    group("At this event", choices.atThisEvent)
                    group("Seen lately", choices.seenRecently)
                    group("Everyone else", choices.everyoneElse)
                }
            }
            .formStyle(.grouped)
            .searchable(text: $search, prompt: "Player or character")
            .navigationTitle("Who's here?")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .sheetFrame(minWidth: 420, minHeight: 520)
        .sheet(isPresented: $isPickingTableBuddy) {
            TableBuddyPicker(choices: session.map(model.tableBuddyChoices(for:)) ?? []) {
                await model.seatTableBuddy($0, in: sessionID)
            }
        }
    }

    private var session: OrgPlaySession? { model.orgPlaySession(sessionID) }

    @ViewBuilder
    private func group(_ title: String, _ players: [OrgPlayPlayer]) -> some View {
        if !players.isEmpty {
            Section(title) {
                ForEach(players) { player in
                    Button { seat(player) } label: {
                        LabeledContent(player.displayName, value: lastCharacterText(of: player))
                    }
                }
            }
        }
    }

    private var newPlayerSection: some View {
        Section("New player") {
            TextField("Player name", text: $newPlayer.name)
            TextField("Character name", text: $newPlayer.characterName)
            Stepper("Level \(newPlayerLevel)", value: newPlayerLevelBinding, in: 1...20)
            Button("Seat New Player", systemImage: "person.badge.plus", action: seatNewPlayer)
                .accessibilityIdentifier("seatNewPlayer")
                .disabled(newPlayer.name.trimmingCharacters(in: .whitespaces).isEmpty
                          || newPlayer.characterName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    /// Add a Table Buddy, at the level the Guide gives for who's seated; none for adventures it adds no pregens to.
    @ViewBuilder
    private var tableBuddySection: some View {
        if let session, !model.tableBuddyChoices(for: session).isEmpty {
            Section {
                if let level = model.library.tableBuddyLevel(for: session) {
                    Button("Add a Table Buddy…", systemImage: "person.2.badge.plus") { isPickingTableBuddy = true }
                        .accessibilityIdentifier("addTableBuddy")
                    Text("An iconic pregen fills out a small table. For who's seated the Guide puts it at level "
                         + "\(level). It isn't reported, and it counts for challenge points.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("The Guide adds no pregens to adventures for level 7 and up.").foregroundStyle(.secondary)
                }
            } header: {
                Text("Table Buddy")
            }
        }
    }

    private var newPlayerLevel: Int {
        newPlayer.level ?? session.map(model.library.startingLevel(for:)) ?? 1
    }

    private var newPlayerLevelBinding: Binding<Int> {
        Binding(get: { newPlayerLevel }, set: { newPlayer.level = $0 })
    }

    private func lastCharacterText(of player: OrgPlayPlayer) -> String {
        guard let character = model.library.lastCharacter(of: player) else { return "" }
        return "\(character.name) · level \(character.level)"
    }

    /// Seats a person on their last character, or on a new one named after them when they have none.
    private func seat(_ player: OrgPlayPlayer) {
        guard var session else { return }
        let character = model.library.lastCharacter(of: player)
            ?? OrgPlayCharacter(name: player.displayName, level: model.library.startingLevel(for: session))
        model.library.seat(Seating(player: player, character: character, level: character.level), in: &session)
    }

    private func seatNewPlayer() {
        guard var session else { return }
        model.library.seat(newPlayer, in: &session)
        newPlayer = NewPlayer(name: "", characterName: "")
    }
}
