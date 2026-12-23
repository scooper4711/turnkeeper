import SwiftUI
import TurnkeeperKit

/// Copy To, in a handout's menu: the other scenarios of its campaign, then every other campaign with its own.
struct CopyHandoutMenu: View {
    let handout: Handout
    @Environment(AppModel.self) private var model

    var body: some View {
        let places = model.library.copyPlaces(for: handout)
        if !places.isEmpty {
            Menu("Copy To", systemImage: "doc.on.doc") {
                ForEach(places) { place in
                    if place.id == model.selectedCampaignID {
                        Section { scenarios(of: place) }
                    } else {
                        Menu(place.campaign.name) { scenarios(of: place) }
                    }
                }
            }
        }
    }

    private func scenarios(of place: CopyPlaces) -> some View {
        ForEach(place.scenarios) { scenario in
            Button(scenario.name) { model.library.copyHandout(handout.id, to: scenario.id) }
        }
    }
}
