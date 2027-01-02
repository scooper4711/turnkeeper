import FightRules
import TurnkeeperKit
import SwiftUI

/// Add Encounter: a fight, or one of the subsystems this version can run.
struct AddEncounterMenu<Title: View>: View {
    let scenarioID: UUID
    @ViewBuilder let title: () -> Title
    @Environment(AppModel.self) private var model

    var body: some View {
        if SubsystemKind.available.isEmpty {
            Button(action: addFight, label: title)
        } else {
            Menu {
                Button("Fight", systemImage: Encounter.fightSymbolName, action: addFight)
                ForEach(SubsystemKind.available, id: \.self) { kind in
                    Button(kind.title, systemImage: kind.symbolName) {
                        model.addEncounter(to: scenarioID, kind: kind)
                    }
                }
            } label: {
                title()
            }
        }
    }

    private func addFight() {
        model.addEncounter(to: scenarioID)
    }
}

extension AddEncounterMenu where Title == Label<Text, Image> {
    /// With the usual title, "Add Encounter".
    init(scenarioID: UUID) {
        self.init(scenarioID: scenarioID) { Label("Add Encounter", systemImage: "plus") }
    }
}
