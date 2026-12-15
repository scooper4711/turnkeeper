import Bestiary
import PaizoReporting
import SwiftUI
import TurnkeeperKit

/// Where the lookup of a row's numbers on paizo.com stands, under the numbers (R14.30): a small spinner while it
/// runs, a quiet note where it couldn't ("Not looked up: offline"), a warning for a character paizo.com doesn't
/// know or knows as another game's, and paizo.com's name where it isn't the one in Turnkeeper. None of it blocks
/// anything, and there is nothing to show for numbers never looked up, or looked up and in order.
struct CharacterLookupLine: View {
    let numbers: CharacterNumbers?
    /// The game the character should be of: the session's, or the one its number tells; nil when neither is known.
    let game: Game?
    /// The character's name in Turnkeeper, which paizo.com's is held against.
    let name: String
    @Environment(AppModel.self) private var model

    var body: some View {
        if let numbers, let state = model.characterLookups.state(of: numbers) {
            let warning = state.warning(for: numbers, expecting: game)
            let otherName = state.otherName(than: name)
            if state.isLooking || state.note != nil || warning != nil || otherName != nil {
                VStack(alignment: .leading, spacing: 2) {
                    progress(state)
                    if let warning {
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .paintedWarning()
                            .foregroundStyle(.orange)
                    }
                    if let otherName { Text(otherName).quiet() }
                }
                .font(.caption)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("characterLookup")
            }
        }
    }

    /// The spinner while the lookup runs, with why it is being tried again; the note alone once it has stopped.
    @ViewBuilder
    private func progress(_ state: CharacterLookupState) -> some View {
        if state.isLooking || state.note != nil {
            HStack(spacing: 6) {
                if state.isLooking {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Looking up on paizo.com")
                }
                if let note = state.note { Text(note).quiet() }
            }
        }
    }
}

extension View {
    /// Looks a row's numbers up on paizo.com as they are typed (R14.30.1): by themselves once both are complete,
    /// after a pause in typing, in the background. `fill` gets the character paizo.com knows, to take its name and
    /// faction where none is entered; nothing else is touched, and nothing waits for the lookup.
    func looksUpCharacter(_ numbers: CharacterNumbers?, row: AnyHashable,
                          fill: @escaping (PaizoCharacter) -> Void) -> some View {
        modifier(CharacterLookupTrigger(numbers: numbers, row: row, fill: fill))
    }
}

private struct CharacterLookupTrigger: ViewModifier {
    let numbers: CharacterNumbers?
    let row: AnyHashable
    let fill: (PaizoCharacter) -> Void
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content
            .onChange(of: numbers) { model.characterLookups.typed(numbers, in: row) }
            .onChange(of: model.characterLookups.state(of: numbers)?.found) { _, found in
                if let found { fill(found) }
            }
    }
}
