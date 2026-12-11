import TurnkeeperKit
import SwiftUI

/// Fights to continue, and finished ones to look back at: a campaign's, or a Society event's fights outside its
/// sessions under one title.
struct SavedFightsSection: View {
    let fights: [CombatSession]
    /// One title over both kinds, such as "Other fights"; nil for "Fights in progress" and "Finished fights".
    var title: String?
    @Environment(AppModel.self) private var model

    var body: some View {
        let unfinished = fights.filter { !$0.isFinished }
        let finished = Array(fights.filter(\.isFinished).prefix(10))
        if let title {
            if !fights.isEmpty {
                Section {
                    rows(unfinished, finished)
                } header: {
                    Text(title).plannerListTitle()
                }
            }
        } else {
            separateSections(unfinished, finished)
        }
    }

    @ViewBuilder
    private func separateSections(_ unfinished: [CombatSession], _ finished: [CombatSession]) -> some View {
        if !unfinished.isEmpty {
            Section {
                rows(unfinished, [])
            } header: {
                Text("Fights in progress").plannerListTitle()
            }
        }
        if !finished.isEmpty {
            Section {
                rows([], finished)
            } header: {
                Text("Finished fights").plannerListTitle()
            }
        }
    }

    @ViewBuilder
    private func rows(_ unfinished: [CombatSession], _ finished: [CombatSession]) -> some View {
        ForEach(unfinished) { fight in row(fight, detail: "round \(max(fight.round, 1))") }
        ForEach(finished) { fight in row(fight, detail: "over") }
    }

    private func row(_ fight: CombatSession, detail: String) -> some View {
        Button {
            model.resumeCombat(fight.id)
        } label: {
            LabeledContent {
                Text(detail).quiet()
            } label: {
                PlannerName(fight.name)
            }
        }
        .plannerRow(selected: false)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { model.library.deleteSession(fight.id) }
        }
    }
}
