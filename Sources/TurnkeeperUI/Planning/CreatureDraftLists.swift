import Bestiary
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Strikes in the custom creature form.
struct StrikesSection: View {
    @Binding var strikes: [StrikeDraft]
    @PageSkin private var skin

    /// A plain `Section`, its rows on the face numbered by hand: swiping keeps the form's own.
    var body: some View {
        let count = strikes.count + 1
        Section {
            ForEach(Array($strikes.enumerated()), id: \.element.id) { index, $strike in
                VStack(alignment: .leading) {
                    HStack {
                        Picker("Kind", selection: $strike.isRanged) {
                            Text("Melee").tag(false)
                            Text("Ranged").tag(true)
                        }
                        .labelsHidden()
                        .fixedSize()
                        DraftField(title: "Weapon", text: $strike.name, prompt: "jaws", skin: skin)
                        NumberRow(title: "Attack", value: $strike.attackBonus, signed: true)
                    }
                    DraftField(title: "Traits", text: $strike.traits, prompt: "agile, finesse, range increment 30 feet",
                               skin: skin)
                    DraftField(title: "Damage", text: $strike.damage, prompt: "2d8+11 bludgeoning plus 1d6 fire",
                               skin: skin)
                    DraftField(title: "Effects", text: $strike.effects, prompt: "Grab", skin: skin)
                }
                .paintedAccent(font: .system)
                .paintedRow(index, of: count, in: "strikes")
            }
            .onDelete { strikes.remove(atOffsets: $0) }
            Button("Add Strike", systemImage: "plus") { strikes.append(StrikeDraft()) }
                .paintedButton()
                .paintedRow(strikes.count, of: count, in: "strikes")
        } header: {
            Text("Strikes").paintedSectionHeader()
        }
    }
}

/// Spellcasting entries in the custom creature form; each entry's spells are typed as one printed line.
struct SpellcastingSection: View {
    @Binding var entries: [SpellcastingDraft]
    @PageSkin private var skin

    /// A plain `Section`, its rows on the face numbered by hand: swiping keeps the form's own.
    var body: some View {
        let count = entries.count + 1
        Section {
            ForEach(Array($entries.enumerated()), id: \.element.id) { index, $entry in
                VStack(alignment: .leading) {
                    DraftField(title: "Entry", text: $entry.name, prompt: "Divine Innate Spells", skin: skin)
                    HStack {
                        NumberRow(title: "DC", value: $entry.difficultyClass)
                        NumberRow(title: "Attack", value: $entry.attack, signed: true)
                    }
                    TextField("Spells", text: $entry.ranks,
                              prompt: Text("4th dispel magic; Cantrips (2nd) light, shield").paintedPrompt(on: skin),
                              axis: .vertical)
                        .lineLimit(1...4)
                        .paintedFormField("Spells")
                }
                .paintedRow(index, of: count, in: "spellcasting")
            }
            .onDelete { entries.remove(atOffsets: $0) }
            Button("Add Spellcasting", systemImage: "plus") { entries.append(SpellcastingDraft()) }
                .paintedButton()
                .paintedRow(entries.count, of: count, in: "spellcasting")
        } header: {
            Text("Spellcasting").paintedSectionHeader()
        }
    }
}

/// Abilities in the custom creature form. Text recognizes "DC 22 basic Reflex", "2d6 fire" and ◆ symbols.
struct AbilitiesSection: View {
    @Binding var abilities: [AbilityDraft]
    @PageSkin private var skin

    /// A plain `Section`, its rows on the face numbered by hand: swiping keeps the form's own.
    var body: some View {
        let count = abilities.count + 1
        Section {
            ForEach(Array($abilities.enumerated()), id: \.element.id) { index, $ability in
                VStack(alignment: .leading) {
                    HStack {
                        TextField("Name", text: $ability.name, prompt: Text("Breath Weapon").paintedPrompt(on: skin))
                            .titleEntry()
                            .paintedFormField("Name")
                        Picker("Actions", selection: $ability.cost) {
                            ForEach(Self.costs, id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    HStack {
                        Picker("Placed", selection: $ability.section) {
                            Text("Top").tag(AbilitySection.interaction)
                            Text("Defenses").tag(AbilitySection.defensive)
                            Text("Offense").tag(AbilitySection.offensive)
                        }
                        .fixedSize()
                        DraftField(title: "Frequency", text: $ability.frequency, prompt: "1/day", skin: skin)
                    }
                    DraftField(title: "Traits", text: $ability.traits, prompt: "arcane, fire", skin: skin)
                    TextField("Text", text: $ability.text,
                              prompt: Text("**Trigger** … **Effect** … DC 22 basic Reflex").paintedPrompt(on: skin),
                              axis: .vertical)
                        .lineLimit(2...10)
                        .paintedFormField("Text")
                }
                .paintedAccent(font: .system)
                .paintedRow(index, of: count, in: "abilities")
            }
            .onDelete { abilities.remove(atOffsets: $0) }
            Button("Add Ability", systemImage: "plus") { abilities.append(AbilityDraft()) }
                .paintedButton()
                .paintedRow(abilities.count, of: count, in: "abilities")
        } header: {
            Text("Abilities").paintedSectionHeader()
        } footer: {
            Text("**bold** and *italic* work. DCs such as \"DC 22 basic Reflex\" and damage such as \"2d6 fire\" "
                 + "adjust with templates and conditions.")
                .paintedSectionFooter()
        }
    }

    private static let costs: [(ActionCost, String)] = [
        (.none, "—"), (.one, "◆"), (.two, "◆◆"), (.three, "◆◆◆"), (.free, "◇ free"), (.reaction, "⤾ reaction")
    ]
}

/// A one-line field of a list's row, with its example as the prompt in the well's ink when painted.
private struct DraftField: View {
    let title: String
    @Binding var text: String
    let prompt: String
    /// The section's `@PageSkin`.
    let skin: Skin?

    var body: some View {
        TextField(title, text: $text, prompt: Text(prompt).paintedPrompt(on: skin)).paintedFormField(title)
    }
}
