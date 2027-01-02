import Bestiary
import FightRules
import TurnkeeperKit
import SwiftUI

/// What the GM has done so far on a card of persistent damage.
struct PersistentDamageEntry {
    /// The damage rolled, as typed.
    var digits = ""
    /// The damage taken, 0 for none; nil until the GM has said.
    var taken: Int?
}

/// Persistent damage in the order of the rules: first the damage, then the flat check that may end it. The result of
/// the check closes the card.
struct PersistentDamageSteps: View {
    let controller: BoardController
    let reminder: Reminder
    let damage: DamagePart
    @Binding var entry: PersistentDamageEntry

    var body: some View {
        if let taken = entry.taken {
            Label(outcome(of: taken), systemImage: "checkmark.circle.fill")
                .font(.headline)
        } else if let takeDamage, !isDead {
            damageStep(takeDamage)
        }
        if isDead {
            WideButton(title: "Done") { controller.dismissReminder() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        } else if isDamageSettled || damage.fixedAmount != nil {
            // With the number pad on it, the card has no room for the check on a small iPhone.
            flatCheck.disabled(!isDamageSettled)
        }
    }

    // MARK: The damage

    private func outcome(of taken: Int) -> String {
        guard taken > 0 else { return "No damage taken" }
        return isDead ? "Took \(taken) damage and died" : "Took \(taken) damage"
    }

    @ViewBuilder
    private func damageStep(_ action: ReminderAction) -> some View {
        if damage.fixedAmount == nil { NumberPad(digits: $entry.digits, prompt: damage.formula) }
        let amount = damage.fixedAmount ?? Int(entry.digits)
        HStack(spacing: 12) {
            WideButton(title: "No Damage") { entry.taken = 0 }
                .buttonStyle(.bordered)
            WideButton(title: amount.map { "Take \($0) Damage" } ?? "Take Damage") {
                guard let amount else { return }
                controller.amend { $0.apply(action, amount: amount) }
                entry.taken = amount
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .keyboardShortcut(.defaultAction)
            .disabled(amount == nil)
        }
    }

    /// Nil for a combatant whose HP isn't tracked: only the check is left.
    private var takeDamage: ReminderAction? {
        reminder.actions.first { if case .takeDamage = $0 { true } else { false } }
    }

    private var isDamageSettled: Bool { takeDamage == nil || entry.taken != nil }

    private var isDead: Bool { reminder.combatantID.flatMap { controller.state[$0]?.isDead } ?? false }

    // MARK: The flat check

    private var flatCheck: some View {
        HStack(spacing: 12) {
            WideButton(title: "Failed: Keep \(name)", image: "xmark") { controller.dismissReminder() }
                .buttonStyle(.bordered)
            WideButton(title: "Succeeded: End \(name)", image: "checkmark") {
                controller.dismissReminder(applying: endDamage)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        }
    }

    private var endDamage: ReminderAction? {
        reminder.actions.first { if case .removeCondition = $0 { true } else { false } }
    }

    private var name: String { damage.type.isEmpty ? "It" : damage.type.capitalized }
}

/// A card's button, as wide as it can be and at least 44 points tall.
struct WideButton: View {
    let title: String
    var image: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if let image { Image(systemName: image).accessibilityHidden(true) }
                Text(title)
            }
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}
