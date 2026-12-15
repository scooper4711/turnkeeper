import TurnkeeperKit
import SwiftUI

/// Plans one fight: a tab per difficulty variant, each with its creatures, bench, events and budget.
struct EncounterEditorView: View {
    let encounter: Encounter
    @Environment(AppModel.self) private var model
    @State private var selection = RunSelection()
    @State private var isBrowsing = false
    @State private var isAddingCustom = false
    @State private var editingEvent: EncounterEvent?

    private var label: String { selection.label }

    var body: some View {
        let scenario = model.scenario(encounter.scenarioID)
        let current = model.encounter(encounter.id) ?? encounter
        Form {
            EncounterDetailsSection(encounter: current)
            PaintedSection {
                DifficultyControls(encounter: current, selection: $selection)
                if let party = model.party(selection.partyID) { budget(for: current.variant(label), party: party) }
                EncounterAddBar(encounterID: current.id, label: label, isBrowsing: $isBrowsing,
                                isAddingCustom: $isAddingCustom, editingEvent: $editingEvent)
            }
            SlotsSection(encounter: current, label: label, party: model.party(selection.partyID))
            EventsSection(encounter: current, label: label, editingEvent: $editingEvent, offersAdding: false)
        }
        .formStyle(.grouped)
        // Inside the skin, so Run is on its plate in the painted bar; its dialogs are the system's either way.
        .runsEncounter(current, selection: $selection)
        // Before the import's alert and the sheets below, which stay the system's or paint themselves.
        .paintedPage()
        .modifier(StatBlockImportModifier(encounterID: encounter.id, label: label))
        .navigationTitle(current.name)
        .sheet(isPresented: $isBrowsing) {
            BestiaryBrowser(game: model.game, partyLevel: model.party(selection.partyID)?.level,
                            add: { key in addCreature(key) }, scenarioID: encounter.scenarioID)
        }
        .sheet(isPresented: $isAddingCustom) {
            if let scenario {
                CustomCreatureEditor(custom: newCustomCreature(in: scenario)) { custom in
                    model.library.save(custom)
                    addSlot(EncounterSlot(creatureKey: custom.key))
                }
            }
        }
        .sheet(item: $editingEvent) { event in
            EventEditor(event: event, slots: current.variant(label).slots) { saved in
                updateVariant { $0.setEvent(saved) }
            }
        }
    }

    private func budget(for variant: EncounterVariant, party: Party) -> some View {
        let budget = party.budget
        return BudgetBar(experience: budget.experience(of: variant) { model.entry($0) }, budget: budget)
    }

    // MARK: Changes

    /// Changes the difficulty's creatures or events, asking first if that would reset a fight in progress.
    private func updateVariant(_ change: @escaping (inout EncounterVariant) -> Void) {
        model.editVariant(encounterID: encounter.id, variantLabel: label, edit: change)
    }

    private func addCreature(_ key: String) {
        // Always a new stack, even of a creature already here, since it may become weak or elite.
        updateVariant { $0.slots.append(EncounterSlot(creatureKey: key)) }
    }

    private func newCustomCreature(in scenario: Scenario) -> CustomCreature {
        var custom = CustomCreature(campaignID: scenario.campaignID, game: model.game, name: "")
        custom.scenarioID = scenario.id
        return custom
    }

    private func addSlot(_ slot: EncounterSlot) {
        updateVariant { $0.slots.append(slot) }
    }
}
