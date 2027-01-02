import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Library and merging")
struct LibraryTests {
    private func plannedLibrary() -> (Library, Encounter) {
        var library = Library()
        let campaign = Campaign(name: "PFS Season 7", game: .pathfinder)
        let scenario = Scenario(campaignID: campaign.id, name: "#7-03", variantLabels: ["10–12 CP", "16–18 CP"])
        let encounter = Encounter(scenarioID: scenario.id, name: "A: Docks")
        library.save(campaign)
        library.save(scenario)
        library.save(encounter)
        return (library, encounter)
    }

    /// The library as the other device would have it after a transfer.
    private func transferred(_ library: Library) throws -> Library {
        let package = LibraryPackage(library: library, bestiaryRevision: "abc")
        var received = Library()
        _ = LibraryMerger.merge(try LibraryPackage.decode(package.encoded()).library, into: &received)
        return received
    }

    @Test("The remembered campaign is chosen while it's active; otherwise the first one is")
    func preferredCampaign() {
        var library = Library()
        let pathfinder = Campaign(name: "Pathfinder Society", game: .pathfinder)
        var starfinder = Campaign(name: "Starfinder Society", game: .starfinder)
        library.save(pathfinder)
        library.save(starfinder)
        #expect(library.activeCampaign(preferring: starfinder.id)?.id == starfinder.id)
        #expect(library.activeCampaign(preferring: nil)?.id == pathfinder.id)
        #expect(library.activeCampaign(preferring: UUID())?.id == pathfinder.id)
        starfinder.deletedAt = Date()
        library.save(starfinder)
        #expect(library.activeCampaign(preferring: starfinder.id)?.id == pathfinder.id)
        #expect(Library().activeCampaign(preferring: starfinder.id) == nil)
    }

    @Test("New records are added, and a package round-trips exactly")
    func added() throws {
        let (library, _) = plannedLibrary()
        let received = try transferred(library)
        #expect(received.encounters.map(\.id) == library.encounters.map(\.id))
        #expect(received.encounters[0].modifiedAt == library.encounters[0].modifiedAt)
        #expect(received.encounters[0].sharedVersion == library.encounters[0].modifiedAt)
    }

    @Test("A change made on one side fast-forwards the other, without a conflict copy")
    func fastForward() throws {
        let (mac, encounter) = plannedLibrary()
        var ipad = try transferred(mac)
        var edited = ipad.encounters[0]
        edited.notes = "Ambush from the water"
        ipad.save(edited)
        var macAfter = mac
        let summary = LibraryMerger.merge(ipad, into: &macAfter)
        #expect(summary.updated == 1)
        #expect(summary.added + summary.deleted + summary.conflicts == 0)
        #expect(macAfter.encounters.first { $0.id == encounter.id }?.notes == "Ambush from the water")
    }

    @Test("Edits on both sides keep the newer and a conflict copy of the other")
    func conflict() throws {
        var (mac, encounter) = plannedLibrary()
        var ipad = try transferred(mac)
        var onMac = mac.encounters[0]
        onMac.notes = "Mac notes"
        mac.save(onMac)
        var onIPad = ipad.encounters[0]
        onIPad.notes = "iPad notes"
        ipad.save(onIPad)
        let summary = LibraryMerger.merge(ipad, into: &mac)
        #expect(summary.conflicts == 1)
        let names = mac.encounters(in: encounter.scenarioID).map(\.name)
        #expect(names.sorted() == ["A: Docks", "A: Docks (conflict copy)"])
        #expect(mac.encounters.first { $0.id == encounter.id }?.notes == "iPad notes")
    }

    @Test("A sheet refreshed on one device survives the party being edited on the other, in both directions")
    func refreshedSheetSurvivesPartyEdit() throws {
        var mac = Library()
        var party = Party(campaignID: UUID(), name: "Gargul", level: 2)
        var varielle = PartyMember(name: "Varielle")
        varielle.link = CharacterLink(source: .demiplane, characterID: "varielle", game: .starfinder,
                                      fetchedAt: Date(timeIntervalSinceNow: -3600))
        varielle.sheet = Creature(key: "", name: "Varielle", game: .starfinder)
        party.members = [varielle, PartyMember(name: "Eagan")]
        mac.save(party)
        var ipad = try transferred(mac)
        var refreshed = ipad.parties[0]
        var sheet = Creature(key: "", name: "Varielle", game: .starfinder)
        sheet.defenses.armorClass = 17
        _ = refreshed.apply(sheet, link: CharacterLink(source: .demiplane, characterID: "varielle", game: .starfinder),
                            to: varielle.id)
        ipad.save(refreshed)
        var edited = mac.parties[0]
        edited.members[1].isAway = true
        edited.modifiedAt = Date(timeIntervalSinceNow: 60)  // The Mac's edit is the newer one.
        mac.parties[0] = edited
        let (macBefore, ipadBefore) = (mac, ipad)  // Each device sends the other its library as it was.
        #expect(LibraryMerger.merge(ipadBefore, into: &mac).conflicts == 0)
        _ = LibraryMerger.merge(macBefore, into: &ipad)
        for library in [mac, ipad] {
            #expect(library.parties[0].members[0].sheet?.defenses.armorClass == 17)
            #expect(library.parties[0].members[1].isAway)
            #expect(library.parties[0].modifiedAt == edited.modifiedAt)
        }
        #expect(mac.parties == ipad.parties)
    }

    @Test("Deletions carry across")
    func deletion() throws {
        let (mac, encounter) = plannedLibrary()
        var ipad = try transferred(mac)
        ipad.deleteEncounter(encounter.id)
        var macAfter = mac
        #expect(LibraryMerger.merge(ipad, into: &macAfter).deleted == 1)
        #expect(macAfter.encounters(in: encounter.scenarioID).isEmpty)
    }

    @Test("Deleting a campaign marks everything in it deleted")
    func cascade() {
        var (library, _) = plannedLibrary()
        library.deleteCampaign(library.campaigns[0].id)
        #expect(library.activeCampaigns.isEmpty)
        #expect(library.encounters.allSatisfy { $0.isDeleted })
    }

    @Test("A package from a newer format is refused")
    func newerFormat() throws {
        var package = LibraryPackage(library: Library(), bestiaryRevision: "")
        package.format = 99
        let data = try package.encoded()
        #expect(throws: LibraryError.newerFormat(99)) { try LibraryPackage.decode(data) }
    }

    @Test("A file is written in the old format unless it holds a subsystem, which older versions refuse")
    func packageFormat() throws {
        var library = Library()
        var encounter = Encounter(scenarioID: UUID(), name: "A. Docks")
        library.save(encounter)
        #expect(LibraryPackage(library: library, bestiaryRevision: "").format == 1)
        encounter.subsystemKind = .chase
        library.save(encounter)
        let package = LibraryPackage(library: library, bestiaryRevision: "")
        #expect(package.format == 2)
        let read = try LibraryPackage.decode(try package.encoded())
        #expect(read.library.encounters[0].subsystemKind == .chase)
        var newer = package
        newer.format = LibraryPackage.currentFormat + 1
        #expect(throws: LibraryError.newerFormat(LibraryPackage.currentFormat + 1)) {
            try LibraryPackage.decode(try newer.encoded())
        }
        var scenario = Scenario(campaignID: UUID(), name: "#6-04: An Enkindled Carnival")
        scenario.coverURL = URL(string: "https://paizo.com/image/cover.jpg")
        library.save(scenario)
        #expect(LibraryPackage(library: library, bestiaryRevision: "").format == 3)
    }

    @Test("Custom creatures are found by key and outlive the campaign they were made in")
    func customCreatures() throws {
        var (library, _) = plannedLibrary()
        let campaign = library.campaigns[0]
        let custom = CustomCreature(campaignID: campaign.id, game: .pathfinder, name: "Gwibble")
        library.save(custom)
        #expect(library.customCreature(key: custom.key)?.creature.name == "Gwibble")
        #expect(CustomCreature.isCustomKey(custom.key))
        library.deleteCampaign(campaign.id)
        #expect(library.customCreature(key: custom.key) != nil, "it outlives the campaign it was made in")
    }

    @Test("A library missing newer kinds of records, or with an unreadable record, still loads")
    func lenientLoading() throws {
        let saved = #"{"campaigns":[{"id":"5A1C3A2E-0000-4000-8000-000000000003","name":"Old","game":"pf2e","#
            + #""modifiedAt":0},{"broken":true}],"parties":[]}"#
        let library = try JSONDecoder().decode(Library.self, from: Data(saved.utf8))
        #expect(library.campaigns.map(\.name) == ["Old"])
        #expect(library.customCreatures.isEmpty && library.sessions.isEmpty)
    }

    @Test("A screen saving its old copy as it closes doesn't bring a deleted record back")
    func staleSaveAfterDelete() throws {
        var (library, encounter) = plannedLibrary()
        let campaign = library.campaigns[0]
        let staleScenario = library.scenarios[0]
        library.deleteCampaign(campaign.id)
        let deleted = library.scenarios[0]

        library.save(staleScenario)
        library.save(encounter)

        #expect(library.scenarios[0] == deleted)
        #expect(library.encounters.first { $0.id == encounter.id }?.isDeleted == true)
    }

    @Test("Saving art again under its own ID keeps it, and retires the subject's other art")
    func resavedCustomArt() throws {
        var library = Library()
        let old = CustomArt(subject: "goblin", fileName: "old.png", byteCount: 1)
        let new = CustomArt(subject: "goblin", fileName: "new.png", byteCount: 1)
        library.save(old)
        library.save(new)
        library.save(new)
        #expect(library.customArt(for: "goblin")?.id == new.id)
        #expect(library.customArt.first { $0.id == old.id }?.isDeleted == true)
    }

    @Test("Copying a variant gives new slot IDs")
    func copyVariant() {
        var encounter = Encounter(scenarioID: UUID(), name: "B")
        var low = EncounterVariant(label: "Low")
        low.slots = [EncounterSlot(creatureKey: "goblin")]
        encounter.setVariant(low)
        encounter.copyVariant(from: "Low", to: "High")
        #expect(encounter.variant("High").slots.map(\.creatureKey) == ["goblin"])
        #expect(encounter.variant("High").slots[0].id != low.slots[0].id)
    }

    @Test("A copied variant's events name its own creatures, not the original's (#421)")
    func copyVariantWithEvents() {
        var encounter = Encounter(scenarioID: UUID(), name: "B")
        var low = EncounterVariant(label: "Low")
        low.slots = [EncounterSlot(creatureKey: "goblin"), EncounterSlot(creatureKey: "dog")]
        let (goblin, dog, removed) = (low.slots[0].id, low.slots[1].id, UUID())
        low.events = [EventTrigger.turnStart(slotID: goblin), .turnEnd(slotID: dog), .turnStart(slotID: removed),
                      .initiative(15)].map { EncounterEvent(label: "Event", trigger: $0) }
        low.events[3].bringsInSlotIDs = [dog, removed]
        encounter.setVariant(low)
        encounter.copyVariant(from: "Low", to: "High")

        let high = encounter.variant("High")
        #expect(high.events.map(\.trigger) == [.turnStart(slotID: high.slots[0].id), .turnEnd(slotID: high.slots[1].id),
                                               .turnStart(slotID: removed), .initiative(15)])
        #expect(high.events[3].bringsInSlotIDs == [high.slots[1].id, removed])
        #expect(Set(high.events.map(\.id)).isDisjoint(with: low.events.map(\.id)))
        #expect(encounter.variant("Low") == low)
    }
}

@Suite("Change clock")
struct ChangeClockTests {
    @Test("Stamps always move forward, even in quick succession")
    func increasing() {
        let stamps = (0..<1000).map { _ in ChangeClock.now() }
        #expect(zip(stamps, stamps.dropFirst()).allSatisfy { $0 < $1 })
    }
}
