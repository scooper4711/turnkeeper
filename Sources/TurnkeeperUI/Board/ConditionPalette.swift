import BattleCards
import Bestiary
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The condition palette for a combatant on the board. Each change is one undoable step.
struct ConditionPalette: View {
    let controller: BoardController
    let id: UUID

    var body: some View {
        let combatant = controller.state[id]
        ConditionEditor(title: combatant?.name ?? "", conditions: combatant?.conditions ?? []) { edit in
            controller.change { state in
                guard var combatant = state[id] else { return }
                edit(&combatant.conditions)
                state[id] = combatant
            }
        }
    }
}

/// The condition magnets: tap to add, tap again to raise a valued one; current conditions can be lowered
/// or removed. Persistent damage and custom reminders ask for their details. Used on the board and for a
/// planned creature's starting conditions. Painted on an iPad and an iPhone in the campaign's skin, with the
/// current conditions as lit chips and the ones to add as chips (R11.7); the Mac's list keeps the system's look.
struct ConditionEditor: View {
    let title: String
    let conditions: [AppliedCondition]
    /// Applies an edit to wherever the conditions are kept.
    let change: (@escaping (inout [AppliedCondition]) -> Void) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var persistentFormula = "1d6"
    @State private var persistentType = "bleed"
    @State private var reminderText = ""
    @State private var reminderMoment = TurnMoment.startOfTurn

    var body: some View {
        NavigationStack {
            List {
                PaintedSection("On \(title)") { current }
                PaintedSection("Add") {
                    PageSkinReader { skin in
                        // Painted, a chip needs room for a whole name, such as Unconscious, beside its icon.
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: skin == nil ? 120 : 150))], spacing: 8) {
                            ForEach(available) { definition in
                                Button { add(definition) } label: { ConditionButtonLabel(definition: definition) }
                                    .paintedChipButton { $0.buttonStyle(.bordered) }
                            }
                        }
                    }
                }
                persistentSection
                reminderSection
            }
            .navigationTitle("Conditions")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.paintedButton(.primary) }
            }
            #if os(iOS)
            // After the toolbar, so that Done is on the skin's plate. A Mac's list has no faces for its sections.
            .paintedSheet()
            #endif
        }
        .sheetFrame(minWidth: 520, minHeight: 620)
    }

    @ViewBuilder
    private var current: some View {
        ForEach(conditions) { condition in
            HStack {
                Text(ConditionLabel.short(condition)).paintedChip(selected: true)
                Spacer()
                if let value = condition.value {
                    Stepper("Value", value: Binding(get: { value }, set: { newValue in
                        change { $0.setValue(newValue, of: condition.id) }
                    }), in: 0...10)
                    .labelsHidden()
                    .paintedAccent(font: .system)
                }
                Button("Remove", systemImage: "xmark.circle.fill", role: .destructive) {
                    change { $0.removeAll { $0.id == condition.id } }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .paintedDanger()
            }
        }
        if conditions.isEmpty { Text("None").quiet() }
    }

    private var persistentSection: some View {
        PaintedSection("Persistent damage") {
            PageSkinReader { skin in
                HStack {
                    TextField("Formula", text: $persistentFormula,
                              prompt: skin.map { Text("Formula").paintedPrompt(on: $0) })
                        .paintedField()
                    TextField("Type", text: $persistentType, prompt: skin.map { Text("Type").paintedPrompt(on: $0) })
                        .paintedField()
                    Button("Add") {
                        let damage = DamagePart(formula: persistentFormula, type: persistentType, isPersistent: true)
                        change { $0.add(.persistent(damage)) }
                    }
                    .paintedButton(.plain) { $0.buttonStyle(.borderless) }
                }
            }
        }
    }

    private var reminderSection: some View {
        PaintedSection("Reminder") {
            PageSkinReader { skin in
                TextField("Sustain wall of fire", text: $reminderText,
                          prompt: skin.map { Text("Sustain wall of fire").paintedPrompt(on: $0) })
                    .paintedField()
            }
            Picker("When", selection: $reminderMoment) {
                Text("Start of turn").tag(TurnMoment.startOfTurn)
                Text("End of turn").tag(TurnMoment.endOfTurn)
            }
            .pickerStyle(.segmented)
            .paintedLabeledChoice("When", $reminderMoment, options: [
                PaintedOption(value: TurnMoment.startOfTurn, title: "Start of turn"),
                PaintedOption(value: TurnMoment.endOfTurn, title: "End of turn")
            ])
            Button("Add Reminder") {
                let reminder = AppliedCondition.reminder(reminderText, at: reminderMoment)
                change { $0.add(reminder) }
                reminderText = ""
            }
            .paintedButton()
            .disabled(reminderText.isEmpty)
        }
    }

    /// The game's conditions, without the attitude ones that rarely matter in a fight and the persistent
    /// damage entry, which has its own section.
    private var available: [ConditionDefinition] {
        let skipped: Set<String> = ["friendly", "helpful", "hostile", "indifferent", "unfriendly", "observed",
                                    "persistent-damage", "malevolence"]
        return model.bestiary.conditions.filter { $0.games.contains(model.game) && !skipped.contains($0.slug) }
    }

    /// Adds the condition at value 1, or raises it by 1 if it's already there.
    private func add(_ definition: ConditionDefinition) {
        change { conditions in
            if let existing = conditions.first(where: { $0.slug == definition.slug }) {
                if let value = existing.value { conditions.setValue(value + 1, of: existing.id) }
            } else {
                conditions.append(AppliedCondition(slug: definition.slug, value: definition.isValued ? 1 : nil))
            }
        }
    }
}

/// A condition's icon, from game-icons.net, with its name. Painted, the name is in the chip's condensed type, whole.
private struct ConditionButtonLabel: View {
    let definition: ConditionDefinition
    @PageSkin private var skin

    var body: some View {
        HStack(spacing: 6) {
            ArtImage(path: "Conditions/\(definition.slug).png", size: 22, contentMode: .fit)
            Text(definition.name)
                .font(skin == nil ? .callout : nil)
                .lineLimit(1)
                .minimumScaleFactor(skin == nil ? 1 : 0.8)
            Spacer(minLength: 0)
        }
    }
}
