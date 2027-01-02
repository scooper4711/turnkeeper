import Foundation
import TurnkeeperKit

/// The demo's session, ready to run and to report: the event's players from People have sat down.
public enum DemoSession {
    private static let names = ["Robin", "Kim", "Charlie", "Noor", "Jules", "Toni", "Ellis", "Sascha", "Andrea", "Dani"]

    /// Names the people who have no name yet, as a GM would have.
    public static func namePeople(in library: inout Library) {
        let unnamed = library.orgPlayPlayers.filter { !$0.isDeleted && !$0.isMe && $0.name.isEmpty }
            .sorted { $0.societyID < $1.societyID }
        for (person, name) in zip(unnamed, names) {
            var named = person
            named.name = name
            library.save(named)
        }
    }

    /// Starts a session of a scenario and seats up to six people who have a character, each on their first. The GM's
    /// own card stays out.
    @discardableResult
    public static func start(of scenario: Scenario, in library: inout Library) -> OrgPlaySession {
        var session = OrgPlaySession.starting(campaignID: scenario.campaignID, scenarioID: scenario.id)
        library.save(session)
        let people = library.orgPlayPlayers.filter {
            !$0.isDeleted && !$0.isMe && $0.campaignIDs.contains(scenario.campaignID)
        }
        for person in people.sorted(by: { $0.societyID < $1.societyID }).prefix(6) {
            guard let character = person.characters.first else { continue }
            library.seat(Seating(player: person, character: character, level: character.level), in: &session)
        }
        return session
    }
}
