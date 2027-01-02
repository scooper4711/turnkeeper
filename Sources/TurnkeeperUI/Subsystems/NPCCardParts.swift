import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// An NPC's Influence Points: a bar toward its highest threshold, then each threshold, lit once reached.
struct NPCPoints: View {
    let controller: SubsystemController
    let target: SubsystemTarget

    var body: some View {
        let thresholds = (target.npc?.thresholds ?? []).sorted { $0.points < $1.points }
        VStack(alignment: .leading, spacing: 6) {
            AdjustablePoints(name: target.name, value: controller.run.points(at: .target(target.id)),
                             gauge: controller.run.gauge(for: target)) { amount in
                controller.adjust(.target(target.id), by: amount)
            }
            ForEach(thresholds) { threshold in
                let isReached = controller.run.reached.contains(threshold.id)
                Label("\(threshold.points): \(threshold.note)",
                      systemImage: isReached ? "checkmark.seal.fill" : "circle.dashed")
                    .font(.callout)
                    .opacity(isReached ? 1 : 0.55)
                    .accessibilityValue(isReached ? "Reached" : "Not reached")
            }
        }
    }
}

/// What the players can discover about an NPC, each marked shown or not; a tap shows or hides it.
struct NPCDiscoverables: View {
    let controller: SubsystemController
    let target: SubsystemTarget

    var body: some View {
        if !target.checks.isEmpty {
            Text("Influence skills").font(.subheadline.weight(.semibold))
            ForEach(target.checks) { check in
                toggleRow(CheckOptionParser.text(for: [check]), id: check.id)
            }
        }
        let facts = target.npc?.facts ?? []
        if !facts.isEmpty {
            Text("Resistances, weaknesses and biases").font(.subheadline.weight(.semibold))
            ForEach(facts) { fact in
                toggleRow("\(fact.kind.title): \(fact.text)", id: fact.id)
            }
        }
    }

    private func toggleRow(_ text: String, id: UUID) -> some View {
        let isShown = controller.run.revealed.contains(id)
        return Button {
            controller.change { run in
                if isShown { run.revealed.removeAll { $0 == id } } else { run.revealed.append(id) }
            }
        } label: {
            Label(text, systemImage: isShown ? "eye" : "eye.slash")
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isShown ? 1 : 0.6)
        .help(isShown ? "The players know this. Tap to hide it." : "Not discovered yet. Tap to show the players.")
        .accessibilityValue(isShown ? "Discovered" : "Not discovered")
    }
}

/// The four results of a Discover check, which the GM rolls in secret.
struct DiscoverButtons: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    let discovered: (DegreeOfSuccess) -> Void
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(DegreeOfSuccess.allCases, id: \.self) { degree in
                Button {
                    controller.record(.discover(degree), on: target.id)
                    discovered(degree)
                } label: {
                    Text(degree.title).font(.callout.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 36)
                }
                .skinButton(.plain) { $0.buttonStyle(.bordered) }
                .accessibilityIdentifier("discover.\(target.name).\(degree.rawValue)")
            }
        }
        .disabled(!controller.canRecord)
    }
}

/// After a Discover: how many things to reveal, or a false lead, with the best Influence skill left to show.
struct DiscoveryBanner: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    let degree: DegreeOfSuccess
    let done: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: degree == .criticalFailure ? "exclamationmark.bubble" : "lightbulb")
            Text(controller.run.discoveryTitle(for: degree)).font(.callout.weight(.semibold))
            Spacer(minLength: 0)
            // A false lead is the GM's to make up; only a real discovery offers the best skill.
            if degree == .success || degree == .criticalSuccess,
               let best = controller.run.bestUndiscoveredCheck(of: target) {
                Button("Show \(CheckOptionParser.text(for: [best]))") {
                    controller.change { $0.revealed.append(best.id) }
                }
                .accessibilityIdentifier("discover.bestSkill")
            }
            Button("Done", action: done)
        }
        .padding(10)
        .background(.yellow.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
        // A container of its own, so its buttons keep their identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("discover.banner")
    }
}
