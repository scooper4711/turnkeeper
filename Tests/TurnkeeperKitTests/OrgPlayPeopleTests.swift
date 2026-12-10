import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: Who's here? and matching")
struct OrgPlayPeopleTests {
    private let event = UUID()
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("Who's here? offers this event's regulars, then those seen recently, then everyone else, never Me")
    func choicesOrder() {
        var library = Library()
        let regular = PeopleFixture.person("Ben", seatedAt: now.addingTimeInterval(-86_400), at: [event])
        let lastSeen = PeopleFixture.person("Cleo", seatedAt: now.addingTimeInterval(-3_600), at: [event])
        let recent = PeopleFixture.person("Dana", seatedAt: now.addingTimeInterval(-30 * 86_400))
        let stale = PeopleFixture.person("Ed", seatedAt: now.addingTimeInterval(-400 * 86_400))
        let never = PeopleFixture.person("Anna")
        var gone = PeopleFixture.person("Fay", at: [event])
        gone.deletedAt = now
        for person in [regular, lastSeen, recent, stale, never, gone, PeopleFixture.me(at: [event])] {
            library.orgPlayPlayers.append(person)
        }
        let choices = library.whosHereChoices(campaignID: event, search: "", now: now)
        #expect(choices.atThisEvent.map(\.name) == ["Cleo", "Ben"])
        #expect(choices.seenRecently.map(\.name) == ["Dana"])
        #expect(choices.everyoneElse.map(\.name) == ["Anna", "Ed"])
        #expect(choices.all.count == 5)
    }

    @Test("A search finds a player or character name, without case, accents or extra spaces")
    func search() {
        var library = Library()
        library.save(PeopleFixture.person("Zoë", character: "Kyra"))
        library.save(PeopleFixture.person("Ben", character: "Lem  the Bard"))
        #expect(library.whosHereChoices(campaignID: event, search: " zoe ").all.map(\.name) == ["Zoë"])
        #expect(library.whosHereChoices(campaignID: event, search: "LEM THE").all.map(\.name) == ["Ben"])
        #expect(library.whosHereChoices(campaignID: event, search: "kyra").all.map(\.name) == ["Zoë"])
        #expect(library.whosHereChoices(campaignID: event, search: "nobody").all.isEmpty)
    }

    @Test("A typed name finds every person with it, so two of them offer a choice")
    func matchingByName() {
        var library = Library()
        library.save(PeopleFixture.person("Ben", character: "Lem"))
        library.save(PeopleFixture.person("ben ", character: "Valeros"))
        library.save(PeopleFixture.person("Anna"))
        #expect(library.orgPlayPlayers(named: "BEN").count == 2)
        #expect(library.orgPlayPlayers(named: "Anna").map(\.name) == ["Anna"])
        #expect(library.orgPlayPlayers(named: "  ").isEmpty)
    }

    @Test("A person moved in without a player name is listed by their character")
    func displayName() {
        #expect(PeopleFixture.person("", character: "Kyra").displayName == "Kyra")
        #expect(OrgPlayPlayer(name: "").displayName.isEmpty)
    }

    @Test("A person's last character is the one in their newest session, else their last one")
    func lastCharacter() {
        var library = Library()
        var anna = PeopleFixture.person("Anna", character: "Kyra")
        anna.characters.append(OrgPlayCharacter(name: "Seoni", level: 3))
        library.save(anna)
        #expect(library.lastCharacter(of: anna)?.name == "Seoni")
        var session = OrgPlaySession(campaignID: event, scenarioID: UUID(), day: "2026-12-10")
        session.seats = [Seat(player: anna, character: anna.characters[0])]
        library.save(session)
        #expect(library.lastCharacter(of: anna)?.name == "Kyra")
    }
}

enum PeopleFixture {
    static func person(
        _ name: String, character: String = "Kyra", seatedAt: Date? = nil, at events: [UUID] = []
    ) -> OrgPlayPlayer {
        var player = OrgPlayPlayer(name: name)
        player.characters = [OrgPlayCharacter(name: character, level: 3)]
        player.lastSeatedAt = seatedAt
        player.campaignIDs = events
        return player
    }

    static func me(at events: [UUID] = []) -> OrgPlayPlayer {
        var me = person("Me", at: events)
        me.id = OrgPlayPlayer.meID
        me.isMe = true
        return me
    }

    /// A Society event with a scenario for levels 3 to 6, and a session of it.
    static func library() -> (Library, OrgPlaySession) {
        var library = Library()
        let campaign = Campaign(name: "PFS", game: .pathfinder)
        library.save(campaign)
        var scenario = Scenario(campaignID: campaign.id, name: "#7-22")
        scenario.levelRange = "3–6"
        library.save(scenario)
        let session = OrgPlaySession(campaignID: campaign.id, scenarioID: scenario.id, day: "2026-12-10")
        library.save(session)
        return (library, session)
    }
}
