import Bestiary
import FightRules
import Foundation

/// The Bonjour service type of a device sharing its player screen.
public let tableServiceType = "_turnkeeper-table._tcp"

/// The version of the protocol a device speaks. A follower names its own on joining, so it is only sent what it
/// can read. A follower can't read a snapshot with a kind of content, a required field or an enum case it doesn't
/// know, and then reconnects without end: any such change to what is sent needs a new version here and a
/// `downgraded(for:)` for the followers before it.
public enum TableProtocolVersion {
    /// What a follower that names no version speaks.
    public static let first = 1
    /// Subsystems came with version 2.
    public static let subsystems = 2
    public static let current = subsystems
}

/// What a card back needs to be drawn on another device: never a stat block or a number.
public struct TableCard: Codable, Sendable, Hashable {
    public var name: String
    public var game: Game
    /// The creature's traits, which pick the landscape behind it.
    public var traits: [String]
    /// What to ask the sharing device for to get the art; empty when there is none.
    public var artID: String

    public init(name: String, game: Game, traits: [String], artID: String) {
        self.name = name
        self.game = game
        self.traits = traits
        self.artID = artID
    }
}

/// One strip of the initiative order as it is sent to a following device: a `PlayerScreenLine` and its card back.
public struct TableLine: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var magnet: Magnet
    public var isActive: Bool
    public var isDelaying: Bool
    /// Nil from a host whose version has no Dead status.
    public var isDead: Bool?
    /// A `HealthEstimate`, by its name; nil for PCs and allies.
    public var health: String?
    public var card: TableCard?
    /// Its conditions as the player screen shows them. Optional, so a follower from before ignores it and a host
    /// from before sends none: no new protocol version is needed.
    public var conditions: [AppliedCondition]?

    public init(_ line: PlayerScreenLine, card: TableCard?) {
        id = line.id
        name = line.name
        magnet = line.magnet
        isActive = line.isActive
        isDelaying = line.isDelaying
        isDead = line.isDead
        health = line.health?.rawValue
        self.card = card
        // Filtered here too, so a GM's reminder is never on the wire, whatever built the line.
        let shown = line.conditions.filter(\.isShownToPlayers)
        conditions = shown.isEmpty ? nil : shown
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, magnet, isActive, isDelaying, isDead, health, card, conditions
    }

    /// Reads a strip leniently where it may meet something newer: a condition this build can't read is skipped,
    /// rather than losing the strip and so the whole fight.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        magnet = try container.decode(Magnet.self, forKey: .magnet)
        isActive = try container.decode(Bool.self, forKey: .isActive)
        isDelaying = try container.decode(Bool.self, forKey: .isDelaying)
        isDead = try container.decodeIfPresent(Bool.self, forKey: .isDead)
        health = try container.decodeIfPresent(String.self, forKey: .health)
        card = try container.decodeIfPresent(TableCard.self, forKey: .card)
        conditions = container.contains(.conditions) ? try container.lossyArray(forKey: .conditions) : nil
    }

    /// The strip as the player screen draws it.
    public var playerLine: PlayerScreenLine {
        var line = PlayerScreenLine(id: id, name: name, magnet: magnet, isActive: isActive, isDelaying: isDelaying,
                                    health: health.flatMap(HealthEstimate.init(rawValue:)))
        line.isDead = isDead ?? false
        line.conditions = (conditions ?? []).filter(\.isShownToPlayers)
        return line
    }
}

/// What the players are shown at one moment, sent whole to every following device.
public struct TableSnapshot: Codable, Sendable, Equatable {
    public enum Content: Codable, Sendable, Equatable {
        /// No fight or subsystem is open and no handout is on show.
        case waiting
        case fight([TableLine])
        case handout(name: String, artID: String)
        case subsystem(PlayerScreenSubsystem)
    }

    /// Rises with every snapshot a sharing device sends, so a follower can drop one that arrives late.
    public var sequence: Int
    public var content: Content

    public init(sequence: Int = 0, content: Content) {
        self.sequence = sequence
        self.content = content
    }

    /// This snapshot as a follower speaking an older version can read it, under the same number.
    public func downgraded(for version: Int) -> TableSnapshot {
        TableSnapshot(sequence: sequence, content: content.downgraded(for: version))
    }
}

public extension TableSnapshot.Content {
    /// The fight as it is sent: each strip with the card back `card` gives for its key, under the strip's name.
    static func fight(_ fight: PlayerScreenFight, card: (String) -> TableCard?) -> Self {
        .fight(fight.lines.map { line in
            var back = line.creatureKey.isEmpty ? nil : card(line.creatureKey)
            back?.name = line.name
            return TableLine(line, card: back)
        })
    }

    /// The art a follower may ask for: the card backs', the handout's and the shown subsystem cards' pictures.
    var artIDs: Set<String> {
        switch self {
        case .waiting: return []
        case let .subsystem(screen): return Set(screen.items.compactMap(\.picture)).subtracting([""])
        case let .fight(lines): return Set(lines.compactMap(\.card?.artID)).subtracting([""])
        case let .handout(_, artID): return artID.isEmpty ? [] : [artID]
        }
    }

    /// What a follower speaking a version is shown: a subsystem is nothing to one from before them.
    func downgraded(for version: Int) -> Self {
        guard case .subsystem = self, version < TableProtocolVersion.subsystems else { return self }
        return .waiting
    }

    /// The strip whose turn it is.
    var activeLine: TableLine? {
        guard case let .fight(lines) = self else { return nil }
        return lines.first(where: \.isActive)
    }
}

/// Messages between a device sharing its player screen and the devices following it.
///
/// A follower sends `join` with the code shown on the sharing device and its `TableProtocolVersion`, and the sharing
/// device answers `welcome` and the current snapshot, or `refused`. From then on the sharing device sends a snapshot
/// whenever the player screen changes, and a follower asks for the art it doesn't have yet with `needArt`.
public enum TableMessage: Codable, Sendable, Equatable {
    /// The version is nil from a follower that predates it.
    case join(code: String, name: String, version: Int?)
    case welcome
    case refused(reason: String)
    case snapshot(TableSnapshot)
    case needArt(id: String)
    /// The art's image file; empty when the sharing device has none for that ID.
    case art(id: String, image: Data)
}

public enum TableError: Error, LocalizedError, Equatable {
    case refused(String)
    case connectionLost(String)

    public var errorDescription: String? {
        switch self {
        case let .refused(reason): return "Joining failed: \(reason)"
        case let .connectionLost(reason): return "Following the table failed: the connection broke (\(reason))."
        }
    }
}

/// How long a follower waits before trying to reach the sharing device again.
public enum ReconnectDelay {
    /// Half a second after the first failure, doubling to at most five seconds, so a phone coming back from
    /// another app is following again at once and one left open doesn't hammer the network.
    public static func seconds(afterFailures failures: Int) -> Double {
        guard failures > 1 else { return 0.5 }
        return min(0.5 * pow(2, Double(min(failures, 10) - 1)), 5)
    }
}
