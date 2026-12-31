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
            VStack(spacing: 14) {
                Button("Add Campaign") { model.librarySheet = .newCampaign }
                    .skinButton(.primary) { $0.buttonStyle(.borderedProminent) }
                    .accessibilityIdentifier("addFirstCampaign")
                TryDemoButton().labelStyle(.titleOnly).skinButton(.plain) { $0.buttonStyle(.bordered) }
            }
            .fixedSize()
        }
    }
}
