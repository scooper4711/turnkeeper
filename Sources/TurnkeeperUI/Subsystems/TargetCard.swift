import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// An obstacle: what it says, the ways past it, and the results of a turn against it.
struct TargetCard: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    /// Its place in the plan, counting from 1.
    let number: Int
    /// In a chase, the party's obstacle has a Pass button too.
    var showsPass = false
    /// In a chase, the markers of the sides at this obstacle, in the header.
    var markers = AnyView(EmptyView())
    @Environment(\.boardTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            points
            if !target.text.isEmpty { Text(target.text) }
            if !target.gmNotes.isEmpty {
                Label(target.gmNotes, systemImage: "lock").font(.callout).foregroundStyle(theme.secondaryInk)
            }
            ForEach(target.checks) { check in
                Text(CheckOptionParser.text(for: [check])).font(.callout.weight(.semibold))
            }
            OutcomeButtons(controller: controller, targetName: target.name, targetID: target.id)
            if showsPass { PassButton(controller: controller, target: target) }
        }
        .subsystemCard()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(target.name).font(.custom(theme.titleFont, size: 22, relativeTo: .title2))
                Text(subtitle).font(.caption).foregroundStyle(theme.secondaryInk)
            }
            Spacer()
            markers
            if showsPass {
                Button("Skip Obstacle", systemImage: "forward.end") { controller.setSkipped(target.id, true) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .disabled(controller.isBlocked)
                    .help("Skip this obstacle: the party goes another way, such as the other of two paths.")
                    .accessibilityIdentifier("chase.skip.\(target.name)")
            }
            Button(isRevealed ? "Hide from Players" : "Show to Players",
                   systemImage: isRevealed ? "eye" : "eye.slash") { toggleRevealed() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help(isRevealed ? "The players see this. Tap to hide it." : "Hidden from the players. Tap to show it.")
        }
    }

    /// The points on an obstacle that needs them; nothing for one that only says what a turn was against.
    @ViewBuilder
    private var points: some View {
        if let gauge = controller.run.gauge(for: target) {
            HStack(spacing: 12) {
                AdjustablePoints(name: target.name, value: controller.run.points(at: .target(target.id)),
                                 gauge: gauge) { amount in
                    controller.adjust(.target(target.id), by: amount)
                }
                if gauge.isFull { Text(doneText).font(.headline) }
            }
        }
    }

    private var subtitle: String {
        let title = "\(controller.run.plan.kind.targetTitle) \(number)"
        return target.level.map { "\(title) · Level \($0)" } ?? title
    }

    private var doneText: String {
        controller.run.plan.kind == .research ? "Nothing more to learn here" : "Overcome"
    }

    private var isRevealed: Bool { controller.run.revealed.contains(target.id) }

    private func toggleRevealed() {
        controller.change { run in
            if run.revealed.contains(target.id) {
                run.revealed.removeAll { $0 == target.id }
            } else {
                run.revealed.append(target.id)
            }
        }
    }
}

/// The one card of an encounter without obstacles: its name and the results of a turn.
struct EncounterCard: View {
    let controller: SubsystemController
    @Environment(\.boardTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(controller.encounterName).font(.custom(theme.titleFont, size: 22, relativeTo: .title2))
            OutcomeButtons(controller: controller, targetName: controller.encounterName)
        }
        .subsystemCard()
    }
}

/// A player passes, or can't act: in a chase the party loses a Chase Point.
private struct PassButton: View {
    let controller: SubsystemController
    let target: SubsystemTarget

    var body: some View {
        Button {
            controller.record(.pass, on: target.id)
        } label: {
            Text("Pass  \(controller.preview(.pass, on: target.id))")
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        // Painted like No Check; Flat, bordered like it.
        .skinButton(.plain) { $0.buttonStyle(.bordered) }
        .disabled(!controller.canRecord)
        .accessibilityIdentifier("outcome.\(target.name).pass")
    }
}

extension View {
    /// A card on the board's surface, in the game's colors.
    func subsystemCard() -> some View {
        modifier(SubsystemCardStyle())
    }
}

private struct SubsystemCardStyle: ViewModifier {
    @Environment(\.boardTheme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .skinPanel {
                $0.background(theme.surface, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(theme.ink)
                    .environment(\.colorScheme, theme.isDark ? .dark : .light)
            }
    }
}
