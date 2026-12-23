import Foundation

/// Copying what the GM prepared to another place (R3.5f). A copy is a record of its own with a new ID, saved as a new
/// one is, so changing one never changes the other.
public extension Library {
    /// Copies a handout into one of its `copyPlaces` and returns the copy's ID; nil when the handout is gone or the
    /// scenario isn't one of them. The copy shares the image file, which stays for as long as a live handout names it;
    /// a new image gets a new file.
    @discardableResult
    mutating func copyHandout(_ id: UUID, to scenarioID: UUID) -> UUID? {
        guard let original = handouts.first(where: { $0.id == id && !$0.isDeleted }),
              copyPlaces(for: original).contains(where: { $0.scenarios.contains { $0.id == scenarioID } })
        else { return nil }
        let taken = Set(handouts(in: scenarioID).map(\.name))
        var copy = Handout(scenarioID: scenarioID, name: Self.freeName(original.name, among: taken))
        copy.fileName = original.fileName
        copy.byteCount = original.byteCount
        save(copy)
        return copy.id
    }

    /// The other scenarios a handout can be copied to: its own campaign's first, then those of the other campaigns of
    /// the same game, by name. Campaigns without one are left out.
    func copyPlaces(for handout: Handout) -> [CopyPlaces] {
        let ownID = scenarios.first { $0.id == handout.scenarioID }?.campaignID
        guard let own = activeCampaigns.first(where: { $0.id == ownID }) else { return [] }
        let others = activeCampaigns.filter { $0.id != own.id && $0.game == own.game }
        return ([own] + others).compactMap { campaign in
            let places = scenarios(in: campaign.id).filter { $0.id != handout.scenarioID }
            return places.isEmpty ? nil : CopyPlaces(campaign: campaign, scenarios: places)
        }
    }

    /// The name, with " 2", " 3" and so on after it when it is taken.
    internal static func freeName(_ name: String, among taken: Set<String>) -> String {
        guard taken.contains(name) else { return name }
        var number = 2
        while taken.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }
}

/// The scenarios of one campaign that something can be copied to.
public struct CopyPlaces: Identifiable, Sendable {
    public let campaign: Campaign
    public let scenarios: [Scenario]

    public var id: UUID { campaign.id }
}
