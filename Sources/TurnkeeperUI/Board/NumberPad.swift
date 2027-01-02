import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// A big-key number pad for the table: digits, delete and clear. Keyboard digits work too on the Mac. On a painted
/// pad the number is in the skin's well and the keys are its plates (R11.7).
struct NumberPad: View {
    @Binding var digits: String
    /// Shown faintly until a digit is typed, such as the dice to roll; without one the pad starts at 0.
    var prompt: String?
    @FocusState private var takesKeys: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(digits.isEmpty ? prompt ?? "0" : digits)
                .opacity(digits.isEmpty && prompt != nil ? 0.5 : 1)
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal)
                .paintedField()
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach([["7", "8", "9"], ["4", "5", "6"], ["1", "2", "3"], ["C", "0", "⌫"]], id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { key in
                            Button { press(key) } label: {
                                Text(key).font(.title.bold()).frame(maxWidth: .infinity, minHeight: 52)
                            }
                            .paintedButton(.plain) { $0.buttonStyle(.bordered) }
                        }
                    }
                }
            }
        }
        #if os(macOS)
        // Keys reach only a view with the focus, and nothing else on a pad takes it.
        .focusable()
        .focusEffectDisabled()
        .focused($takesKeys)
        .onAppear { takesKeys = true }
        #endif
        .onKeyPress(characters: .decimalDigits) { typed in
            press(typed.characters)
            return .handled
        }
        // A Mac's Delete key sends U+007F, not the character `.delete` stands for.
        .onKeyPress(keys: [.delete, "\u{7F}"]) { _ in
            press("⌫")
            return .handled
        }
    }

    var value: Int { Int(digits) ?? 0 }

    private func press(_ key: String) {
        switch key {
        case "C": digits = ""
        case "⌫": digits = String(digits.dropLast())
        default: digits = String((digits + key).suffix(4))
        }
    }
}

/// A pad's title: whose number it is. An iPhone's sheet has no outside to tap, so there it has a close button.
private struct PadTitle: View {
    let title: String
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Text(title)
            .font(.title2.bold())
            .frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) {
                if sizeClass == .compact {
                    Button("Close", systemImage: "xmark.circle.fill") { dismiss() }
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }
    }
}

/// Damage, healing and temporary HP for a creature. Painted in the campaign's skin (R11.7): Damage on a plate in red
/// ink, Heal on a plate, Temp HP the primary one.
struct HitPointsPad: View {
    let controller: BoardController
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var digits = ""

    var body: some View {
        VStack(spacing: 14) {
            PadTitle(title: controller.state[id]?.name ?? "")
            NumberPad(digits: $digits)
            HStack {
                action(PadAction(title: "Damage", image: "minus.circle.fill", color: .red, kind: .destructive)) {
                    $0.applyDamage($1, to: id)
                }
                action(PadAction(title: "Heal", image: "plus.circle.fill", color: .green, kind: .plain)) {
                    $0.heal($1, on: id)
                }
                action(PadAction(title: "Temp HP", image: "shield.fill", color: .blue, kind: .primary)) {
                    $0.grantTemporaryHitPoints($1, to: id)
                }
            }
        }
        .padding(24)
        .paintedSheet()
        .sheetFrame(minWidth: 340)
        .fittedSheet()
    }

    /// A pad button: its words, its symbol, its color in Flat and its plate when painted.
    private struct PadAction {
        let title: String
        let image: String
        let color: Color
        let kind: PaintedButtonKind
    }

    private func action(_ pad: PadAction, apply: @escaping (inout CombatState, Int) -> Void) -> some View {
        Button {
            let amount = Int(digits) ?? 0
            controller.change { apply(&$0, amount) }
            dismiss()
        } label: {
            Label(pad.title, systemImage: pad.image)
                // Three across an iPhone: shrink the title before wrapping it.
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .paintedButton(pad.kind) { $0.buttonStyle(.borderedProminent).tint(pad.color) }
        .disabled(digits.isEmpty)
    }
}

/// Sets a combatant's initiative, with a half more for one that wins ties: the highest goes first.
struct InitiativePad: View {
    let controller: BoardController
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var digits = ""
    @State private var addHalf = false

    var body: some View {
        VStack(spacing: 14) {
            PadTitle(title: controller.state[id]?.name ?? "")
            if let combatant = controller.state[id] {
                InitiativeSkillsView(skills: controller.initiativeSkills(for: combatant))
            }
            NumberPad(digits: $digits)
            PaintedToggle("Wins ties", isOn: $addHalf)
            HStack {
                if controller.state[id]?.kind != .playerCharacter {
                    Button("Roll") { set(controller.rollInitiative(for: controller.state[id])) }
                        .paintedButton()
                        .frame(maxWidth: .infinity)
                }
                Button("Set") { set(Double(Int(digits) ?? 0) + (addHalf ? 0.5 : 0)) }
                    .paintedButton(.primary) { $0.buttonStyle(.borderedProminent) }
                    .frame(maxWidth: .infinity)
                    .disabled(digits.isEmpty)
            }
        }
        .padding(24)
        .paintedSheet()
        .sheetFrame(minWidth: 340)
        .fittedSheet()
    }

    private func set(_ value: Double) {
        controller.change { state in
            if state[id]?.place == .bench { state.bringIn(id) }
            state.setInitiative(value, for: id)
            if state.phase == .active { state.sortByInitiativeKeepingCurrent() }
        }
        controller.highlightsMissingInitiative = !controller.state.combatantsWithoutInitiative.isEmpty
            && controller.highlightsMissingInitiative
        dismiss()
    }
}

extension CombatState {
    /// Re-sorts after an initiative change in the middle of a fight without changing whose turn it is.
    mutating func sortByInitiativeKeepingCurrent() {
        let current = currentID
        sortByInitiative()
        currentID = current
    }
}
