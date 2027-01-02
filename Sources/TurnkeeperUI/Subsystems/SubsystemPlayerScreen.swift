import FightRules
import TurnkeeperKit
import SwiftUI

/// A subsystem as the players see it, white on black like the fight: the round and who has acted on one half, the
/// totals and what the GM has revealed on the other.
struct SubsystemPlayerScreen: View {
    let screen: PlayerScreenSubsystem
    /// Draws a card's picture from its art path: from the library here, over the table on a following device.
    var picture: (String) -> AnyView = { AnyView(HandoutImage(path: $0)) }

    var body: some View {
        content
            .foregroundStyle(.white)
            // The bars and their quieter text are drawn for the black behind them, whatever the device is set to.
            .environment(\.colorScheme, .dark)
    }

    /// Research has no rounds or turns to show: only what the players have uncovered, under its heading.
    @ViewBuilder
    private var content: some View {
        if screen.kind == .research {
            VStack(alignment: .leading, spacing: 12) {
                Text("Research").font(.largeTitle.bold()).accessibilityIdentifier("playerScreen.round")
                PlayerProgress(totals: screen.totals, items: screen.items, picture: picture)
            }
            .padding()
        } else {
            PlayerScreenHalves {
                PlayerRoster(title: screen.roundTitle, players: screen.players)
            } second: {
                VStack(spacing: 12) {
                    if let path = screen.path { PlayerChasePath(path: path) }
                    PlayerProgress(totals: screen.totals, items: screen.items, picture: picture)
                }
            }
        }
    }
}

/// The round, then the players in order.
private struct PlayerRoster: View {
    let title: RoundTitle
    let players: [PlayerScreenSubsystem.Player]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title.count).font(.largeTitle.bold()).accessibilityIdentifier("playerScreen.round")
                if !title.length.isEmpty { Text(title.length).font(.headline).foregroundStyle(.secondary) }
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(players) { PlayerRow(player: $0) }
                }
            }
            .scrollIndicators(.hidden)
        }
        .animation(.easeInOut, value: players)
    }
}

/// A player, dimmed and checked off once they have acted.
private struct PlayerRow: View {
    let player: PlayerScreenSubsystem.Player

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: player.hasActed ? "checkmark.circle.fill" : "circle")
            VStack(alignment: .leading, spacing: 0) {
                Text(player.name).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.6)
                if !player.note.isEmpty { Text(player.note).font(.callout) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .playerPanel()
        .opacity(player.hasActed ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(player.note.isEmpty ? player.name : "\(player.name), \(player.note)")
        .accessibilityValue(player.hasActed ? "Has acted" : "Waiting")
        .accessibilityIdentifier("playerScreen.player.\(player.name)")
    }
}

/// The totals the GM shows, then what has been revealed.
private struct PlayerProgress: View {
    let totals: [PlayerScreenSubsystem.Total]
    let items: [PlayerScreenSubsystem.Item]
    let picture: (String) -> AnyView

    /// 340 points for one or two pictures, sharing about 680 among more, never under 140.
    private var pictureHeight: CGFloat {
        let pictured = items.filter { $0.picture != nil }.count
        return pictured <= 2 ? 340 : max(680 / CGFloat(pictured), 140)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(totals) { PlayerTotal(total: $0) }
                ForEach(items) { PlayerItem(item: $0, picture: picture, pictureHeight: pictureHeight) }
            }
        }
        .scrollIndicators(.hidden)
        .animation(.easeInOut, value: items)
    }
}

/// A total's name and its bar, or its number where it has no end.
private struct PlayerTotal: View {
    let total: PlayerScreenSubsystem.Total

    var body: some View {
        HStack(spacing: 12) {
            Text(total.name).font(.title2.bold())
            Spacer(minLength: 0)
            if let gauge = total.gauge {
                PointBar(gauge: gauge)
            } else {
                Text("\(total.value)").font(.title2.monospacedDigit().bold())
            }
        }
        .padding(.horizontal, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(total.name)
        .accessibilityValue(total.gauge.map { "\($0.points)/\($0.total)" } ?? "\(total.value)")
        .accessibilityIdentifier("playerScreen.total.\(total.name)")
    }
}

/// Something the GM has revealed, such as an obstacle: the current one is outlined, a finished one checked off.
private struct PlayerItem: View {
    let item: PlayerScreenSubsystem.Item
    let picture: (String) -> AnyView
    /// Large for one or two pictured cards, smaller as more share the screen, which a TV can't scroll.
    var pictureHeight: CGFloat = 340

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // A person or a place the players should picture: large, as a handout is.
            if let path = item.picture {
                picture(path)
                    .frame(maxWidth: .infinity, maxHeight: pictureHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityLabel("Picture of \(item.name)")
            }
            header
            if let gauge = item.gauge { PointBar(gauge: gauge) }
            if !item.text.isEmpty { Text(item.text) }
            ForEach(Array(item.lines.enumerated()), id: \.offset) { _, line in
                Text(line).font(.callout.weight(.semibold))
            }
            ForEach(item.marks) { mark in
                Label(mark.name, systemImage: mark.isDone ? "checkmark.circle.fill" : "circle")
                    .accessibilityValue(mark.isDone ? "Done" : "Not done")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .playerPanel()
        .overlay {
            if item.isCurrent { RoundedRectangle(cornerRadius: 10).stroke(.yellow, lineWidth: 4) }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.title3.bold())
                if !item.label.isEmpty { Text(item.label).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            if item.isDone { Image(systemName: "checkmark.seal.fill").accessibilityLabel("Done") }
        }
    }
}

/// A chase as a row of steps, one per obstacle, with the party's marker and the NPC side's above them.
private struct PlayerChasePath: View {
    let path: PlayerScreenSubsystem.Path

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(-1...path.length, id: \.self) { step in
                    VStack(spacing: 4) {
                        HStack(spacing: 2) {
                            if path.party == step { Image(systemName: "figure.walk").foregroundStyle(.cyan) }
                            if opponentStep == step { Image(systemName: "figure.run").foregroundStyle(.red) }
                        }
                        .font(.title2)
                        .frame(height: 30)
                        stepMark(step)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            if let opponent = path.opponent {
                Text(opponentLine(opponent)).font(.headline).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .playerPanel()
        .animation(.easeInOut, value: path)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chase")
        .accessibilityValue(spokenValue)
        .accessibilityIdentifier("playerScreen.chasePath")
    }

    /// The NPC side's marker, on the first dot when it is further back than that.
    private var opponentStep: Int? { path.opponent.map { max($0, -1) } }

    /// The party's place, then the NPC side's, for VoiceOver.
    private var spokenValue: String {
        let party = path.party >= path.length ? "Past the last obstacle"
            : "Obstacle \(max(path.party, 0) + 1) of \(path.length)"
        return path.opponent.map { "\(party). \(opponentLine($0))" } ?? party
    }

    /// The obstacles are bars, done in full; before the first and past the last are dots.
    @ViewBuilder
    private func stepMark(_ step: Int) -> some View {
        if (0..<path.length).contains(step) {
            Capsule().fill(.white.opacity(step < path.party ? 0.9 : 0.3)).frame(height: 8)
        } else {
            Circle().fill(.white.opacity(0.3)).frame(width: 8, height: 8)
        }
    }

    private func opponentLine(_ opponent: Int) -> String {
        let name = path.opponentName.isEmpty ? "They" : path.opponentName
        let gap = abs(opponent - path.party)
        if gap == 0 { return "\(name): right here" }
        return "\(name): \(gap) \(opponent > path.party ? "ahead" : "behind")"
    }
}

private extension View {
    /// A panel a shade up from the black.
    func playerPanel() -> some View {
        background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
    }
}
