import CharacterImport
import TurnkeeperKit
import SwiftUI

/// Who's here? (R14.12): the event's regulars first, then people seen lately, then everyone else, with a search.
/// A tap seats a person on their last character; New player makes one from a name, a character and a level. Two ways
/// to bring in an iconic pregen, kept apart (R14.27): Play an Iconic… gives a person an iconic as their character,
/// reported like any seat; Add a Table Buddy… seats an extra iconic someone at the table plays, for no one's credit.
struct WhosHereSheet: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var newPlayer = NewPlayer(name: "", characterName: "")
    @State private var isPickingTableBuddy = false
    @State private var iconicFor: IconicChoice?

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
            TableBuddyPicker(choices: pregenChoices) { await model.seatTableBuddy($0, in: sessionID) }
        }
        .sheet(item: $iconicFor) { choice in
            IconicPicker(choice: choice, choices: pregenChoices, sessionID: sessionID) {
                if choice.isNewPlayer { newPlayer = NewPlayer(name: "", characterName: "") }
            }
        }
    }

    private var session: OrgPlaySession? { model.orgPlaySession(sessionID) }

    private var pregenChoices: [PregenCatalog.Character] { session.map(model.tableBuddyChoices(for:)) ?? [] }

    @ViewBuilder
    private func group(_ title: String, _ players: [OrgPlayPlayer]) -> some View {
        if !players.isEmpty {
            Section(title) {
                ForEach(players) { player in
                    HStack {
                        Button { seat(player) } label: {
                            LabeledContent(player.displayName, value: lastCharacterText(of: player))
                        }
                        moreMenu(for: player)
                    }
                    // Two buttons in one row of a form: without this a tap anywhere on the row presses both.
                    .buttonStyle(.borderless)
                    .contextMenu { personActions(player) }
                }
            }
        }
    }

    /// The visible way to a person's other choices; a tap on the row still seats them on their last character.
    private func moreMenu(for player: OrgPlayPlayer) -> some View {
        Menu { personActions(player) } label: {
            Image(systemName: "ellipsis.circle").imageScale(.large)
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("whosHereMore.\(player.displayName)")
    }

    /// Seat on any of the person's characters, or Play an Iconic….
    @ViewBuilder
    private func personActions(_ player: OrgPlayPlayer) -> some View {
        ForEach(player.characters) { character in
            Button("Seat on \(character.name) · level \(character.level)") { seat(player, on: character) }
        }
        if !pregenChoices.isEmpty {
            Button("Play an Iconic…", systemImage: "person.crop.square") { playIconic(player) }
        }
    }

    private var newPlayerSection: some View {
        Section {
            TextField("Player name", text: $newPlayer.name)
                .fieldLabel("Player name")
            TextField("Character name", text: $newPlayer.characterName)
                .fieldLabel("Character name")
            Stepper("Level \(newPlayerLevel)", value: newPlayerLevelBinding, in: 1...20)
            Button("Seat New Player", systemImage: "person.badge.plus", action: seatNewPlayer)
                .accessibilityIdentifier("seatNewPlayer")
                .disabled(newPlayerName.isEmpty || newPlayer.characterName.trimmingCharacters(in: .whitespaces).isEmpty)
            if !pregenChoices.isEmpty {
                Button("Play an Iconic…", systemImage: "person.crop.square") {
                    iconicFor = IconicChoice(player: OrgPlayPlayer(name: newPlayerName), level: newPlayerLevel,
                                             isNewPlayer: true)
                }
                .accessibilityIdentifier("newPlayerPlaysIconic")
                .disabled(newPlayerName.isEmpty)
            }
        } header: {
            Text("New player")
        } footer: {
            if !pregenChoices.isEmpty {
                Text("Someone playing an iconic as their character: type their name and choose Play an Iconic…, or "
                     + "a person's … below. They're reported like anyone.")
            }
        }
    }

    /// Add a Table Buddy, at the level the Guide gives for who's seated; none for adventures it adds no pregens to.
    @ViewBuilder
    private var tableBuddySection: some View {
        if let session, !pregenChoices.isEmpty {
            Section {
                if let level = model.library.tableBuddyLevel(for: session) {
                    Button("Add a Table Buddy…", systemImage: "person.2.badge.plus") { isPickingTableBuddy = true }
                        .accessibilityIdentifier("addTableBuddy")
                    Text("An extra iconic someone at the table plays when there aren't enough players: level \(level) "
                         + "by the Guide, not reported.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("The Guide adds no Table Buddies to adventures for level 7 and up.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Table Buddy")
            }
        }
    }

    private var newPlayerName: String { newPlayer.name.trimmingCharacters(in: .whitespacesAndNewlines) }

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
        guard let session else { return }
        seat(player, on: model.library.lastCharacter(of: player)
            ?? OrgPlayCharacter(name: player.displayName, level: model.library.startingLevel(for: session)))
    }

    private func seat(_ player: OrgPlayPlayer, on character: OrgPlayCharacter) {
        guard var session else { return }
        model.library.seat(Seating(player: player, character: character, level: character.level), in: &session)
    }

    /// Picks an iconic for a person in People, starting at their last character's level.
    private func playIconic(_ player: OrgPlayPlayer) {
        let level = model.library.lastCharacter(of: player)?.level
            ?? session.map(model.library.startingLevel(for:)) ?? 1
        iconicFor = IconicChoice(player: player, level: level, isNewPlayer: false)
    }

    private func seatNewPlayer() {
        guard var session else { return }
        model.library.seat(newPlayer, in: &session)
        newPlayer = NewPlayer(name: "", characterName: "")
    }
}

/// A person about to be given an iconic as their character, and the level to start the picker on.
private struct IconicChoice: Identifiable {
    let id = UUID()
    var player: OrgPlayPlayer
    var level: Int
    var isNewPlayer: Bool
}

/// Play an Iconic: the level the person plays at, then the iconic, which seats them on it (R14.27.3).
private struct IconicPicker: View {
    let choice: IconicChoice
    let choices: [PregenCatalog.Character]
    let sessionID: UUID
    let seated: () -> Void
    @Environment(AppModel.self) private var model
    @State private var level: Int

    init(choice: IconicChoice, choices: [PregenCatalog.Character], sessionID: UUID, seated: @escaping () -> Void) {
        self.choice = choice
        self.choices = choices
        self.sessionID = sessionID
        self.seated = seated
        _level = State(initialValue: choice.level)
    }

    var body: some View {
        TableBuddyPicker(choices: choices, title: "\(choice.player.displayName) Plays", level: $level) { key in
            await model.seat(IconicSeating(player: choice.player, pregenKey: key, level: level), in: sessionID)
            seated()
        }
    }
}
