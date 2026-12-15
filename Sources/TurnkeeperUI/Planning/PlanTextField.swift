import PaintedSkins
import SwiftUI

/// A text field of a plan. Each keystroke is saved, unless saving asks first whether to end a run: then what is typed
/// waits until the GM is done with the field, and goes back to what is saved when they cancel.
struct PlanTextField: View {
    let title: String
    let prompt: String
    let axis: Axis
    let asksFirst: Bool
    @Binding var text: String
    @State private var draft = ""
    @FocusState private var isFocused: Bool
    @PageSkin private var skin

    var body: some View {
        TextField(title, text: asksFirst ? $draft : $text, prompt: Text(prompt).paintedPrompt(on: skin),
                  axis: axis)
            .focused($isFocused)
            .onChange(of: text, initial: true) { draft = text }
            .onChange(of: isFocused) { if !isFocused { finish() } }
            // The run has ended, perhaps for another field's change: what was typed here is saved too.
            .onChange(of: asksFirst) { saveDraft() }
            .onSubmit(finish)
            .onDisappear(perform: finish)
    }

    /// Keystrokes that needn't ask are saved already.
    private func finish() {
        if asksFirst { saveDraft() }
    }

    private func saveDraft() {
        guard draft != text else { return }
        let typed = draft
        // Until the GM confirms, the field shows what is saved.
        draft = text
        text = typed
    }
}
