import Bestiary
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A person's own characters on their page (R14.13.6): one Characters section, in it a heading for each of
/// "Pathfinder", "Starfinder" and "No number yet (either game)", which a character's number tells (R14.3.2), and
/// Add Character last, for either game. The iconics a person played aren't here: each was for one session, and
/// shows with it under Sessions.
struct PersonCharactersSection: View {
    @Binding var draft: PersonDraft
    var focus: FocusState<PersonField?>.Binding
    /// A character the GM asked to remove, for the page to confirm.
    @Binding var removing: CharacterDraft?
    /// Saves what was edited, as after a menu's pick, which is whole at once.
    let save: () -> Void

    var body: some View {
        PaintedSection("Characters") {
            ForEach(draft.characterGroups) { group in
                GameHeading(title: group.kind.title)
                ForEach(group.characters) { character in
                    PersonCharacterRow(character: binding(to: character), kind: group.kind, focus: focus,
                                       edits: edits(of: character), numbers: numbers(of: character))
                        .looksUpCharacter(numbers(of: character), row: character.id) { fill(character.id, from: $0) }
                }
            }
            Button("Add Character", systemImage: "plus", action: add)
                .accessibilityIdentifier("addCharacter")
                .paintedButton()
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        let games = "Pathfinder or Starfinder: the character number tells which."
        return draft.details.characters.isEmpty ? "No characters yet. \(games)" : games
    }

    /// What a character's row can do besides typing: the name its identifiers use, saving and removing.
    private func edits(of character: CharacterDraft) -> PersonCharacterRow.Edits {
        PersonCharacterRow.Edits(savedName: draft.savedName(of: character.id), save: save) {
            remove(character)
        }
    }

    /// The numbers paizo.com knows a character by, once both are typed: the person's Org Play ID and its own.
    private func numbers(of character: CharacterDraft) -> CharacterNumbers? {
        CharacterNumbers(societyID: draft.details.societyID, characterNumber: character.characterNumber)
    }

    /// Takes the name and faction paizo.com has for a character's numbers where none is entered (R14.30.2), and
    /// saves them like a menu's pick: a new character is the person's once it has a name.
    private func fill(_ characterID: UUID, from found: PaizoCharacter) {
        guard let index = draft.details.characters.firstIndex(where: { $0.id == characterID }),
              draft.details.characters[index].fill(from: found) else { return }
        save()
    }

    /// The character in the draft, by ID: its place changes when another is added or removed.
    private func binding(to character: CharacterDraft) -> Binding<CharacterDraft> {
        Binding {
            draft.details.characters.first { $0.id == character.id } ?? character
        } set: { changed in
            guard let index = draft.details.characters.firstIndex(where: { $0.id == character.id }) else { return }
            draft.details.characters[index] = changed
        }
    }

    /// Adds a character to fill in, with the keyboard in its number, which tells its game. One added before and
    /// still empty is used again, so tapping twice doesn't leave an empty row.
    private func add() {
        let empty = draft.details.characters.first {
            draft.isNew($0.id) && $0.name.isEmpty && $0.characterNumber.isEmpty
        }
        let id = empty?.id ?? draft.addCharacter()
        // After this update, when the row is there to take the keyboard.
        Task { @MainActor in focus.wrappedValue = .characterNumber(id) }
    }

    /// A character added here and not saved yet just goes; one the person has is confirmed first (R14.13.3),
    /// under the name it is stored with, not one half typed.
    private func remove(_ character: CharacterDraft) {
        if draft.isNew(character.id) {
            draft.dropNewCharacter(character.id)
        } else {
            var stored = character
            stored.name = draft.savedName(of: character.id)
            removing = stored
        }
    }
}

/// A game's heading among the characters, smaller than the section's.
private struct GameHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .skinInk(.accent) { $0.foregroundStyle(.secondary) }
            .accessibilityAddTraits(.isHeader)
    }
}

/// One character: its number first, which tells its game, then its name, level and, unless it is Starfinder's,
/// faction (R14.3.3). In one line where the page is wide enough for it, else with the number and name above the
/// rest, as on an iPhone.
private struct PersonCharacterRow: View {
    /// What the row asks of the page.
    struct Edits {
        /// The character's name as stored, for the identifiers: it doesn't change while a new one is typed.
        let savedName: String
        let save: () -> Void
        let remove: () -> Void
    }

    @Binding var character: CharacterDraft
    let kind: CharacterGroupKind
    var focus: FocusState<PersonField?>.Binding
    let edits: Edits
    /// The numbers paizo.com knows the character by, once both are typed.
    let numbers: CharacterNumbers?
    @PageSkin private var skin

    var body: some View {
        // The lookup's line comes and goes under the fields, which stay where they are: a row that changed its
        // layout while the GM types would take the keyboard away.
        VStack(alignment: .leading, spacing: 4) {
            layout
            // Held against the game the number being typed tells (R14.30.3).
            CharacterLookupLine(numbers: numbers, game: OrgPlayCharacter.game(ofNumber: character.characterNumber),
                                name: character.name)
        }
        // Several controls in one row of a form: without this a tap anywhere on the row presses them all.
        .buttonStyle(.borderless)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(character.summary(in: kind))
        .contextMenu { Button(removeTitle, systemImage: "trash", role: .destructive, action: edits.remove) }
        // No destructive role: SwiftUI takes such a swipe's row out at once, before the GM has confirmed.
        .swipeActions { Button("Remove…", systemImage: "trash", action: edits.remove).tint(.red) }
    }

    private var layout: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { numberField; nameField; levelMenu; factionMenu; removeButton }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) { numberField; nameField; removeButton }
                HStack(spacing: 12) { levelMenu; factionMenu; Spacer() }
            }
        }
    }

    /// As wide as the row leaves it. Its ideal width is fixed, so that the line it is on doesn't depend on how
    /// long the name is: a row that changed its layout while the GM types would take the keyboard away.
    private var nameField: some View {
        TextField("Character name", text: $character.name, prompt: Text("Character name").paintedPrompt(on: skin))
            .labelsHidden()
            .nameEntry()
            .frame(minWidth: 140, idealWidth: 140, maxWidth: .infinity)
            .focused(focus, equals: .characterName(character.id))
            .accessibilityIdentifier("personCharacterName.\(edits.savedName)")
            .paintedField()
    }

    private var numberField: some View {
        DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: $character.characterNumber)
            .frame(width: 64)
            .monospacedDigit()
            .focused(focus, equals: .characterNumber(character.id))
            .accessibilityIdentifier("personCharacterNumber.\(edits.savedName)")
            .paintedField()
    }

    private var levelMenu: some View {
        LevelMenu(level: picked(\.level))
            .accessibilityIdentifier("personLevel.\(edits.savedName)")
    }

    @ViewBuilder
    private var factionMenu: some View {
        if kind.takesFaction {
            FactionMenu(faction: picked(\.faction), game: kind.game)
                .accessibilityIdentifier("personFaction.\(edits.savedName)")
        }
    }

    private var removeButton: some View {
        Button(removeTitle, systemImage: "minus.circle", role: .destructive, action: edits.remove)
            .labelStyle(.iconOnly)
            .paintedDanger()
    }

    private var removeTitle: String {
        "Remove \(edits.savedName.isEmpty ? "Character" : edits.savedName)…"
    }

    /// A menu's value, saved as soon as it is picked: unlike typed text it is never half done.
    private func picked<Value>(_ value: WritableKeyPath<CharacterDraft, Value>) -> Binding<Value> {
        Binding {
            character[keyPath: value]
        } set: { picked in
            character[keyPath: value] = picked
            edits.save()
        }
    }
}

/// A character's faction as a pop-up menu (R14.3.3): "No faction" and the Pathfinder Society's, with the stored one
/// when it isn't among them, so nothing is lost. Built as `LevelMenu` is, so it lines up with the text around it.
/// VoiceOver and UI tests find it as "Faction" with the faction as its value; the choices are the factions' names.
struct FactionMenu: View {
    static let none = "No faction"

    @Binding var faction: String
    /// The character's game; nil when its number doesn't tell yet.
    let game: Game?

    var body: some View {
        Menu {
            Picker("Faction", selection: $faction) {
                Text(Self.none).tag("")
                ForEach(SocietyFactions.offered(for: game, keeping: faction), id: \.self) { Text($0).tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text(title)
                MenuChevron()
            }
        }
        .paintedMenu()
        .fixedSize()
        .accessibilityLabel("Faction")
        .accessibilityValue(title)
    }

    private var title: String { faction.isEmpty ? Self.none : faction }
}

extension View {
    /// Asks before removing one of a person's characters (R14.13.3); `then` removes it.
    func asksBeforeRemovingCharacter(_ character: Binding<CharacterDraft?>,
                                     then remove: @escaping (CharacterDraft) -> Void) -> some View {
        modifier(RemoveCharacterDialog(character: character, remove: remove))
    }
}

private struct RemoveCharacterDialog: ViewModifier {
    @Binding var character: CharacterDraft?
    let remove: (CharacterDraft) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Remove this character?", isPresented: isAsking, titleVisibility: .visible,
                                   presenting: character) { character in
            Button("Remove \(character.name)", role: .destructive) { remove(character) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The sessions it played keep their seats.")
        }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { character != nil }, set: { isShown in if !isShown { character = nil } })
    }
}
