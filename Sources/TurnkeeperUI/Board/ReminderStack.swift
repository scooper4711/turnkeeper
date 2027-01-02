import FightRules
import TurnkeeperKit
import SwiftUI

/// The turn reminders, one card at a time. Each must be dismissed before the fight can move on.
struct ReminderStack: View {
    let controller: BoardController
    /// What was done on each card of persistent damage, by the reminder's id. Kept out here: turning an iPhone builds
    /// the sheet's content anew, and what was typed would be gone.
    @State private var entries: [UUID: PersistentDamageEntry] = [:]

    var body: some View {
        if let reminder = controller.reminders.first {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "bell.badge.fill").font(.title).foregroundStyle(.orange)
                    VStack(alignment: .leading) {
                        if let name = reminder.combatantID.flatMap({ controller.state[$0]?.name }) {
                            Text(name).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Text(reminder.title).font(.title.bold())
                    }
                    Spacer()
                    Text("\(controller.reminders.count) to go").font(.caption).foregroundStyle(.secondary)
                }
                if !reminder.text.isEmpty { Text(reminder.text).font(.title3) }
                if let damage = reminder.persistentDamage {
                    PersistentDamageSteps(controller: controller, reminder: reminder, damage: damage,
                                          entry: entry(for: reminder))
                } else {
                    actions(for: reminder)
                    WideButton(title: "Got It") { controller.dismissReminder() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .sheetFrame(minWidth: 460)
            .fittedSheet()
            .interactiveDismissDisabled()
            .sensoryFeedback(.warning, trigger: reminder.id)
            .id(reminder.id)
        }
    }

    private func entry(for reminder: Reminder) -> Binding<PersistentDamageEntry> {
        Binding { entries[reminder.id] ?? PersistentDamageEntry() } set: { entries[reminder.id] = $0 }
    }

    @ViewBuilder
    private func actions(for reminder: Reminder) -> some View {
        ForEach(Array(reminder.actions.enumerated()), id: \.offset) { _, action in
            switch action {
            case .takeDamage, .removeCondition:
                EmptyView()  // Persistent damage has steps of its own.
            case let .recoveryCheck(degree, _):
                Button(label(for: degree)) { controller.dismissReminder(applying: action) }
            case .undoAutomaticChange:
                Button("Undo This Change", systemImage: "arrow.uturn.backward") {
                    controller.dismissReminder(applying: action)
                }
            case .bringIn:
                Button("Bring Them In", systemImage: "arrow.up.circle") { controller.dismissReminder(applying: action) }
            }
        }
    }

    private func label(for degree: DegreeOfSuccess) -> String {
        switch degree {
        case .criticalSuccess: return "Critical success (dying −2)"
        case .success: return "Success (dying −1)"
        case .failure: return "Failure (dying +1)"
        case .criticalFailure: return "Critical failure (dying +2)"
        }
    }
}
