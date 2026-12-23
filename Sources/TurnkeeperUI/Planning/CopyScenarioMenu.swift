import SwiftUI
import TurnkeeperKit

/// Copy To, in a scenario's menu: the other campaigns and events of the same game.
struct CopyScenarioMenu: View {
    let scenario: Scenario
    @Environment(AppModel.self) private var model

    var body: some View {
        let places = model.library.copyPlaces(for: scenario)
        if !places.isEmpty {
            Menu("Copy To", systemImage: "doc.on.doc") {
                ForEach(places) { campaign in
                    Button(campaign.name) { model.library.copyScenario(scenario.id, to: campaign.id) }
                }
            }
        }
    }
}
