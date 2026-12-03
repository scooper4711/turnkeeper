import Foundation

/// What the players are shown of a subsystem: the round, who has acted, the totals the GM shows and what the GM has
/// revealed. Never a player's name, a GM note or a threshold's note.
public struct PlayerScreenSubsystem: Codable, Sendable, Hashable {
    public struct Player: Codable, Sendable, Hashable, Identifiable {
        public var id: UUID
        public var name: String
        public var hasActed: Bool
        /// Where the player is, such as an infiltration's objective; empty when there is nothing to say.
        public var note = ""
    }

    public struct Total: Codable, Sendable, Hashable, Identifiable {
        public var id: UUID
        public var name: String
        public var value: Int
        public var gauge: PointGauge?
    }

    /// A player on an individual obstacle, and whether they have overcome it.
    public struct Mark: Codable, Sendable, Hashable, Identifiable {
        public var id: UUID
        public var name: String
        public var isDone: Bool
    }

    public struct Item: Codable, Sendable, Hashable, Identifiable {
        public var id: UUID
        public var name: String
        /// Such as "Level 1".
        public var label: String
        public var text: String
        /// The checks and facts to show, ready to read.
        public var lines: [String]
        public var gauge: PointGauge?
        public var marks: [Mark] = []
        public var isCurrent = false
        public var isDone = false
        /// Its picture's art path (a handout's image), for the screen to show and a follower to ask for; optional,
        /// so a following device's older JSON still reads.
        public var picture: String?
    }

    /// A chase's obstacles and where each side is.
    public struct Path: Codable, Sendable, Hashable {
        public var length: Int
        public var party: Int
        public var opponent: Int?
        public var opponentName: String
    }

    public var kind: SubsystemKind
    public var round: Int
    public var roundLimit: Int?
    public var roundLength: String
    public var players: [Player]
    public var totals: [Total]
    public var items: [Item]
    public var path: Path?

    public var roundTitle: RoundTitle {
        RoundTitle(round: round, limit: roundLimit, length: roundLength)
    }
}

public extension SubsystemRun {
    /// The subsystem for the player screen, without pictures.
    var playerScreen: PlayerScreenSubsystem { playerScreen(picturePath: { _ in nil }) }

    /// The subsystem for the player screen, each card's picture found from its handout by `picturePath`.
    func playerScreen(picturePath: (UUID) -> String?) -> PlayerScreenSubsystem {
        infiltrationScreen(PlayerScreenSubsystem(
            kind: plan.kind, round: round, roundLimit: plan.roundLimit, roundLength: plan.roundLength,
            players: present.map { .init(id: $0.id, name: $0.name, hasActed: hasActed($0.id)) },
            totals: plan.tracks.filter(\.isShownToPlayers).map { track in
                .init(id: track.id, name: track.name, value: points(at: .track(track.id)),
                      gauge: gauge(for: track).map(Self.withoutMarks))
            } + edgeTotal,
            items: plan.targets.filter { revealed.contains($0.id) && !skipped.contains($0.id) }.map { target in
                var item = playerItem(target)
                item.picture = target.pictureHandoutID.flatMap(picturePath)
                return item
            },
            path: chasePath))
    }

    /// Where each side is in a chase; the NPC side only when there is one.
    private var chasePath: PlayerScreenSubsystem.Path? {
        guard let chase = plan.chase, plan.kind == .chase else { return nil }
        return PlayerScreenSubsystem.Path(
            length: chaseStep(at: plan.targets.count), party: chaseStep(at: partyPosition),
            opponent: chase.style == .beatTheClock ? nil : chaseStep(at: opponentPosition),
            opponentName: chase.opponentName)
    }

    private func playerItem(_ target: SubsystemTarget) -> PlayerScreenSubsystem.Item {
        PlayerScreenSubsystem.Item(
            id: target.id, name: target.name, label: target.level.map { "Level \($0)" } ?? "", text: target.text,
            lines: plan.kind == .research ? uncovered(of: target).map(\.note)
                : shownChecks(of: target).map(playerLine) + revealedFacts(of: target),
            gauge: plan.showsPointsToPlayers ? gauge(for: target).map(Self.withoutMarks) : nil,
            isCurrent: plan.kind == .chase && currentObstacle?.id == target.id,
            isDone: resolved.contains(target.id))
    }

    /// An obstacle's checks are printed for all to see; an NPC's Influence skills only once the players discover
    /// them.
    private func shownChecks(of target: SubsystemTarget) -> [CheckOption] {
        guard target.npc != nil else { return target.checks }
        return target.checks.filter { revealed.contains($0.id) }
    }

    /// An NPC's resistances, weaknesses and biases the players have discovered, as "Weakness: Old songs".
    private func revealedFacts(of target: SubsystemTarget) -> [String] {
        (target.npc?.facts ?? []).filter { revealed.contains($0.id) }.map { "\($0.kind.title): \($0.text)" }
    }

    /// "DC 15 Acrobatics or Athletics to weave or push through", without the DC unless the GM shows DCs.
    private func playerLine(_ check: CheckOption) -> String {
        guard !plan.showsDCsToPlayers else { return CheckOptionParser.text(for: [check]) }
        var shown = check
        shown.dc = nil
        // A line the parser kept whole has its DCs in its words.
        shown.skills = CheckOptionParser.withoutDCs(check.skills)
        shown.note = CheckOptionParser.withoutDCs(check.note)
        return CheckOptionParser.text(for: [shown])
    }

    /// Thresholds stay the GM's.
    private static func withoutMarks(_ gauge: PointGauge) -> PointGauge {
        PointGauge(points: gauge.points, total: gauge.total, warning: gauge.warning)
    }
}
