import TurnkeeperKit
import SwiftUI

/// The people seated at a Society event's sessions, by name, and All People… for everyone (R14.3).
struct PeopleSection: View {
    let campaignID: UUID
    @Environment(AppModel.self) private var model
    @State private var isShowingAll = false

    var body: some View {
        Section {
            ForEach(model.orgPlayPeople(in: campaignID)) { player in
                personRow(player)
            }
            Button("All People…", systemImage: "person.2") { isShowingAll = true }
                .plannerAddRow()
        } header: {
            Text("People").plannerListTitle()
        }
        .sheet(isPresented: $isShowingAll) { AllPeopleSheet().unpaintedSheet() }
    }

    private func personRow(_ player: OrgPlayPlayer) -> some View {
        Label { PlannerName(player.displayName) } icon: { Image(systemName: "person") }
            .plannerRow(selected: model.selection == .orgPlayPlayer(player.id))
            .tag(PlannerSelection.orgPlayPlayer(player.id))
    }
}

/// Everyone in People; picking one shows them in the detail column.
private struct AllPeopleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(model.library.activeOrgPlayPlayers) { player in
                Button {
                    model.selection = .orgPlayPlayer(player.id)
                    dismiss()
                } label: {
                    LabeledContent(player.displayName, value: player.societyID)
                }
            }
            .overlay {
                if model.library.activeOrgPlayPlayers.isEmpty {
                    ContentUnavailableView("No people yet", systemImage: "person.2",
                                           description: Text("People are added when they sit down at a session."))
                }
            }
            .navigationTitle("All People")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
        .sheetFrame(minWidth: 360, minHeight: 420)
    }
}
