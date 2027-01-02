import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Edits a research topic, a card the players study over sessions: where and what it is, the checks that study it,
/// the most it can give, and what its Research Points uncover. Painted in the selected campaign's skin (R11.7).
struct ResearchTopicEditor: View {
    @State var target: SubsystemTarget
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var line = ""

    private static let textTitle = "Where it is, and what the players are told"

    var body: some View {
        NavigationStack {
            Form {
                PaintedSection {
                    PageSkinReader { skin in
                        TextField("Name", text: $target.name, prompt: Text("Old Sea Charts").paintedPrompt(on: skin))
                            .titleEntry()
                            .fieldLabel("Name")
                    }
                    PageSkinReader { skin in
                        TextField(Self.textTitle, text: $target.text,
                                  prompt: skin.map { Text(Self.textTitle).paintedPrompt(on: $0) }, axis: .vertical)
                            .lineLimit(2...6)
                            .fieldLabel(Self.textTitle, stacked: true)
                    }
                }
                CheckLineSection(title: "Research checks", prompt: "DC 17 Sailing Lore, DC 19 Society", line: $line,
                                 checks: target.checks)
                PaintedSection {
                    PaintedToggle("Has a maximum", isOn: Binding(get: { target.goal != nil },
                                                          set: { target.goal = $0 ? 5 : nil }))
                    if let goal = target.goal {
                        AdjacentStepper(label: "Maximum RP: \(goal)",
                                        value: Binding(get: { goal }, set: { target.goal = $0 }), range: 1...99)
                    }
                } footer: {
                    Text("GM Core: once a research check has given its maximum, there is nothing more to learn there.")
                }
                PointThresholdRows(title: "What its Research Points uncover", unit: "RP",
                                   prompt: "The smugglers use the old north channel.", thresholds: $target.thresholds)
                PaintedSection("GM notes") {
                    PageSkinReader { skin in
                        TextField("GM notes", text: $target.gmNotes,
                                  prompt: skin.map { Text("GM notes").paintedPrompt(on: $0) }, axis: .vertical)
                            .lineLimit(1...8)
                            .labelsHidden()
                            .leadingMultiline()
                            .paintedField()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Topic")
            .onAppear { line = target.checksLine }
            .onChange(of: line) { target.setChecks(from: line) }
            .toolbar {
                PaintedBarItem(.cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                PaintedBarItem(.confirmationAction) {
                    Button("Save") {
                        target.setChecks(from: line)
                        save(target)
                        dismiss()
                    }
                    .paintedButton(.primary)
                }
            }
            // After the toolbar, so that its buttons are on the skin's plates.
            .paintedSheet()
        }
        .sheetFrame(minWidth: 480, minHeight: 520)
    }
}
