import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Edits an influence NPC in the order of GM Core's influence stat block: who they are and their picture, Perception
/// and Will, Discovery, the Influence skills, the thresholds, resistances, weaknesses and biases, and the GM's notes.
/// Painted in the selected campaign's skin (R11.7); the picture keeps its own colors.
struct NPCEditor: View {
    let scenarioID: UUID
    @State var target: SubsystemTarget
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var discoveryLine = ""
    @State private var skillsLine = ""
    /// Picture handouts made while editing; those not kept are removed.
    @State private var createdPictures: [UUID] = []
    @Environment(AppModel.self) private var model

    private static let notesPrompt = "Background, appearance, personality, penalty"

    var body: some View {
        NavigationStack {
            Form {
                identitySection
                CardPictureSection(scenarioID: scenarioID, cardName: target.name, handoutID: $target.pictureHandoutID,
                                   created: $createdPictures)
                PaintedSection("Perception and Will") {
                    PageSkinReader { skin in
                        TextField("Statistics", text: details(\.statistics),
                                  prompt: Text("Perception +9, Will +12").paintedPrompt(on: skin))
                            .labelsHidden()
                            .paintedField()
                    }
                }
                CheckLineSection(title: "Discovery", prompt: "DC 18 Perception, DC 15 Society", line: $discoveryLine,
                                 checks: details(\.discovery).wrappedValue)
                CheckLineSection(title: "Influence Skills", prompt: "DC 20 Diplomacy, DC 18 Performance",
                                 line: $skillsLine, checks: target.checks)
                PointThresholdRows(title: "Influence thresholds", unit: "Influence Points",
                                   prompt: "He lowers the rent", thresholds: details(\.thresholds))
                NPCFactRows(facts: details(\.facts))
                PaintedSection("GM notes") {
                    PageSkinReader { skin in
                        TextField(Self.notesPrompt, text: $target.gmNotes,
                                  prompt: skin.map { Text(Self.notesPrompt).paintedPrompt(on: $0) }, axis: .vertical)
                            .lineLimit(2...10)
                            .labelsHidden()
                            .leadingMultiline()
                            .paintedField()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("NPC")
            .onAppear(perform: readLines)
            .onChange(of: discoveryLine) { target.npc = withDiscovery(from: discoveryLine) }
            .onChange(of: skillsLine) { target.setChecks(from: skillsLine) }
            .toolbar {
                PaintedBarItem(.cancellationAction) {
                    Button("Cancel") {
                        removePictures(keeping: nil)
                        dismiss()
                    }
                    .paintedButton()
                }
                PaintedBarItem(.confirmationAction) { Button("Save", action: commit).paintedButton(.primary) }
            }
            // After the toolbar, so that its buttons are on the skin's plates.
            .paintedSheet()
        }
        .sheetFrame(minWidth: 480, minHeight: 560)
        // A swipe would be neither Cancel nor Save, and leave a new picture's handout behind.
        .interactiveDismissDisabled(!createdPictures.isEmpty)
    }

    private var identitySection: some View {
        PaintedSection {
            PageSkinReader { skin in
                TextField("Name", text: $target.name, prompt: Text("Guildmistress Avra").paintedPrompt(on: skin))
                    .titleEntry()
                    .fieldLabel("Name")
            }
            PaintedToggle("Has a level", isOn: Binding(get: { target.level != nil },
                                                       set: { target.level = $0 ? 1 : nil }))
            if let level = target.level {
                AdjacentStepper(label: "Level \(level)", value: Binding(get: { level }, set: { target.level = $0 }),
                                range: -1...25)
            }
            PageSkinReader { skin in
                TextField("Description", text: $target.text,
                          prompt: skin.map { Text("Description").paintedPrompt(on: $0) }, axis: .vertical)
                    .lineLimit(2...8)
                    .fieldLabel("Description", stacked: true)
            }
        }
    }

    /// A part of the NPC's stat block, made when the NPC had none.
    private func details<Value>(_ path: WritableKeyPath<NPCDetails, Value>) -> Binding<Value> {
        Binding(get: { (target.npc ?? NPCDetails())[keyPath: path] },
                set: { value in
                    var details = target.npc ?? NPCDetails()
                    details[keyPath: path] = value
                    target.npc = details
                })
    }

    private func readLines() {
        discoveryLine = CheckOptionParser.text(for: target.npc?.discovery ?? [])
        skillsLine = target.checksLine
    }

    private func withDiscovery(from line: String) -> NPCDetails {
        var details = target.npc ?? NPCDetails()
        details.discovery = CheckOptionParser.options(from: line)
        return details
    }

    private func commit() {
        target.npc = withDiscovery(from: discoveryLine)
        target.setChecks(from: skillsLine)
        removePictures(keeping: target.pictureHandoutID)
        save(target)
        dismiss()
    }

    /// Removes the picture handouts this editing made, but the one the card keeps.
    private func removePictures(keeping kept: UUID?) {
        for id in createdPictures where id != kept { model.library.deleteHandout(id) }
    }
}
