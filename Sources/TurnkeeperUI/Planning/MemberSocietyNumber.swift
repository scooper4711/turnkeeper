import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A member's Organized Play ID and character number, as "123456 - 2001", small and faded under the name.
struct MemberSocietyNumber: View {
    @Binding var societyID: String
    @Binding var characterNumber: String

    var body: some View {
        // Each field is as wide as what it holds, so a one-digit ID sits as close to the dash as an eight-digit one.
        HStack(spacing: 4) {
            DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength, value: $societyID)
                .fixedSize()
            Text("-")
            DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: $characterNumber)
                .fixedSize()
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }
}

/// A text field that takes digits only, up to a length. The prompt is also its name for VoiceOver.
struct DigitsField: View {
    let prompt: String
    let limit: Int
    @Binding var value: String
    /// What the field shows. Kept apart from `value` so a rejected key is taken out of the field again.
    @State private var text = ""
    /// What this field stored that hasn't come back yet: a change of `value` to one of these is its own echo (#267).
    @State private var sent: Set<String> = []
    @PageSkin private var skin

    var body: some View {
        TextField(prompt, text: $text, prompt: Text(prompt).paintedPrompt(on: skin))
            .labelsHidden()
            .textFieldStyle(.plain)
            #if os(iOS)
            .keyboardType(.numberPad)
            #endif
            .onAppear { text = value }
            .onChange(of: value) { show(value) }
            .onChange(of: text) {
                let digits = SocietyNumber.digits(text, limit: limit)
                if digits != text { text = digits }
                if digits != value {
                    sent.insert(digits)
                    value = digits
                }
            }
    }

    /// Shows a changed value unless it is the echo of a key typed before the last one.
    private func show(_ stored: String) {
        let shown = SocietyNumber.shownText(typed: text, stored: stored, ownEchoes: sent)
        if shown == stored { sent = [] }
        if shown != text { text = shown }
    }
}
