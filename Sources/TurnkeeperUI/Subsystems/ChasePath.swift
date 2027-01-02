import ArtPieces
import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A chase's obstacles from first to last: the party's as a full card, the others one line each, with a marker on
/// the obstacle each side is at. The NPC side's standing heads it, with − and + to move it.
struct ChasePath: View {
    let controller: SubsystemController

    var body: some View {
        VStack(spacing: 12) {
            if let standing = controller.run.chaseStanding {
                OpponentControl(controller: controller, standing: standing)
            }
            ForEach(Array(controller.run.plan.targets.enumerated()), id: \.element.id) { index, target in
                if index == controller.run.partyPosition {
                    TargetCard(controller: controller, target: target, number: index + 1, showsPass: true,
                               markers: AnyView(markers(at: index)))
                } else {
                    ChaseStep(controller: controller, target: target, index: index) { markers(at: index) }
                }
            }
        }
    }

    /// A marker for each side at this obstacle.
    @ViewBuilder
    private func markers(at index: Int) -> some View {
        if controller.run.partyPosition == index {
            Label("The party", systemImage: "figure.walk")
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(.blue)
                .help("The party")
                .accessibilityIdentifier("chase.partyMarker")
        }
        if controller.run.chaseStanding != nil, controller.run.opponentPosition == index {
            Label(opponentName, systemImage: "figure.run")
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(.red)
                .help(opponentName)
                .accessibilityIdentifier("chase.opponentMarker")
        }
    }

    private var opponentName: String {
        guard let chase = controller.run.plan.chase else { return "" }
        return chase.opponentName.isEmpty ? chase.style.opponentTitle : chase.opponentName
    }
}

/// Where the NPC side stands, and buttons to move it back or on.
private struct OpponentControl: View {
    let controller: SubsystemController
    let standing: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.run").foregroundStyle(.red)
            Text(standing).font(.headline).accessibilityIdentifier("chase.standing")
            Spacer(minLength: 0)
            SignButton(title: "Move Back", isPlus: false) { controller.moveOpponent(by: -1) }
            SignButton(title: "Move On", isPlus: true) { controller.moveOpponent(by: 1) }
        }
        .disabled(controller.isBlocked)
        .subsystemCard()
    }
}

/// A − or + of the same size. Painted, it is Rexard's cross from No Check, and the − is that cross's own arm, so the
/// two match; Flat, the system's signs.
private struct SignButton: View {
    let title: String
    let isPlus: Bool
    let action: () -> Void
    @Environment(\.skin) private var skin
    /// The sign grows with the text size.
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 22

    /// The cross's arm is a third of the glyph, which fills about three fifths of the image.
    private static let armHeight: CGFloat = 0.21
    /// A finger needs 44 points at the table; a pointer less.
    #if os(iOS)
    private static let tapSize = CGSize(width: 44, height: 44)
    #else
    private static let tapSize = CGSize(width: 40, height: 30)
    #endif

    var body: some View {
        Button(action: action) {
            sign.frame(width: side, height: side)
                .frame(minWidth: Self.tapSize.width, minHeight: Self.tapSize.height)
        }
        .accessibilityLabel(title)
        .help(title)
        .skinButton(.plain) { $0.buttonStyle(.bordered) }
    }

    @ViewBuilder
    private var sign: some View {
        if skin.id != .flat, let cross = skin.art.image(OutcomeIcon.noCheck.rawValue) {
            let glyph = cross.renderingMode(.template).resizable().scaledToFit()
            if isPlus {
                glyph
            } else {
                glyph.mask { Rectangle().frame(height: side * Self.armHeight) }
            }
        } else {
            Image(systemName: isPlus ? "plus" : "minus").font(.body.weight(.semibold))
        }
    }
}

/// An obstacle the party isn't at: its name and level, and "Overcome" or a small bar, with the GM's moves in a menu.
private struct ChaseStep<Markers: View>: View {
    let controller: SubsystemController
    let target: SubsystemTarget
    let index: Int
    @ViewBuilder let markers: () -> Markers
    @Environment(\.boardTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(target.name).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(theme.secondaryInk)
            }
            Spacer(minLength: 0)
            markers()
            progress
            Menu("Obstacle \(index + 1)", systemImage: "ellipsis.circle") {
                Button("Move the Party Here", systemImage: "figure.walk") { controller.moveParty(to: index) }
                if isSkipped {
                    Button("Don't Skip", systemImage: "arrow.uturn.backward") {
                        controller.setSkipped(target.id, false)
                    }
                } else if !isOvercome {
                    Button("Skip", systemImage: "forward.end") { controller.setSkipped(target.id, true) }
                }
                if !isRevealed {
                    Button("Reveal to Players", systemImage: "eye") { reveal() }
                }
            }
            .labelStyle(.iconOnly)
            .menuIndicator(.hidden)
            .disabled(controller.isBlocked)
            .accessibilityIdentifier("chase.menu.\(target.name)")
        }
        .subsystemCard()
        .opacity(isOvercome || isSkipped ? 0.6 : 1)
    }

    @ViewBuilder
    private var progress: some View {
        if isOvercome {
            Label("Overcome", systemImage: "checkmark.seal.fill").font(.callout.weight(.semibold))
        } else if isSkipped {
            Label("Skipped", systemImage: "forward.end").font(.callout.weight(.semibold))
        } else if let gauge = controller.run.gauge(for: target) {
            PointBar(gauge: gauge, width: 70)
        }
    }

    private var subtitle: String {
        let title = "Obstacle \(index + 1)"
        let level = target.level.map { "\(title) · Level \($0)" } ?? title
        return isRevealed ? level : "\(level) · hidden"
    }

    private var isOvercome: Bool { controller.run.resolved.contains(target.id) }
    private var isSkipped: Bool { controller.run.isSkipped(target) }
    private var isRevealed: Bool { controller.run.revealed.contains(target.id) }

    private func reveal() {
        controller.change { $0.revealed.append(target.id) }
    }
}
