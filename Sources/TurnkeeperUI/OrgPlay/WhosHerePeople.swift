import PaintedSkins
import Bestiary
import TurnkeeperKit
import SwiftUI

/// The people to seat in Who's here? (R14.12): a search, New player, Add a Table Buddy, then the event's regulars,
/// the people seen lately and everyone else. A tap seats a person on their last character of the session's game;
/// their … menu seats them on another, a new one or an iconic. A person already seated stays listed, marked.
struct WhosHerePeople: View {
    let session: OrgPlaySession
    @Binding var state: WhosHereState
    /// Whether to show a search field of its own, beside the table; one list searches from the navigation bar.
    let hasSearchField: Bool
    @Environment(AppModel.self) private var model
    @PageSkin private var skin

    var body: some View {
        if hasSearchField { searchField }
        // While the GM searches, the people found come right under the search.
        if state.isSearching {
            groups
            WhosHereNewPlayer(session: session, state: $state)
            tableBuddySection
        } else {
            WhosHereNewPlayer(session: session, state: $state)
            tableBuddySection
            groups
        }
    }

    private var game: Game { model.library.game(of: session) }

    private var hasPregens: Bool { !model.tableBuddyChoices(for: session).isEmpty }

    private var searchField: some View {
        PaintedSection {
            HStack {
                Image(systemName: "magnifyingglass").quiet()
                TextField("Search", text: $state.search,
                          prompt: Text("Search player or character").paintedPrompt(on: skin))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("whosHereSearch")
                if !state.search.isEmpty {
                    Button("Clear Search", systemImage: "xmark.circle.fill") { state.search = "" }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .quiet()
                }
            }
        }
    }

    @ViewBuilder
    private var groups: some View {
        let choices = model.library.whosHereChoices(in: session, search: state.search)
        group("At this event", choices.atThisEvent)
        group("Seen lately", choices.seenRecently)
        group("Everyone else", choices.everyoneElse)
        if state.isSearching && choices.all.isEmpty {
            PaintedSection { Text("No one in People matches the search.").quiet() }
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ players: [OrgPlayPlayer]) -> some View {
        if !players.isEmpty {
            PaintedSection {
                ForEach(players) { player in
                    if let seat = session.seat(of: player.id) {
                        seatedRow(player, in: seat)
                    } else {
                        offeredRow(player)
                    }
                }
            } header: {
                Text(title)
            } footer: {
                EmptyView()
            }
        }
    }

    /// A person to seat: a tap seats them, and the … menu has their other choices.
    private func offeredRow(_ player: OrgPlayPlayer) -> some View {
        HStack {
            Button { seat(player) } label: {
                LabeledContent {
                    Text(offerText(for: player)).paintedValue()
                } label: {
                    Text(title(of: player)).paintedLabel { $0 }
                }
            }
            .accessibilityIdentifier("whosHerePerson.\(player.identifierName)")
            Menu { personActions(player) } label: {
                Image(systemName: "ellipsis.circle").imageScale(.large)
            }
            .paintedAccent()
            .accessibilityLabel("More")
            .accessibilityIdentifier("whosHereMore.\(player.identifierName)")
        }
        // Two buttons in one row of a form: without this a tap anywhere on the row presses both.
        .buttonStyle(.borderless)
        .contextMenu { personActions(player) }
    }

    /// A person already at the table: dimmed, with a checkmark. A tap seats no one again; it points out their seat.
    private func seatedRow(_ player: OrgPlayPlayer, in seat: Seat) -> some View {
        Button { pointOut(seat) } label: {
            HStack {
                Image(systemName: "checkmark")
                Text(player.displayName)
                Spacer()
                Text("\(seat.characterName) · level \(seat.level) · seated")
            }
            .quiet()
            // The whole row answers a tap, not just its texts.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(player.displayName), \(seat.characterName), level \(seat.level), seated")
        .accessibilityIdentifier("whosHerePerson.\(player.identifierName)")
    }

    /// Seat on any of the person's characters for the session's game, on a new one, or Play an Iconic….
    @ViewBuilder
    private func personActions(_ player: OrgPlayPlayer) -> some View {
        ForEach(player.characters(in: game)) { character in
            Button("Seat on \(character.name) · level \(character.level)") { seat(player, on: character) }
        }
        Button("New Character…", systemImage: "plus") { askForNewCharacter(of: player) }
        if hasPregens {
            Button("Play an Iconic…", systemImage: "person.crop.square") { playIconic(player) }
        }
    }

    /// Add a Table Buddy, at the level the scenario's scheme gives for who's seated, saying what gives it (#324);
    /// none for adventures the Guide adds no pregens to, saying so.
    @ViewBuilder
    private var tableBuddySection: some View {
        if hasPregens {
            let ruling = model.library.tableBuddyRuling(for: session)
            PaintedSection {
                if ruling.level != nil {
                    Button("Add a Table Buddy…", systemImage: "person.2.badge.plus") {
                        state.isPickingTableBuddy = true
                    }
                    .accessibilityIdentifier("addTableBuddy")
                    .paintedButton()
                    Text(ruling.whosHereNote)
                        .font(.caption).quiet()
                        .accessibilityIdentifier("tableBuddyNote")
                } else {
                    Text(ruling.whosHereNote)
                        .quiet()
                        .accessibilityIdentifier("tableBuddyNote")
                }
            } header: {
                Text("Table Buddy")
            } footer: {
                EmptyView()
            }
        }
    }

    /// The person's name. One without a name is told by the character offered beside it; with none to offer for
    /// this game, by their own character (R14.13.5).
    private func title(of player: OrgPlayPlayer) -> String {
        model.library.lastCharacter(of: player, in: game) == nil ? player.distinctName : player.displayName
    }

    /// The character a tap seats the person on, or what a tap asks for when they have none for this game.
    private func offerText(for player: OrgPlayPlayer) -> String {
        guard let character = model.library.lastCharacter(of: player, in: game) else { return "New character…" }
        return "\(character.name) · level \(character.level)"
    }

    /// Seats a person on their last character of the session's game; one without any is asked for a new one.
    private func seat(_ player: OrgPlayPlayer) {
        guard let character = model.library.lastCharacter(of: player, in: game) else {
            return askForNewCharacter(of: player)
        }
        seat(player, on: character)
    }

    private func seat(_ player: OrgPlayPlayer, on character: OrgPlayCharacter) {
        let seating = Seating(player: player, character: character, level: character.level)
        state.remember(model.seating(in: session.id) { model.library.seat(seating, in: &$0) })
    }

    /// A new character starts at the scenario's lowest level, as a new player's does (R14.12.2).
    private func askForNewCharacter(of player: OrgPlayPlayer) {
        state.prompts.newCharacter = NewCharacterPrompt(playerName: player.distinctName) { name in
            seat(player, on: OrgPlayCharacter(name: name, level: model.library.startingLevel(for: session)))
        }
    }

    /// Picks an iconic for a person in People, starting at the level of their last character of this game.
    private func playIconic(_ player: OrgPlayPlayer) {
        let level = model.library.lastCharacter(of: player, in: game)?.level
            ?? model.library.startingLevel(for: session)
        state.prompts.iconic = IconicChoice(player: player, level: level) { iconic in
            state.remember(await model.seating(in: session.id) { await model.seat(iconic, in: session.id) })
        }
    }

    /// Scrolls the table to a seat and marks it for a moment.
    private func pointOut(_ seat: Seat) {
        withAnimation { state.flashedSeatID = seat.id }
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard state.flashedSeatID == seat.id else { return }
            withAnimation { state.flashedSeatID = nil }
        }
    }
}

private extension OrgPlayPlayer {
    /// What a person's rows are identified by, for UI tests: the name, else their first character's, since
    /// "Unnamed player" is no one's own and the Org Play ID beside it may not be typed yet.
    var identifierName: String { isNamed ? name : characters.first?.name ?? "" }
}
