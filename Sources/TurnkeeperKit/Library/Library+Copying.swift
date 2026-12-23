import Foundation

/// Copying what the GM prepared to another place (R3.5f, R3.5g). A copy is a record of its own with a new ID, saved
/// as a new one is, so changing one never changes the other.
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
        var copy = original.asNewRecord()
        copy.scenarioID = scenarioID
        copy.name = Self.freeName(original.name, among: taken)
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

    /// Copies a scenario with what was prepared for it into one of its `copyPlaces`, and returns the copy's ID; nil
    /// when the scenario is gone or the campaign isn't one of them. What an export of the scenario holds comes along:
    /// its encounters at every difficulty, its handouts and its creature notes. What happened at a table (sessions,
    /// fights, reports, kept forms) stays with the original. Custom creatures and pasted art aren't copied, since
    /// every campaign can use them.
    @discardableResult
    mutating func copyScenario(_ id: UUID, to campaignID: UUID) -> UUID? {
        guard let original = scenarios.first(where: { $0.id == id && !$0.isDeleted }),
              copyPlaces(for: original).contains(where: { $0.id == campaignID }) else { return nil }
        var selection = ExportSelection(campaignID: original.campaignID)
        selection.include(.scenario(original), from: self)
        let prepared = exporting(selection)

        let siblings = scenarios(in: campaignID)
        var copy = original.asNewRecord()
        copy.campaignID = campaignID
        copy.name = Self.freeName(original.name, among: Set(siblings.map(\.name)))
        copy.sortIndex = (siblings.map(\.sortIndex).max() ?? 0) + 1
        copy.lastVariantLabel = ""
        save(copy)
        savePrepared(prepared, in: copy.id)
        return copy.id
    }

    /// Saves copies of a scenario's handouts, encounters and creature notes in another scenario. Each card's picture
    /// becomes the copy of its handout.
    private mutating func savePrepared(_ prepared: Library, in scenarioID: UUID) {
        var copiedHandoutIDs: [UUID: UUID] = [:]
        for handout in prepared.handouts {
            var copy = handout.asNewRecord()
            copy.scenarioID = scenarioID
            copiedHandoutIDs[handout.id] = copy.id
            save(copy)
        }
        for encounter in prepared.encounters {
            var copy = encounter.asNewRecord()
            copy.scenarioID = scenarioID
            copy.repointPictures(copiedHandoutIDs)
            save(copy)
        }
        for note in prepared.creatureNotes {
            var copy = note.asNewRecord()
            copy.scenarioID = scenarioID
            save(copy)
        }
    }

    /// The other campaigns of the same game that a scenario can be copied to, by name.
    func copyPlaces(for scenario: Scenario) -> [Campaign] {
        guard let own = activeCampaigns.first(where: { $0.id == scenario.campaignID }) else { return [] }
        return activeCampaigns.filter { $0.id != own.id && $0.game == own.game }
    }

    /// The name, with " 2", " 3" and so on after it when it is taken.
    internal static func freeName(_ name: String, among taken: Set<String>) -> String {
        guard taken.contains(name) else { return name }
        var number = 2
        while taken.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }
}

private extension LibraryRecord {
    /// The record as one of its own: a new ID, never shared with another device and not deleted.
    func asNewRecord() -> Self {
        var copy = self
        copy.id = UUID()
        copy.deletedAt = nil
        copy.sharedVersion = nil
        copy.sharedVersions = nil
        return copy
    }
}

private extension Encounter {
    /// Points each subsystem card's picture at the handout's copy; one without a copy, such as a deleted handout, goes.
    /// The other IDs inside a plan (slots, events, targets, checks) stay as they are: they only have to be unique
    /// within their own encounter.
    mutating func repointPictures(_ copiedIDs: [UUID: UUID]) {
        for variant in variants.indices {
            for target in variants[variant].subsystem?.targets.indices ?? 0..<0 {
                let original = variants[variant].subsystem?.targets[target].pictureHandoutID
                variants[variant].subsystem?.targets[target].pictureHandoutID = original.flatMap { copiedIDs[$0] }
            }
        }
    }
}

/// The scenarios of one campaign that something can be copied to.
public struct CopyPlaces: Identifiable, Sendable {
    public let campaign: Campaign
    public let scenarios: [Scenario]

    public var id: UUID { campaign.id }
}
