import Bestiary
import Foundation

/// The GM's own order of one game's campaigns in the sidebar (R3.2c): one record per game, with the same ID on every
/// device, so that two devices change one record and the newer order wins as a whole. It is no field of the campaigns,
/// since a build that doesn't know the field would drop it with its next edit; such a build skips this whole record.
public struct CampaignOrder: LibraryRecord, Hashable {
    public var id: UUID
    /// The campaigns from the top. It can name deleted ones, and ones that haven't arrived on this device yet.
    public var campaignIDs: [UUID] = []
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(game: Game) { id = Self.id(of: game) }

    /// Part of the stored format: every device makes the same ID from this text, so it never changes.
    static func id(of game: Game) -> UUID { UUID(seed: "campaign-order \(game.rawValue)") }
}

public extension Library {
    /// The campaigns as the sidebar lists them: game by game, first those the GM has put in order, then the rest by
    /// name. So a new campaign, or one switched to the other game, comes last in its group.
    var activeCampaigns: [Campaign] {
        Game.allCases.flatMap { game in
            let listed = campaignOrder(of: game).campaignIDs.enumerated().map { ($1, $0) }
            let places = Dictionary(listed) { first, _ in first }
            return campaigns.filter { !$0.isDeleted && $0.game == game }.sorted {
                (places[$0.id] ?? .max, $0.name, $0.id) < (places[$1.id] ?? .max, $1.name, $1.id)
            }
        }
    }

    /// Puts a game's campaigns in the order of `ids`. Listed ones that aren't among them keep their places.
    mutating func reorderCampaigns(_ ids: [UUID], of game: Game) {
        var order = campaignOrder(of: game)
        order.campaignIDs = order.campaignIDs.replacingPlaces(of: ids)
        upsert(order, into: \.campaignOrders)
    }

    private func campaignOrder(of game: Game) -> CampaignOrder {
        campaignOrders.first { $0.id == CampaignOrder.id(of: game) } ?? CampaignOrder(game: game)
    }
}

extension [UUID] {
    /// The list with the IDs in `reordered` put in that order in the places they held; new ones come after.
    func replacingPlaces(of reordered: [UUID]) -> [UUID] {
        let moving = Set(reordered)
        var queue = reordered[...]
        let result = compactMap { id in moving.contains(id) ? queue.popFirst() : id }
        return result + queue
    }
}
