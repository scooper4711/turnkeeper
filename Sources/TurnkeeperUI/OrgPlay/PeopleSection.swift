import TurnkeeperKit
import SwiftUI

/// The people seated at a Society event's sessions, by name, and All People… for everyone (R14.3). The list shows
/// All People: a sheet on a list's section closes itself on the iPad when the section is made again.
struct PeopleSection: View {
    let campaignID: UUID
    let showAll: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(model.orgPlayPeople(in: campaignID)) { player in
                personRow(player)
            }
            Button("All People…", systemImage: "person.2", action: showAll)
                .plannerAddRow()
        } header: {
            Text("People").plannerListTitle()
        }
    }

    private func personRow(_ player: OrgPlayPlayer) -> some View {
        Label { PlannerName(player.distinctName) } icon: { Image(systemName: "person") }
            .plannerRow(selected: model.selection == .orgPlayPlayer(player.id))
            .tag(PlannerSelection.orgPlayPlayer(player.id))
    }
}
