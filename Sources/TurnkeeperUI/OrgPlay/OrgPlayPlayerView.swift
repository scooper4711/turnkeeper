import TurnkeeperKit
import SwiftUI

/// A person in People (R14.3): their name and Org Play #, their characters, and the sessions they sat in.
struct OrgPlayPlayerView: View {
    let player: OrgPlayPlayer
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent("Name", value: player.displayName)
                LabeledContent("Org Play #", value: player.societyID.isEmpty ? "Not known yet" : player.societyID)
            }
            Section("Characters") {
                ForEach(player.characters) { character in
                    LabeledContent(character.name, value: characterDetail(character))
                }
                if player.characters.isEmpty { Text("No characters yet.").foregroundStyle(.secondary) }
            }
            Section("Sessions") {
                ForEach(sessions) { session in
                    Button {
                        model.selection = .orgPlaySession(session.id)
                    } label: {
                        LabeledContent(sessionTitle(session), value: characterName(in: session))
                    }
                    .buttonStyle(.borderless)
                }
                if sessions.isEmpty { Text("Not seated at a session yet.").foregroundStyle(.secondary) }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(player.displayName)
    }

    private var sessions: [OrgPlaySession] { model.orgPlaySessions(of: player) }

    private func characterDetail(_ character: OrgPlayCharacter) -> String {
        let number = character.characterNumber.isEmpty ? nil : "#\(character.characterNumber)"
        let faction = character.faction.isEmpty ? nil : character.faction
        return (["level \(character.level)"] + [number, faction].compactMap(\.self)).joined(separator: " · ")
    }

    private func sessionTitle(_ session: OrgPlaySession) -> String {
        let scenario = model.scenario(session.scenarioID)?.name ?? "Deleted scenario"
        return "\(OrgPlayDay.short(session.day)) · \(scenario)"
    }

    private func characterName(in session: OrgPlaySession) -> String {
        let societyID = player.societyID
        let seat = session.seats.first { $0.playerID == player.id }
            ?? session.seats.first { !societyID.isEmpty && $0.societyID == societyID }
        return seat?.characterName ?? ""
    }
}
