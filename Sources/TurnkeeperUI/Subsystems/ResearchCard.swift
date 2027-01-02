import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// A research topic: where and how to study it, its Research Points toward its maximum, what its points uncover
/// (reached in plain text, the rest grayed), and the results of a study. A topic with nothing more to give says so.
struct ResearchCard: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    @Environment(\.boardTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            AdjustablePoints(name: target.name, value: points, gauge: controller.run.gauge(for: target)) {
                controller.adjust(.target(target.id), by: $0)
            }
            if !target.text.isEmpty { Text(target.text) }
            if !target.gmNotes.isEmpty {
                Label(target.gmNotes, systemImage: "lock").font(.callout).foregroundStyle(theme.secondaryInk)
            }
            ForEach(target.checks) { check in
                Text(CheckOptionParser.text(for: [check])).font(.callout.weight(.semibold))
            }
            findings
            if isExhausted {
                Label("Nothing more to learn here", systemImage: "checkmark.seal.fill").font(.callout.weight(.semibold))
            } else {
                OutcomeButtons(controller: controller, targetName: target.name, targetID: target.id)
            }
        }
        .subsystemCard()
        .opacity(isExhausted ? 0.75 : 1)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(target.name).font(.custom(theme.titleFont, size: 22, relativeTo: .title2))
                Text(subtitle).font(.caption).foregroundStyle(theme.secondaryInk)
            }
            Spacer()
            Button(isShown ? "Hide from Players" : "Show to Players", systemImage: isShown ? "eye" : "eye.slash") {
                controller.change { run in
                    if isShown { run.revealed.removeAll { $0 == target.id } } else { run.revealed.append(target.id) }
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help(isShown ? "The players see this topic. Tap to hide it." : "Hidden until studied. Tap to show it.")
        }
    }

    /// What the topic's points uncover, in order: learned ones in plain text, the rest grayed for the GM alone.
    @ViewBuilder
    private var findings: some View {
        let thresholds = target.thresholds.sorted { $0.points < $1.points }
        if !thresholds.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(thresholds) { threshold in
                    // Learned once reached, even if a critical failure lowers the topic since.
                    let isReached = controller.run.reached.contains(threshold.id)
                    Text("\(threshold.points) RP: \(threshold.note)")
                        .font(.callout)
                        .foregroundStyle(isReached ? theme.ink : theme.secondaryInk.opacity(0.6))
                        .accessibilityValue(isReached ? "Uncovered" : "Not yet")
                }
            }
        }
    }

    private var subtitle: String {
        target.goal.map { "Research topic · up to \($0) RP" } ?? "Research topic"
    }

    private var points: Int { controller.run.points(at: .target(target.id)) }
    private var isShown: Bool { controller.run.revealed.contains(target.id) }
    private var isExhausted: Bool { controller.run.isExhausted(target) }
}
