import CharacterImport
import TurnkeeperKit
import SwiftUI

/// What a seat's row or a person's row asks its page to show. A row can't show it itself: a sheet or an alert on a
/// form's row closes when the row is made again, as it is whenever the session changes.
struct SeatPrompts {
    var newCharacter: NewCharacterPrompt?
    var iconic: IconicChoice?
}

/// New Character…: asks for the character's name, for a person about to sit down or a seat changing character.
struct NewCharacterPrompt: Identifiable {
    let id = UUID()
    /// Whose character it is, for the prompt's message.
    let playerName: String
    /// Takes the name, trimmed and never empty.
    let add: @MainActor (String) -> Void
}

/// A person about to be given an iconic as their character, the level the picker starts on, and what the pick does:
/// seat them, or change the character in the seat they have.
struct IconicChoice: Identifiable {
    let id = UUID()
    let player: OrgPlayPlayer
    let level: Int
    let pick: @MainActor (IconicSeating) async -> Void
}

extension View {
    /// Shows what the seat rows and people rows inside this view ask for: the name of a new character, and the
    /// iconic picker with the pregens for the session's game.
    func showsSeatPrompts(_ prompts: Binding<SeatPrompts>, pregens: [PregenCatalog.Character]) -> some View {
        modifier(SeatPromptsModifier(prompts: prompts, pregens: pregens))
    }
}

private struct SeatPromptsModifier: ViewModifier {
    @Binding var prompts: SeatPrompts
    let pregens: [PregenCatalog.Character]
    @State private var characterName = ""

    func body(content: Content) -> some View {
        content
            .alert("New Character", isPresented: isAskingName, presenting: prompts.newCharacter) { prompt in
                TextField("Character name", text: $characterName)
                    .accessibilityIdentifier("newCharacterName")
                Button("Add") { add(to: prompt) }
                Button("Cancel", role: .cancel) {}
            } message: { prompt in
                Text("A new character for \(prompt.playerName).")
            }
            .onChange(of: prompts.newCharacter?.id) { characterName = "" }
            .sheet(item: $prompts.iconic) { choice in
                IconicPicker(choice: choice, choices: pregens)
            }
    }

    private var isAskingName: Binding<Bool> {
        Binding(get: { prompts.newCharacter != nil },
                set: { isAsking in
                    if !isAsking { prompts.newCharacter = nil }
                })
    }

    /// Adds the character unless its name was left empty, which adds nothing.
    private func add(to prompt: NewCharacterPrompt) {
        let name = characterName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        prompt.add(name)
    }
}

/// Play an Iconic: the level the person plays at, then the iconic (R14.27.3).
private struct IconicPicker: View {
    let choice: IconicChoice
    let choices: [PregenCatalog.Character]
    @State private var level: Int

    init(choice: IconicChoice, choices: [PregenCatalog.Character]) {
        self.choice = choice
        self.choices = choices
        _level = State(initialValue: choice.level)
    }

    var body: some View {
        TableBuddyPicker(choices: choices, title: "\(choice.player.displayName) Plays", level: $level) { key in
            await choice.pick(IconicSeating(player: choice.player, pregenKey: key, level: level))
        }
    }
}
