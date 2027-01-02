import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// An NPC of an influence encounter: its picture and stat block, its Influence Points toward its thresholds, what the
/// players have discovered, and the results of an Influence or a Discover turn.
struct NPCCard: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    /// What the last Discover against this NPC tells the GM to reveal, until Done.
    @State private var discovery: DegreeOfSuccess?
    @Environment(\.boardTheme) private var theme

    private var details: NPCDetails { target.npc ?? NPCDetails() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            NPCPoints(controller: controller, target: target)
            if !target.text.isEmpty { Text(target.text) }
            if !target.gmNotes.isEmpty {
                Label(target.gmNotes, systemImage: "lock").font(.callout).foregroundStyle(theme.secondaryInk)
            }
            if !details.discovery.isEmpty {
                Text("Discovery: \(CheckOptionParser.text(for: details.discovery))").font(.callout)
            }
            NPCDiscoverables(controller: controller, target: target)
            Text("Influence").font(.headline)
            OutcomeButtons(controller: controller, targetName: target.name, targetID: target.id)
            Text("Discover").font(.headline)
            DiscoverButtons(controller: controller, target: target) { discovery = $0 }
            if let discovery {
                DiscoveryBanner(controller: controller, target: target, degree: discovery) { self.discovery = nil }
            }
        }
        .subsystemCard()
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            if let picture = controller.picturePath(of: target) {
                ArtImage(path: picture, size: 72, contentMode: .fill, alignment: .top, standIn: "person")
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(target.name).font(.custom(theme.titleFont, size: 22, relativeTo: .title2))
                Text(subtitle).font(.caption).foregroundStyle(theme.secondaryInk)
                if !details.statistics.isEmpty { Text(details.statistics).font(.callout) }
            }
            Spacer()
        }
    }

    private var subtitle: String {
        target.level.map { "NPC · Level \($0)" } ?? "NPC"
    }
}
