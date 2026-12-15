import SwiftUI
import TurnkeeperKit

/// The reminders of a report whose characters paizo.com calls something else than Turnkeeper does (R13.12.3): the
/// report went in under paizo.com's name, and the player should rename the character there. An info line for each
/// such character, not an error; nothing where the names agree.
struct NameReminders: View {
    let reminders: [String]

    var body: some View {
        ForEach(reminders, id: \.self) { reminder in
            Label(reminder, systemImage: "info.circle")
                .accessibilityIdentifier("nameReminder")
        }
    }
}

/// A reported session's reminders on its page, where the GM is when the report has gone in.
struct SessionNameReminders: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model

    var body: some View {
        let reminders = model.library.nameReminders(of: session)
        if !reminders.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                NameReminders(reminders: reminders)
            }
            .font(.footnote)
            .quiet()
        }
    }
}
