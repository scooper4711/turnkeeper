import BattleCards
import Bestiary
import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The creatures of one encounter variant: count, template, side and whether they start on the bench.
struct SlotsSection: View {
    let encounter: Encounter
    let label: String
    let party: Party?
    @Environment(AppModel.self) private var model

    /// A plain `Section`, its rows on the face numbered by hand: swiping and dragging keep the form's own.
    var body: some View {
        let slots = encounter.variant(label).slots
        Section {
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                SlotRow(slot: slot, scenarioID: encounter.scenarioID, party: party,
                        change: { change in updateSlot(slot.id, change) },
                        remove: { updateVariant { $0.slots.removeAll { $0.id == slot.id } } })
                    .paintedRow(index, of: slots.count, in: "creatures")
            }
            .onDelete { offsets in
                let ids = Set(offsets.map { slots[$0].id })
                updateVariant { $0.slots.removeAll { ids.contains($0.id) } }
            }
            .onMove { source, target in updateVariant { $0.slots.move(fromOffsets: source, toOffset: target) } }
            // During a fight the change waits for the reset alert, but a swipe takes the row away at once (#378).
            // The context menu and the Mac's trash button still remove a creature, asking first.
            .deleteDisabled(isFightInProgress)
            .moveDisabled(isFightInProgress)
        } header: {
            Text("Creatures").paintedSectionHeader()
        }
    }

    private var isFightInProgress: Bool {
        model.isFightInProgress(encounterID: encounter.id, variantLabel: label)
    }

    /// Changes the difficulty's creatures, asking first if that would reset a fight in progress.
    private func updateVariant(_ change: @escaping (inout EncounterVariant) -> Void) {
        model.editVariant(encounterID: encounter.id, variantLabel: label, edit: change)
    }

    private func updateSlot(_ id: UUID, _ change: @escaping (inout EncounterSlot) -> Void) {
        updateVariant { variant in
            if let index = variant.slots.firstIndex(where: { $0.id == id }) { change(&variant.slots[index]) }
        }
    }
}

/// Weak, Normal or Elite, for a stack in the planner and for the creatures the bestiary adds.
struct TemplatePicker: View {
    @Binding var template: CreatureTemplate

    var body: some View {
        Picker("Template", selection: $template) {
            ForEach(Self.options, id: \.value) { Text($0.title).tag($0.value) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .paintedChoice($template, options: Self.options)
    }

    private static let options = [CreatureTemplate.weak, .normal, .elite].map {
        PaintedOption(value: $0, title: $0.rawValue.capitalized)
    }
}

/// One slot: art, name, level and XP, with its settings.
private struct SlotRow: View {
    let slot: EncounterSlot
    let scenarioID: UUID
    let party: Party?
    let change: (@escaping (inout EncounterSlot) -> Void) -> Void
    let remove: () -> Void
    @Environment(AppModel.self) private var model
    @State private var isShowingCard = false
    @State private var isEditingConditions = false
    @State private var isNaming = false
    @State private var isEditingCreature = false
    @State private var isConfirmingDelete = false
    @PageSkin private var skin

    var body: some View {
        let entry = model.entry(slot.creatureKey)
        VStack(alignment: .leading, spacing: 8) {
            // The count goes on a line of its own where the name would be squeezed, as on an iPhone.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    identity(entry)
                    countControls
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) { identity(entry) }
                    HStack(spacing: 12) { countControls }
                }
            }
            HStack {
                TemplatePicker(template: field(\.template)).frame(maxWidth: 240)
                Picker("Side", selection: field(\.side)) {
                    Text("Enemy").tag(Side.enemy)
                    Text("Ally").tag(Side.ally)
                }
                .labelsHidden()
                .fixedSize()
                #if os(macOS)
                Toggle("Starts on bench", isOn: field(\.startsOnBench))
                    // A form puts a switch at the far edge of the row, away from its label.
                    .toggleStyle(.checkbox)
                #endif
            }
            #if os(iOS)
            // A line of its own: beside the side picker, the label read as part of it and the switch as unlabeled.
            Toggle("Starts on bench", isOn: field(\.startsOnBench))
            #endif
            startingState
            TextField("Creature notes", text: noteBinding,
                      prompt: Text("Notes for this creature in the scenario").paintedPrompt(on: skin), axis: .vertical)
                .lineLimit(1...6)
                .font(.callout)
                .paintedField()
        }
        .padding(.vertical, 4)
        // The side menu, the switch and the icon buttons in the face's accent.
        .paintedAccent(font: .system)
        // The whole row, gaps included, answers a right-click.
        .contentShape(Rectangle())
        // Opened from inside a painted face: the system's look, not the face's (the custom creature editor below
        // paints itself).
        .sheet(isPresented: $isShowingCard) {
            CreaturePreview(key: slot.creatureKey, template: slot.template, conditions: slot.conditions)
                .systemLook()
        }
        .sheet(isPresented: $isEditingConditions) {
            ConditionEditor(title: slot.ownName ?? entry?.name ?? "",
                            conditions: slot.conditions) { edit in change { edit(&$0.conditions) } }
                .systemLook()
        }
        .sheet(isPresented: $isNaming) {
            NameSheet(title: "Creature Name", action: "Save", current: slot.ownName ?? "",
                      statBlock: entry?.name ?? "Unknown creature") { name in change { $0.rename(to: name) } }
                .systemLook()
        }
        .acceptsArtwork(for: slot.creatureKey, model: model)
        .deleteCommand(perform: remove)
        .contextMenu {
            Button("Remove from Encounter", systemImage: "trash", role: .destructive, action: remove)
            if model.hasPastedArtwork(slot.creatureKey) {
                Button("Remove Pasted Artwork", systemImage: "trash") {
                    model.removeArtwork(for: slot.creatureKey)
                }
            }
            if slot.isCustom {
                Button("Edit Creature…", systemImage: "pencil") { isEditingCreature = true }
                Button("Delete Custom Creature…", systemImage: "trash", role: .destructive) {
                    isConfirmingDelete = true
                }
            }
        }
        .alert("Delete \(model.entry(slot.creatureKey)?.name ?? "this creature")?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive) { model.deleteCustomCreature(key: slot.creatureKey) }
            Button.cancel()
        } message: {
            Text(deleteMessage)
        }
        .sheet(isPresented: $isEditingCreature) {
            if let custom = model.library.customCreature(key: slot.creatureKey) {
                CustomCreatureEditor(custom: custom) { model.saveCustomCreature($0) }
            }
        }
    }

    /// The creature's art, name and details, which open its card, then the buttons for its card and editor.
    @ViewBuilder
    private func identity(_ entry: BestiaryIndexEntry?) -> some View {
        Button { isShowingCard = true } label: {
            HStack(spacing: 12) {
                ArtImage(path: entry?.art.picture ?? "", size: 44, shape: .circle, alignment: .top)
                    .paintedPortrait()
                VStack(alignment: .leading) {
                    Text([slot.ownName, entry?.name ?? "Unknown creature"].compactMap(\.self).joined(separator: " · "))
                        .font(.headline)
                    Text(details(entry)).font(.caption).quiet()
                }
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .help("Show the battle card")
        .layoutPriority(1)
        Spacer()
        if slot.isCustom {
            Button("Edit Creature…", systemImage: "pencil") { isEditingCreature = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        Button("Name…", systemImage: "character.cursor.ibeam") { isNaming = true }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Name the creature")
        Button("Card", systemImage: "rectangle.portrait") { isShowingCard = true }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
    }

    @ViewBuilder
    private var countControls: some View {
        AdjacentStepper(label: "× \(slot.count)", value: field(\.count), range: EncounterSlot.counts)
        #if os(macOS)
        // The Mac has no swipe to delete.
        Button("Remove from Encounter", systemImage: "trash", action: remove)
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Remove from Encounter")
        #endif
    }

    /// Conditions and temporary HP the creatures start the fight with, in a row or, where that doesn't fit, one
    /// under the other.
    private var startingState: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                // At its full width, so a row that would wrap it counts as not fitting.
                startingConditionsButton.fixedSize()
                Spacer()
                temporaryHitPointsStepper
            }
            VStack(alignment: .leading, spacing: 8) {
                startingConditionsButton
                temporaryHitPointsStepper
            }
        }
        .font(.callout)
    }

    private var startingConditionsButton: some View {
        Button {
            isEditingConditions = true
        } label: {
            // Not a Label: an iOS form sizes a label's title apart from its icon, and in the row that
            // ViewThatFits measures, the title came out with no width and the row hundreds of points tall.
            HStack {
                Image(systemName: "staroflife")
                Text(slot.conditions.isEmpty ? "Starting Conditions…" : startingConditionsText)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.borderless)
    }

    private var temporaryHitPointsStepper: some View {
        AdjacentStepper(label: "Temp HP \(slot.temporaryHitPoints)", value: field(\.temporaryHitPoints),
                        range: 0...500, step: 5)
    }

    private var startingConditionsText: String {
        "Starts " + slot.conditions.map(ConditionLabel.short).joined(separator: ", ").lowercased()
    }

    /// The scenario's note for this creature, shared with every encounter it's in and with the board.
    private var noteBinding: Binding<String> {
        Binding { [model, scenarioID, slot] in
            model.library.creatureNote(scenarioID: scenarioID, subject: slot.creatureKey).text
        } set: { [model, scenarioID, slot] text in
            var note = model.library.creatureNote(scenarioID: scenarioID, subject: slot.creatureKey)
            note.text = text
            model.library.save(note)
        }
    }

    private var deleteMessage: String {
        let count = model.encountersUsing(key: slot.creatureKey).count
        let place = count == 1 ? "this encounter" : "\(count) encounters"
        return "It's removed from \(place), and from the campaign's custom creatures."
    }

    private func field<Value>(_ path: WritableKeyPath<EncounterSlot, Value>) -> Binding<Value> {
        Binding(get: { slot[keyPath: path] }, set: { value in change { $0[keyPath: path] = value } })
    }

    private func details(_ entry: BestiaryIndexEntry?) -> String {
        let baseLevel = entry?.level ?? 0
        let level = slot.template.level(base: baseLevel)
        var parts = ["Level \(level)"]
        if let party {
            let budget = party.budget
            parts.append(slot.side == .ally ? "ally, no XP" : "\(budget.experience(forLevel: level)) XP each")
            if budget.isOutsideTable(level: level) { parts.append("outside the XP table") }
        }
        if let source = entry?.source.title, !source.isEmpty { parts.append(source) }
        return parts.joined(separator: " · ")
    }
}
