import Bestiary
import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Edits an event's label, text, trigger, timing, and the benched creatures it brings in. Painted in the selected
/// campaign's skin wherever it opens (R11.7).
struct EventEditor: View {
    @State var event: EncounterEvent
    let slots: [EncounterSlot]
    /// The triggers to offer: a subsystem has rounds, but no initiative or creatures' turns.
    var allowedTriggers = TriggerKind.allCases
    let save: (EncounterEvent) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind = TriggerKind.startOfRound
    @State private var count = 20
    @State private var slotID: UUID?
    @State private var timing = Timing.everyRound
    @State private var round = 1
    @State private var interval = 2

    enum TriggerKind: String, CaseIterable {
        case initiative = "Initiative count"
        case startOfRound = "Start of round"
        case endOfRound = "End of round"
        case turnStart = "Start of a creature's turn"
        case turnEnd = "End of a creature's turn"
        case endOfCombat = "At the end of combat"
    }

    enum Timing: String, CaseIterable {
        case everyRound = "Every round"
        case onlyRound = "Only in round"
        case every = "Every few rounds"
    }

    var body: some View {
        NavigationStack {
            Form {
                EventTextSection(label: $event.label, text: $event.text)
                triggerSection
                if kind != .endOfCombat {
                    timingSection
                    if !slots.isEmpty { benchSection }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Event")
            .onAppear(perform: load)
            .toolbar {
                PaintedBarItem(.cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                PaintedBarItem(.confirmationAction) {
                    Button("Save", action: commit).paintedButton(.primary)
                }
            }
            // After the toolbar, so that its buttons are on the skin's plates.
            .paintedSheet()
        }
        .sheetFrame(minWidth: 420, minHeight: 420)
    }

    private var triggerSection: some View {
        PaintedSection("When") {
            Picker("Trigger", selection: $kind) {
                ForEach(allowedTriggers, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .paintedMenuPicker("Trigger", selection: $kind,
                               options: allowedTriggers.map { PaintedOption(value: $0, title: $0.rawValue) })
            if kind == .initiative {
                Stepper("Initiative \(count)", value: $count, in: 0...50).paintedAccent(font: .system)
            }
            if kind == .turnStart || kind == .turnEnd {
                Picker("Creature", selection: $slotID) {
                    ForEach(slots) { slot in
                        Text(EventDescription.name(slot.id, slots, model)).tag(UUID?.some(slot.id))
                    }
                }
                .paintedMenuPicker("Creature", selection: $slotID, options: slots.map { slot in
                    PaintedOption(value: UUID?.some(slot.id), title: EventDescription.name(slot.id, slots, model))
                })
            }
        }
    }

    private var timingSection: some View {
        PaintedSection("Rounds") {
            Picker("Timing", selection: $timing) {
                ForEach(Timing.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .paintedMenuPicker("Timing", selection: $timing,
                               options: Timing.allCases.map { PaintedOption(value: $0, title: $0.rawValue) })
            if timing != .everyRound {
                Stepper(timing == .every ? "From round \(round)" : "Round \(round)", value: $round, in: 1...20)
                    .paintedAccent(font: .system)
            }
            if timing == .every {
                Stepper("Every \(interval) rounds", value: $interval, in: 2...10).paintedAccent(font: .system)
            }
        }
    }

    private var benchSection: some View {
        PaintedSection("Brings in from the bench") {
            ForEach(slots.filter(\.startsOnBench)) { slot in
                Toggle(EventDescription.name(slot.id, slots, model), isOn: Binding(
                    get: { event.bringsInSlotIDs.contains(slot.id) },
                    set: { isOn in
                        event.bringsInSlotIDs.removeAll { $0 == slot.id }
                        if isOn { event.bringsInSlotIDs.append(slot.id) }
                    }))
                    .paintedAccent(font: .system)
            }
        }
    }

    private func load() {
        switch event.trigger {
        case let .initiative(value): (kind, count) = (.initiative, value)
        case .startOfRound: kind = .startOfRound
        case .endOfRound: kind = .endOfRound
        case let .turnStart(id): (kind, slotID) = (.turnStart, id)
        case let .turnEnd(id): (kind, slotID) = (.turnEnd, id)
        case .endOfCombat: kind = .endOfCombat
        }
        switch event.occurrence {
        case .everyRound: timing = .everyRound
        case let .onlyRound(value): (timing, round) = (.onlyRound, value)
        case let .every(every, start): (timing, interval, round) = (.every, every, start)
        }
        slotID = slotID ?? slots.first?.id
    }

    private func commit() {
        let slot = slotID ?? slots.first?.id ?? UUID()
        let triggers: [TriggerKind: EventTrigger] = [
            .initiative: .initiative(count), .startOfRound: .startOfRound, .endOfRound: .endOfRound,
            .turnStart: .turnStart(slotID: slot), .turnEnd: .turnEnd(slotID: slot), .endOfCombat: .endOfCombat
        ]
        event.trigger = triggers[kind] ?? .startOfRound
        event.occurrence = occurrence
        if kind == .endOfCombat { event.bringsInSlotIDs = [] }
        if event.label.isEmpty { event.label = "Event" }
        save(event)
        dismiss()
    }

    /// The rounds the event fires in; an end-of-combat event fires once, so it keeps the default.
    private var occurrence: EventOccurrence {
        guard kind != .endOfCombat else { return .everyRound }
        switch timing {
        case .everyRound: return .everyRound
        case .onlyRound: return .onlyRound(round)
        case .every: return .every(interval: interval, start: round)
        }
    }
}

/// The event's label and what happens, in the well's ink when painted.
private struct EventTextSection: View {
    @Binding var label: String
    @Binding var text: String
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField("Label", text: $label, prompt: Text("Reinforcements arrive").paintedPrompt(on: skin))
                .titleEntry()
                .fieldLabel("Label")
            TextField("What happens", text: $text, prompt: skin.map { Text("What happens").paintedPrompt(on: $0) },
                      axis: .vertical)
                .lineLimit(2...6)
                .fieldLabel("What happens", stacked: true)
        }
    }
}
