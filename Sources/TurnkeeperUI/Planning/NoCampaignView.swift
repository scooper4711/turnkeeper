import PaintedSkins
import SwiftUI

/// What the planner says while there is no campaign, with the button that adds one.
struct NoCampaignView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ContentUnavailableView {
            Label("No campaign", systemImage: "book.closed")
        } description: {
            Text("Add a campaign to start planning.")
        } actions: {
            Button("Add Campaign") { model.librarySheet = .newCampaign }
                .skinButton(.primary) { $0.buttonStyle(.borderedProminent) }
                .accessibilityIdentifier("addFirstCampaign")
        }
    }
}
