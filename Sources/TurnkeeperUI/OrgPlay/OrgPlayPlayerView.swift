import TurnkeeperKit
import SwiftUI

/// A person in People (R14.3): their name and Org Play #, their characters, and the sessions they sat in.
struct OrgPlayPlayerView: View {
    let player: OrgPlayPlayer

    var body: some View {
        Form {
            Section {
                LabeledContent("Name", value: player.displayName)
                LabeledContent("Org Play #", value: player.societyID.isEmpty ? "Not known yet" : player.societyID)
            }
            Section("Characters") {
                ForEach(player.ownCharacters) { character in
                    LabeledContent(character.name, value: characterDetail(character))
                }
                if player.ownCharacters.isEmpty { Text("No characters yet.").foregroundStyle(.secondary) }
            }
            PersonSessionsSection(player: player)
        }
        .formStyle(.grouped)
        .navigationTitle(player.distinctName)
    }

    private func characterDetail(_ character: OrgPlayCharacter) -> String {
        let number = character.characterNumber.isEmpty ? nil : "#\(character.characterNumber)"
        let faction = character.faction.isEmpty ? nil : character.faction
        return (["level \(character.level)"] + [number, faction].compactMap(\.self)).joined(separator: " · ")
    }
}
