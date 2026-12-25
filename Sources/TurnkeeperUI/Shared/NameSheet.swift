import SwiftUI

/// Asks for a creature's name: a strip's for one fight, or its own in an encounter's plan.
struct NameSheet: View {
    let title: String
    let action: String
    let current: String
    /// The stat block's name, which a blank name goes back to; nil where a name is needed.
    var statBlock: String?
    let save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @FocusState private var isEditing: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: statBlock.map { Text($0) })
                        .nameEntry()
                        .focused($isEditing)
                        .onSubmit(finish)
                        .fieldLabel("Name")
                } footer: {
                    if let statBlock {
                        Text("Your players see this name. Leave it blank to use the stat block's name, \(statBlock).")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .onAppear {
                name = current
                isEditing = true
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action, action: finish)
                        .disabled(statBlock == nil && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .sheetFrame(minWidth: 360, minHeight: 160)
    }

    private func finish() {
        save(name)
        dismiss()
    }
}
