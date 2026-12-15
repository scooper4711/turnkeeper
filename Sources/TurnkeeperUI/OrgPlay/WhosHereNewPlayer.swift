import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// New player in Who's here? (R14.12.2): a name, a character and a level, and the Org Play ID and character number
/// when the GM has them at hand, as on the paper form. Play an Iconic… seats the new person on an iconic instead.
struct WhosHereNewPlayer: View {
    let session: OrgPlaySession
    @Binding var state: WhosHereState
    @Environment(AppModel.self) private var model
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField("Player name", text: $state.newPlayer.name,
                      prompt: Text("Player name").paintedPrompt(on: skin))
                .fieldLabel("Player name")
            TextField("Character name", text: $state.newPlayer.characterName,
                      prompt: Text("Character name").paintedPrompt(on: skin))
                .fieldLabel("Character name")
            levelAndNumbers
                // The numbers are looked up once both are typed (R14.30): a hit names the character and its faction
                // where none is typed. Seating never waits for it.
                .looksUpCharacter(state.newPlayer.numbers, row: "newPlayer") { state.newPlayer.fill(from: $0) }
            CharacterLookupLine(numbers: state.newPlayer.numbers, game: model.library.game(of: session),
                                name: state.newPlayer.characterName)
            Button("Seat New Player", systemImage: "person.badge.plus", action: seat)
                .accessibilityIdentifier("seatNewPlayer")
                .disabled(!state.newPlayer.isComplete)
                .paintedButton()
            if hasPregens {
                Button("Play an Iconic…", systemImage: "person.crop.square", action: playIconic)
                    .accessibilityIdentifier("newPlayerPlaysIconic")
                    .disabled(name.isEmpty)
                    .paintedButton()
            }
        } header: {
            Text("New player")
        } footer: {
            if hasPregens {
                Text("Someone playing an iconic as their character: type their name and choose Play an Iconic…, or "
                     + "a person's … below. They're reported like anyone.")
            }
        }
    }

    /// The level as a menu, and the two numbers, which can wait: empty ones are typed on the seat or at the report.
    private var levelAndNumbers: some View {
        HStack(spacing: 12) {
            LevelMenu(level: levelBinding)
                .accessibilityIdentifier("newPlayerLevel")
            DigitsField(prompt: "Org Play #", limit: SocietyNumber.organizedPlayIDLength,
                        value: $state.newPlayer.societyID)
                .accessibilityIdentifier("newPlayerSocietyID")
                .paintedField()
            DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                        value: $state.newPlayer.characterNumber)
                .accessibilityIdentifier("newPlayerCharacterNumber")
                .paintedField()
        }
        // A menu in a row of a form: without this a tap anywhere on the row opens it.
        .buttonStyle(.borderless)
    }

    private var hasPregens: Bool { !model.tableBuddyChoices(for: session).isEmpty }

    private var name: String { state.newPlayer.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var level: Int { state.newPlayer.level ?? model.library.startingLevel(for: session) }

    private var levelBinding: Binding<Int> {
        Binding(get: { level }, set: { state.newPlayer.level = $0 })
    }

    private func seat() {
        let newPlayer = state.newPlayer
        state.remember(model.seating(in: session.id) { model.library.seat(newPlayer, in: &$0) })
        state.newPlayer = NewPlayer(name: "", characterName: "")
    }

    /// Picks the iconic the new person plays. Their Org Play ID is theirs from the start; a character number typed
    /// here goes on the seat and stays there: it is the character the play is credited to (R14.27.4).
    private func playIconic() {
        let typed = state.newPlayer
        let player = OrgPlayPlayer(name: name, societyID: typed.societyID)
        state.prompts.iconic = IconicChoice(player: player, level: level) { iconic in
            // No one sat down, as when the iconic's sheet is gone: what was typed stays, to try again.
            guard let seating = await model.seating(in: session.id, after: {
                await model.seat(iconic, in: session.id)
            }) else { return }
            state.remember(seating)
            model.changeOrgPlaySession(session.id) { session in
                guard !typed.characterNumber.isEmpty,
                      let index = session.seats.firstIndex(where: { $0.id == seating.seat.id }) else { return }
                session.seats[index].characterNumber = typed.characterNumber
            }
            state.newPlayer = NewPlayer(name: "", characterName: "")
        }
    }
}
