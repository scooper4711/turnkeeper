import Bestiary
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The campaign sheet's name, game and Society play: views of their own, inside the painted form, so that they can
/// ask for its skin (R11.7). The game is a segmented picker in Flat and chips when painted.
struct CampaignFields: View {
    @Binding var draft: Campaign
    @PageSkin private var skin

    var body: some View {
        TextField("Name", text: $draft.name, prompt: Text("PFS Season 7").paintedPrompt(on: skin))
            .nameEntry()
            .fieldLabel("Name")
        Picker("Game", selection: $draft.game) {
            Text("Pathfinder").tag(Game.pathfinder)
            Text("Starfinder").tag(Game.starfinder)
        }
        .pickerStyle(.segmented)
        .painted { picker in
            // Painted, the chips don't show the picker's label: the row does.
            LabeledContent {
                picker.paintedChoice($draft.game, options: [PaintedOption(value: .pathfinder, title: "Pathfinder"),
                                                            PaintedOption(value: .starfinder, title: "Starfinder")])
            } label: {
                Text("Game").paintedLabel()
            }
        } flat: { $0 }
        Toggle(isOn: $draft.isSociety) {
            Text("Society play (PFS or SFS)").paintedLabel { $0 }
        }
    }
}

/// A Society campaign's Event ID, in the well of a painted form.
struct CampaignEventIDField: View {
    @Binding var eventID: String
    @PageSkin private var skin

    var body: some View {
        TextField("Event ID", text: $eventID, prompt: skin.map { Text("Event ID").paintedPrompt(on: $0) })
            .fieldLabel("Event ID")
    }
}
