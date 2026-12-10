import TurnkeeperKit
import SwiftUI

/// Who's here? (R14.12): the event's regulars first, then people seen lately, then everyone else, with a search.
/// A tap seats a person on their last character; New player makes one from a name, a character and a level.
struct WhosHereSheet: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var newPlayer = NewPlayer(name: "", characterName: "")

    var body: some View {
        NavigationStack {
            Form {
                newPlayerSection
                if let session {
                    let choices = model.library.whosHereChoices(campaignID: session.campaignID, search: search)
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
                    .disabled(isSeated(player))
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
                .disabled(newPlayer.name.trimmingCharacters(in: .whitespaces).isEmpty
                          || newPlayer.characterName.trimmingCharacters(in: .whitespaces).isEmpty)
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

    private func isSeated(_ player: OrgPlayPlayer) -> Bool {
        session?.seats.contains { $0.playerID == player.id } ?? false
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
