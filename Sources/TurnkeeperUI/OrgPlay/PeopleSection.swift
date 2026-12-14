import TurnkeeperKit
import SwiftUI

/// The people seated at a Society event's sessions, by name, and All People…, which shows everyone in the
/// sidebar's People (R14.13). A person's row shows their page beside the event's list.
struct PeopleSection: View {
    let campaignID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(model.orgPlayPeople(in: campaignID)) { player in
                personRow(player)
            }
            Button("All People…", systemImage: "person.2") { model.showPeople() }
                .plannerAddRow()
        } header: {
            Text("People").plannerListTitle()
        }
    }

    private func personRow(_ player: OrgPlayPlayer) -> some View {
        Label { PlannerName(player.distinctName) } icon: { Image(systemName: "person") }
            .plannerRow(selected: model.selection == .orgPlayPlayer(player.id), look: .banner)
            .tag(PlannerSelection.orgPlayPlayer(player.id))
    }
}
