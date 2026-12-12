import TurnkeeperKit
import SwiftUI

/// Edits a research topic, a card the players study over sessions: where and what it is, the checks that study it,
/// the most it can give, and what its Research Points uncover.
struct ResearchTopicEditor: View {
    @State var target: SubsystemTarget
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var line = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $target.name, prompt: Text("Old Sea Charts")).titleEntry()
                        .fieldLabel("Name")
                    TextField("Where it is, and what the players are told", text: $target.text, axis: .vertical)
                        .lineLimit(2...6)
                        .fieldLabel("Where it is, and what the players are told", stacked: true)
                }
                CheckLineSection(title: "Research checks", prompt: "DC 17 Sailing Lore, DC 19 Society", line: $line,
                                 checks: target.checks)
                Section {
                    Toggle("Has a maximum", isOn: Binding(get: { target.goal != nil },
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
                Section("GM notes") {
                    TextField("GM notes", text: $target.gmNotes, axis: .vertical).lineLimit(1...8).labelsHidden()
                        .leadingMultiline()
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Topic")
            .onAppear { line = target.checksLine }
            .onChange(of: line) { target.setChecks(from: line) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        target.setChecks(from: line)
                        save(target)
                        dismiss()
                    }
                }
            }
        }
        .sheetFrame(minWidth: 480, minHeight: 520)
    }
}
