import TurnkeeperKit
import SwiftUI

/// What an influence plan sets beyond its NPCs: the rounds the social event lasts and how long each one is.
struct InfluenceSections: View {
    let editing: PlanEditing

    var body: some View {
        RoundsSection(editing: editing)
        if editing.plan.targets.isEmpty {
            PaintedSection {
                Label("Add the NPCs the players will try to influence.", systemImage: "exclamationmark.triangle")
                    .paintedWarning().foregroundStyle(.orange)
            }
        }
        if editing.plan.roundLimit == nil {
            PaintedSection {
                Label("An influence encounter ends when its rounds are up. Limit the rounds to say how long the "
                      + "event lasts.", systemImage: "exclamationmark.triangle")
                    .paintedWarning().foregroundStyle(.orange)
            }
        }
    }
}
