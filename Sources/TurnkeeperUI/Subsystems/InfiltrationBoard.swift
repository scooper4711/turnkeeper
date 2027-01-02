import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// An infiltration's complications and opportunities in play, then its obstacles grouped by objective in order (the
/// selected player's objective open, the others folded), obstacles of no objective, and the tray of the rest.
struct InfiltrationBoard: View {
    let controller: SubsystemController

    var body: some View {
        let plan = controller.run.plan
        let progress = controller.run.infiltration
        ForEach(controller.run.pendingEvents) { InfiltrationCard(controller: controller, target: $0) }
        ForEach(plan.objectives) { objective in
            ObjectiveSection(controller: controller, objective: objective, obstacles: progress.obstacles(of: objective))
        }
        let loose = plan.targets.filter {
            $0.infiltrationRole == .obstacle && $0.infiltration?.objectiveID == nil
        }
        ForEach(loose) { InfiltrationCard(controller: controller, target: $0) }
        InfiltrationEventsTray(controller: controller)
    }
}

/// An objective: its name, how many of its obstacles it needs, and their cards.
private struct ObjectiveSection: View {
    let controller: SubsystemController
    let objective: Objective
    let obstacles: [SubsystemTarget]
    @State private var isOpen: Bool?
    @Environment(\.boardTheme) private var theme

    var body: some View {
        DisclosureGroup(isExpanded: Binding(get: { isOpen ?? isSelectedObjective }, set: { isOpen = $0 })) {
            VStack(spacing: 12) {
                ForEach(obstacles) { InfiltrationCard(controller: controller, target: $0) }
            }
            .padding(.top, 8)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(objective.name).font(.custom(theme.titleFont, size: 20, relativeTo: .title3))
                Text("Needs \(objective.obstaclesNeeded) of \(obstacles.count)").font(.caption)
            }
            .foregroundStyle(.white)
        }
        .accessibilityIdentifier("objective.\(objective.name)")
    }

    /// The objective of the player whose turn is being recorded opens by itself.
    private var isSelectedObjective: Bool {
        guard let actor = controller.actor else { return true }
        return controller.run.infiltration.objective(of: actor.id)?.id == objective.id
    }
}

/// An infiltration obstacle: Individual or Group with its points, the ways past it, a check mark for each player who
/// has overcome it, and the results, available only to a player who can work on it now.
struct InfiltrationCard: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    @Environment(\.boardTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(target.name).font(.custom(theme.titleFont, size: 22, relativeTo: .title2))
                    Text(subtitle).font(.caption).foregroundStyle(theme.secondaryInk)
                }
                Spacer()
                if role != .obstacle {
                    Button("Set Aside", systemImage: "checkmark.circle") {
                        controller.change { $0.setAside(target.id) }
                    }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Dealt with, or dropped: take it out of play.")
                        .accessibilityIdentifier("setAside.\(target.name)")
                }
                Button(isShown ? "Hide from Players" : "Show to Players", systemImage: isShown ? "eye" : "eye.slash") {
                    controller.change { run in
                        if isShown {
                            run.revealed.removeAll { $0 == target.id }
                        } else {
                            run.revealed.append(target.id)
                        }
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help(isShown ? "The players see this. Tap to hide it." : "Hidden from the players. Tap to show it.")
            }
            if role == .complication {
                Label("Overcome this first", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.orange)
            }
            points
            if !target.text.isEmpty { Text(target.text) }
            if !target.gmNotes.isEmpty {
                Label(target.gmNotes, systemImage: "lock").font(.callout).foregroundStyle(theme.secondaryInk)
            }
            ForEach(target.checks) { check in
                Text(CheckOptionParser.text(for: [check])).font(.callout.weight(.semibold))
            }
            if role == .obstacle, target.isIndividual { PlayerMarks(controller: controller, target: target) }
            OutcomeButtons(controller: controller, targetName: target.name, targetID: target.id,
                           offersEdge: role != .opportunity)
                .disabled(reason != nil)
            if let reason { Text(reason).font(.callout).foregroundStyle(theme.secondaryInk) }
        }
        .subsystemCard()
        .overlay {
            if role == .complication { RoundedRectangle(cornerRadius: 12).stroke(.orange, lineWidth: 2) }
        }
    }

    private var role: InfiltrationDetails.Role { target.infiltrationRole }

    /// "Group · 2 Infiltration Points"; for a complication or opportunity its kind and trigger.
    private var subtitle: String {
        let trigger = target.infiltration?.trigger ?? ""
        let goal = role == .obstacle ? target.goal ?? 1 : target.goal
        let points = goal.map { " · \($0) Infiltration Point\($0 == 1 ? "" : "s")" } ?? ""
        switch role {
        case .obstacle: return "\(target.isIndividual ? "Individual" : "Group")\(points)"
        case .complication, .opportunity: return role.title + points + (trigger.isEmpty ? "" : " · \(trigger)")
        }
    }

    /// The pool's points on a group obstacle; the selected player's own on an individual one that needs more than 1.
    @ViewBuilder
    private var points: some View {
        if target.isIndividual {
            if let actor = controller.actor, (target.goal ?? 1) > 1 {
                let place = PointPlace.targetFor(target: target.id, participant: actor.id)
                AdjustablePoints(name: "\(target.name), \(actor.name)", value: controller.run.points(at: place),
                                 gauge: controller.run.gauge(for: target, participant: actor.id)) {
                    controller.adjust(place, by: $0)
                }
            }
        } else if let gauge = controller.run.gauge(for: target) {
            AdjustablePoints(name: target.name, value: controller.run.points(at: .target(target.id)), gauge: gauge) {
                controller.adjust(.target(target.id), by: $0)
            }
        }
    }

    private var isShown: Bool { controller.run.revealed.contains(target.id) }

    private var reason: String? {
        controller.actor.flatMap { controller.run.whyNot($0, on: target) }
    }
}

/// Every player at the table, checked once they have overcome an individual obstacle.
struct PlayerMarks: View {
    let controller: SubsystemController
    let target: SubsystemTarget

    var body: some View {
        let progress = controller.run.infiltration
        WrappingRow(spacing: 12, lineSpacing: 6) {
            ForEach(controller.run.present) { player in
                let isDone = progress.isOvercome(target, by: player.id)
                Label(player.name, systemImage: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.callout)
                    .opacity(isDone ? 1 : 0.6)
                    .accessibilityValue(isDone ? "Overcome" : "Not yet")
            }
        }
    }
}
