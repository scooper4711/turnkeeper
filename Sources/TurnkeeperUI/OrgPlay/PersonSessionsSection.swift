import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The sessions on a person's page (R14.13.7): the ones they played, with the character of their seat, and the
/// ones they were the GM of, newest first. A tap shows the session in its event.
struct PersonSessionsSection: View {
    let player: OrgPlayPlayer
    @Environment(AppModel.self) private var model

    var body: some View {
        let sessions = model.library.sessions(of: player)
        PaintedSection("Sessions") {
            ForEach(sessions) { entry in
                Button {
                    model.show(entry.session)
                } label: {
                    LabeledContent {
                        Text(entry.roleText).paintedValue()
                    } label: {
                        Text(title(of: entry.session)).paintedLabel()
                    }
                    // The whole row answers a tap, not just its texts.
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("personSession")
            }
            if sessions.isEmpty {
                Text(player.isGM ? "No sessions yet." : "Not seated at a session yet.").quiet()
            }
        }
    }

    /// "Sat, Dec 12, 2:00 PM · #7-22: The Goblin Docks".
    private func title(of session: OrgPlaySession) -> String {
        let scenario = model.scenario(session.scenarioID)?.name ?? "Deleted scenario"
        return "\(session.label()) · \(scenario)"
    }
}
