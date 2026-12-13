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

    @Test("People seated at the same time, or never, are offered by name")
    func choicesTieBreak() {
        let anna = PeopleFixture.person("Anna", at: [event])
        let ben = PeopleFixture.person("Ben", at: [event])
        #expect(Library.seatedLastFirst(anna, ben) && !Library.seatedLastFirst(ben, anna))
        let seated = PeopleFixture.person("Zed", seatedAt: now, at: [event])
        #expect(Library.seatedLastFirst(seated, anna))
    }

    @Test("Who's here? for a session keeps offering the people seated in it, with the event's regulars, never Me")
    func choicesForSession() {
        var (library, session) = PeopleFixture.library()
        let anna = PeopleFixture.person("Anna")
        let ben = PeopleFixture.person("Ben")
        library.save(anna)
        library.save(ben)
        library.orgPlayPlayers.append(PeopleFixture.me(at: [session.campaignID]))
        library.seat(Seating(player: anna, character: anna.characters[0], level: 3), in: &session)
        let choices = library.whosHereChoices(in: session, search: "")
        #expect(choices.atThisEvent.map(\.name) == ["Anna"] && choices.everyoneElse.map(\.name) == ["Ben"])
        #expect(session.seatedPlayerIDs == [anna.id])
        #expect(library.whosHereChoices(in: session, search: "ben").all.map(\.name) == ["Ben"])
        #expect(choices == library.whosHereChoices(campaignID: session.campaignID, search: ""))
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

    @Test("A person's last character of a game is their newest seat of that game, else their last one of it")
    func lastCharacterOfAGame() {
        var library = Library()
        var anna = PeopleFixture.person("Anna", character: "Kyra")
        anna.characters[0].characterNumber = "2003"
        anna.characters += [CharacterGameTests.character("Zemir", number: "2701"),
                            CharacterGameTests.character("Lini", number: "2004"),
                            CharacterGameTests.character("Obo", number: "2702")]
        library.save(anna)
        #expect(library.lastCharacter(of: anna, in: .pathfinder)?.name == "Lini")
        #expect(library.lastCharacter(of: anna, in: .starfinder)?.name == "Obo")
        var session = OrgPlaySession(campaignID: event, scenarioID: UUID(), day: "2026-12-10")
        session.seats = [Seat(player: anna, character: anna.characters[0]),
                         Seat(player: anna, character: anna.characters[1])]
        library.save(session)
        #expect(library.lastCharacter(of: anna, in: .pathfinder)?.name == "Kyra")
        #expect(library.lastCharacter(of: anna, in: .starfinder)?.name == "Zemir")
    }

    @Test("An iconic played at the newest session isn't a person's last character: their own one before it is")
    func lastCharacterSkipsAnIconic() {
        var library = Library()
        var anna = PeopleFixture.person("Anna", character: "Kyra")
        var amiri = OrgPlayCharacter(name: "Amiri", level: 3)
        amiri.link = CharacterLink(source: .pregen, characterID: "amiri", game: .pathfinder)
        anna.characters.append(amiri)
        library.save(anna)
        var session = OrgPlaySession(campaignID: event, scenarioID: UUID(), day: "2026-12-10")
        session.seats = [Seat(player: anna, character: amiri)]
        library.save(session)
        #expect(library.lastCharacter(of: anna, in: .pathfinder)?.name == "Kyra")
        // Someone who has only ever played an iconic has no character to be offered on.
        var ben = PeopleFixture.person("Ben", character: "Amiri")
        ben.characters[0].link = amiri.link
        library.save(ben)
        #expect(library.lastCharacter(of: ben, in: .pathfinder) == nil)
    }

    @Test("A person with no character of a game has no last one for it; one without a number counts for both")
    func lastCharacterOfAnotherGame() {
        var library = Library()
        var ben = PeopleFixture.person("Ben", character: "Zemir")
        ben.characters[0].characterNumber = "2701"
        library.save(ben)
        #expect(library.lastCharacter(of: ben, in: .pathfinder) == nil)
        #expect(library.lastCharacter(of: ben, in: .starfinder)?.name == "Zemir")
        let cleo = PeopleFixture.person("Cleo", character: "Merisiel")
        #expect(library.lastCharacter(of: cleo, in: .pathfinder)?.name == "Merisiel")
        #expect(library.lastCharacter(of: cleo, in: .starfinder)?.name == "Merisiel")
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
