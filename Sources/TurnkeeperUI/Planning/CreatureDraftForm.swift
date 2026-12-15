import Bestiary
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The custom creature form, in stat-block order. Lists are typed the way the books print them, such as
/// "Acrobatics +5, Stealth +7" or "2d8+11 bludgeoning plus 1d6 fire".
struct CreatureDraftForm: View {
    @Binding var draft: CreatureDraft
    @PageSkin private var skin

    var body: some View {
        Form {
            basics
            if draft.isHazard { HazardDraftSection(hazard: $draft.hazard) }
            statistics
            defenses
            PaintedSection("Speed") { field("Speed", $draft.speeds, prompt: "25 feet, fly 40 feet") }
            StrikesSection(strikes: $draft.strikes)
            SpellcastingSection(entries: $draft.spellcasting)
            AbilitiesSection(abilities: $draft.abilities)
        }
        .formStyle(.grouped)
    }

    private var basics: some View {
        PaintedSection("Creature") {
            TextField("Name", text: $draft.name, prompt: skin.map { Text("Name").paintedPrompt(on: $0) })
                .nameEntry()
                .paintedFormField("Name")
            Picker("Kind", selection: $draft.isHazard) {
                Text("Creature").tag(false)
                Text("Complex hazard").tag(true)
            }
            .pickerStyle(.segmented)
            .paintedChoice($draft.isHazard, options: [PaintedOption(value: false, title: "Creature"),
                                                      PaintedOption(value: true, title: "Complex hazard")])
            NumberRow(title: "Level", value: $draft.level)
            Picker("Rarity", selection: $draft.rarity) {
                ForEach(Self.rarities) { Text($0.title).tag($0.value) }
            }
            .paintedMenuPicker("Rarity", selection: $draft.rarity, options: Self.rarities)
            Picker("Size", selection: $draft.size) {
                ForEach(Self.sizes) { Text($0.title).tag($0.value) }
            }
            .paintedMenuPicker("Size", selection: $draft.size, options: Self.sizes)
            field("Traits", $draft.traits, prompt: "goblin, humanoid")
        }
    }

    private static let rarities = ["common", "uncommon", "rare", "unique"].map {
        PaintedOption(value: $0, title: $0.capitalized)
    }
    private static let sizes = ["Tiny", "Small", "Medium", "Large", "Huge", "Gargantuan"].map {
        PaintedOption(value: $0, title: $0)
    }

    /// A one-line field with its example as the prompt, in the well's ink when painted.
    private func field(_ title: String, _ text: Binding<String>, prompt: String) -> some View {
        TextField(title, text: text, prompt: Text(prompt).paintedPrompt(on: skin)).paintedFormField(title)
    }

    @ViewBuilder
    private var statistics: some View {
        if !draft.isHazard {
            PaintedSection("Senses and statistics") {
                NumberRow(title: "Perception", value: $draft.perception, signed: true)
                field("Senses", $draft.senses, prompt: "darkvision, scent (imprecise) 30 feet")
                field("Languages", $draft.languages, prompt: "Common, Goblin")
                field("Skills", $draft.skills, prompt: "Acrobatics +5, Stealth +7")
                AttributesRow(attributes: $draft.attributes)
                field("Items", $draft.items, prompt: "dogslicer, leather armor")
            }
        }
    }

    private var defenses: some View {
        PaintedSection("Defenses") {
            NumberRow(title: "AC", value: $draft.armorClass)
            field("AC note", $draft.armorClassNote, prompt: "all-around vision")
            HStack {
                NumberRow(title: "Fort", value: $draft.fortitude, signed: true)
                NumberRow(title: "Ref", value: $draft.reflex, signed: true)
                NumberRow(title: "Will", value: $draft.will, signed: true)
            }
            field("Save note", $draft.saveNote, prompt: "+1 status to all saves vs. magic")
            NumberRow(title: "HP", value: $draft.hitPoints)
            field("HP note", $draft.hitPointNote, prompt: "regeneration 10 (deactivated by fire)")
            NumberRow(title: "Hardness", value: $draft.hardness)
            field("Immunities", $draft.immunities, prompt: "fire, paralyzed")
            field("Weaknesses", $draft.weaknesses, prompt: "cold iron 5")
            field("Resistances", $draft.resistances, prompt: "physical 5 (except silver)")
        }
    }
}

/// A labeled whole-number field, shown with a sign for modifiers. Painted, its title in the face's accent and the
/// number in a well.
struct NumberRow: View {
    let title: String
    @Binding var value: Int
    var signed = false

    var body: some View {
        LabeledContent {
            TextField(title, value: $value, format: signed ? .number.sign(strategy: .always()) : .number)
                // The row already shows the title. Hidden, it still names the field for VoiceOver.
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 80)
                #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                #endif
                .paintedField()
        } label: {
            Text(title).paintedLabel()
        }
    }
}

/// The six attribute modifiers in one row.
private struct AttributesRow: View {
    @Binding var attributes: AttributeModifiers

    var body: some View {
        HStack {
            NumberRow(title: "Str", value: $attributes.strength, signed: true)
            NumberRow(title: "Dex", value: $attributes.dexterity, signed: true)
            NumberRow(title: "Con", value: $attributes.constitution, signed: true)
        }
        HStack {
            NumberRow(title: "Int", value: $attributes.intelligence, signed: true)
            NumberRow(title: "Wis", value: $attributes.wisdom, signed: true)
            NumberRow(title: "Cha", value: $attributes.charisma, signed: true)
        }
    }
}

/// A complex hazard's Stealth and its printed text.
private struct HazardDraftSection: View {
    @Binding var hazard: HazardDraft
    @PageSkin private var skin

    var body: some View {
        PaintedSection("Hazard") {
            NumberRow(title: "Stealth", value: $hazard.stealth, signed: true)
            TextField("Stealth note", text: $hazard.stealthNote, prompt: Text("(trained)").paintedPrompt(on: skin))
                .paintedFormField("Stealth note")
            stacked("Description", $hazard.description, lines: 2...6)
            stacked("Disable", $hazard.disable, lines: 2...6)
            stacked("Routine", $hazard.routine, lines: 2...8)
            stacked("Reset", $hazard.reset, lines: 1...4)
        }
    }

    /// A multi-line field with its title above it; painted, its title as the prompt in the well's ink.
    private func stacked(_ title: String, _ text: Binding<String>, lines: ClosedRange<Int>) -> some View {
        TextField(title, text: text, prompt: skin.map { Text(title).paintedPrompt(on: $0) }, axis: .vertical)
            .lineLimit(lines)
            .fieldLabel(title, stacked: true)
    }
}
