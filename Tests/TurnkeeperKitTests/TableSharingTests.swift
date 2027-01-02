import Bestiary
import Foundation
import Network
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Sharing the player screen")
struct TableSharingTests {
    private func line(_ name: String, key: String = "", isActive: Bool = false) -> PlayerScreenLine {
        PlayerScreenLine(id: UUID(), name: name, magnet: .red, isActive: isActive, isDelaying: false,
                         health: .bloodied, creatureKey: key)
    }

    private func fight(_ names: String...) -> TableSnapshot.Content {
        .fight(names.map { TableLine(line($0), card: nil) })
    }

    /// The names on a snapshot's strips: each `fight` makes strips with IDs of their own.
    private func stripNames(_ snapshot: TableSnapshot?) -> [String] {
        guard case let .fight(lines) = snapshot?.content else { return [] }
        return lines.map(\.name)
    }

    @Test("A strip is sent with what the player screen shows, and comes back the same")
    func lineRoundTrip() throws {
        let original = line("Goblin Warrior 1", key: "goblin-warrior", isActive: true)
        let card = TableCard(name: "Goblin Warrior", game: .pathfinder, traits: ["goblin"], artID: "library:7")
        let sent = TableLine(original, card: card)
        let received = try JSONDecoder().decode(TableLine.self, from: JSONEncoder().encode(sent))
        #expect(received.card == card)
        #expect(received.playerLine.health == .bloodied)
        #expect(received.playerLine.isActive)
        // The creature key stays on the sharing device.
        #expect(received.playerLine.creatureKey.isEmpty)
        let json = String(bytes: try JSONEncoder().encode(sent), encoding: .utf8) ?? ""
        #expect(!json.isEmpty && !json.contains("goblin-warrior"))
    }

    @Test("Conditions go to followers; a strip without any sends no key, and one from an older host reads as none")
    func conditionsTravel() throws {
        var original = line("Goblin Warrior 1")
        original.conditions = [AppliedCondition(slug: "frightened", value: 2), .reminder("secret", at: .startOfTurn)]
        let sent = TableLine(original, card: nil)
        let received = try JSONDecoder().decode(TableLine.self, from: JSONEncoder().encode(sent))
        #expect(received.playerLine.conditions.map(\.slug) == ["frightened"], "a reminder never shows")
        #expect(received.playerLine.conditions.first?.value == 2)
        let plain = String(bytes: try JSONEncoder().encode(TableLine(line("Kyra"), card: nil)), encoding: .utf8) ?? ""
        #expect(!plain.contains("conditions"), "an older follower is sent nothing new")
        let wire = String(bytes: try JSONEncoder().encode(sent), encoding: .utf8) ?? ""
        #expect(!wire.contains("secret"), "a reminder never goes on the wire")
        let id = UUID().uuidString, newer = #"{"slug":"dazzled","id":"\#(UUID().uuidString)","note":"","bogus":1}"#
        let unknown = #"{"id":"\#(UUID().uuidString)","slug":"x","note":"","noteMoment":"midTurn"}"#
        let strip = #""id":"\#(id)","name":"Ogre","magnet":"red","isActive":false,"isDelaying":false"#
        let mixed = "{\(strip),\"conditions\":[\(unknown),\(newer)]}"
        let read = try JSONDecoder().decode(TableLine.self, from: Data(mixed.utf8))
        #expect(read.playerLine.conditions.map(\.slug) == ["dazzled"], "a condition it can't read is skipped")
        let older = #"{"id":"\#(UUID().uuidString)","name":"Wolf","magnet":"red","isActive":false,"isDelaying":false}"#
        #expect(try JSONDecoder().decode(TableLine.self, from: Data(older.utf8)).playerLine.conditions.isEmpty)
    }

    @Test("A fight's strips get a card back only when they have a creature")
    func fightContent() {
        let lines = [line("Wolf", key: "wolf", isActive: true), line("Kyra")]
        let content = TableSnapshot.Content.fight(PlayerScreenFight(lines: lines, activeKey: "wolf")) { key in
            TableCard(name: key.capitalized, game: .pathfinder, traits: [], artID: "art:\(key)")
        }
        guard case let .fight(sent) = content else {
            Issue.record("Expected a fight")
            return
        }
        #expect(sent.map(\.card?.artID) == ["art:wolf", nil])
        #expect(content.activeLine?.name == "Wolf")
        #expect(TableSnapshot.Content.waiting.activeLine == nil)
    }

    @Test("A card back goes out under its strip's name, and the name the GM replaced isn't sent (#73)")
    func namedCreature() throws {
        let lines = [line("Grisk", key: "vampire", isActive: true)]
        let content = TableSnapshot.Content.fight(PlayerScreenFight(lines: lines, activeKey: "vampire")) { _ in
            TableCard(name: "Vampire Count", game: .pathfinder, traits: ["undead"], artID: "art:1")
        }
        #expect(content.activeLine?.card?.name == "Grisk")
        let wire = String(bytes: try JSONEncoder().encode(TableSnapshot(content: content)), encoding: .utf8) ?? ""
        #expect(wire.contains("Grisk") && !wire.contains("Vampire Count"))
    }

    @Test("Reconnecting starts at once and backs off to five seconds", arguments: [
        (1, 0.5), (2, 1.0), (3, 2.0), (4, 4.0), (5, 5.0), (40, 5.0), (0, 0.5)
    ])
    func reconnectDelay(failures: Int, seconds: Double) {
        #expect(ReconnectDelay.seconds(afterFailures: failures) == seconds)
    }

    @Test("A follower gets the current snapshot on joining, then each one published")
    func follows() async throws {
        let names = FollowerNames()
        let host = try tableHost(names: names)
        let port = try await host.start()
        defer { host.stop() }
        await host.publish(fight("Wolf"))
        let follower = tableFollower(port)
        let (events, task) = startFollowing(follower)
        #expect(stripNames(await events.waitForSnapshots(1).last) == ["Wolf"])
        await host.publish(fight("Wolf", "Kyra"))
        #expect(stripNames(await events.waitForSnapshots(2).last) == ["Wolf", "Kyra"])
        #expect(names.value == ["Phone"])
        follower.stop()
        #expect(await task.value != nil)
    }

    @Test("Several devices follow at once, and one that comes back gets the current snapshot")
    func severalFollowersAndReturning() async throws {
        let host = try tableHost()
        let port = try await host.start()
        defer { host.stop() }
        let first = tableFollower(port, name: "One")
        let second = tableFollower(port, name: "Two")
        let (firstEvents, _) = startFollowing(first)
        let (secondEvents, _) = startFollowing(second)
        await host.publish(fight("Wolf"))
        #expect(await firstEvents.waitForSnapshots(1).count == 1)
        #expect(await secondEvents.waitForSnapshots(1).count == 1)

        // The first device goes to another app, missing a turn, and comes back with a new connection.
        first.stop()
        await host.publish(fight("Kyra"))
        let back = tableFollower(port, name: "One")
        let (backEvents, _) = startFollowing(back)
        #expect(stripNames(await backEvents.waitForSnapshots(1).last) == ["Kyra"])
        #expect(stripNames(await secondEvents.waitForSnapshots(2).last) == ["Kyra"])
        back.stop()
        second.stop()
    }

    @Test("Art on show is sent when a follower asks for it; anything else comes back empty")
    func art() async throws {
        let host = try tableHost(art: ["library:7": Data([1, 2, 3]), "../library.json": Data([9])])
        let port = try await host.start()
        defer { host.stop() }
        let follower = tableFollower(port)
        let (events, _) = startFollowing(follower)
        let card = TableCard(name: "Wolf", game: .pathfinder, traits: [], artID: "library:7")
        let noArt = TableCard(name: "Bat", game: .pathfinder, traits: [], artID: "library:8")
        await host.publish(.fight([TableLine(line("Wolf"), card: card), TableLine(line("Bat"), card: noArt)]))
        _ = await events.waitForSnapshots(1)
        await follower.requestArt("library:7")
        // On show, but the sharing device has no picture for it.
        await follower.requestArt("library:8")
        // Not on show: a file the follower has no business with.
        await follower.requestArt("../library.json")
        let art = await events.waitForArt(3)
        #expect(art == [.art(id: "library:7", image: Data([1, 2, 3])), .art(id: "library:8", image: Data()),
                        .art(id: "../library.json", image: Data())])
        follower.stop()
    }

    @Test("The art that can be asked for is the card backs' and the handout's")
    func artOnShow() {
        let card = TableCard(name: "Wolf", game: .pathfinder, traits: [], artID: "library:7")
        let plain = TableCard(name: "Kyra", game: .pathfinder, traits: [], artID: "")
        let lines = [TableLine(line("Wolf"), card: card), TableLine(line("Kyra"), card: plain),
                     TableLine(line("Ezren"), card: nil)]
        let fight = TableSnapshot.Content.fight(lines)
        #expect(fight.artIDs == ["library:7"])
        #expect(TableSnapshot.Content.handout(name: "Map", artID: "Pasted/map.jpg").artIDs == ["Pasted/map.jpg"])
        #expect(TableSnapshot.Content.handout(name: "Map", artID: "").artIDs.isEmpty)
        #expect(TableSnapshot.Content.waiting.artIDs.isEmpty)
    }

    @Test("A wrong code is refused, and the device isn't counted as following")
    func wrongCode() async throws {
        let names = FollowerNames()
        let host = try tableHost(names: names)
        let port = try await host.start()
        defer { host.stop() }
        let (_, task) = startFollowing(tableFollower(port, code: "0000"))
        guard case .refused = await task.value else {
            Issue.record("Expected a refusal")
            return
        }
        #expect(names.value.isEmpty)
    }

    @Test("Stopping the sharing device ends the follower's connection as lost, not refused")
    func hostStops() async throws {
        let host = try tableHost()
        let port = try await host.start()
        let (events, task) = startFollowing(tableFollower(port))
        await host.publish(.waiting)
        _ = await events.waitForSnapshots(1)
        host.stop()
        guard case .connectionLost = await task.value else {
            Issue.record("Expected a lost connection")
            return
        }
    }

    @Test("A follower can't send the sharing device more than a request's worth")
    func incomingLimit() {
        var buffer = Data([0x00, 0x02, 0x00, 0x00])
        #expect(throws: ChannelError.self) {
            try MessageFraming.next(TableMessage.self, from: &buffer, limit: TableHost.incomingLimit)
        }
    }

    @Test("Messages survive framing, even when they arrive in pieces")
    func framing() throws {
        let data = try MessageFraming.encode(TableMessage.refused(reason: "nope"))
        var buffer = Data(data.prefix(3))
        #expect(try MessageFraming.next(TableMessage.self, from: &buffer) == nil)
        buffer.append(data.dropFirst(3))
        guard case let .refused(reason) = try MessageFraming.next(TableMessage.self, from: &buffer) else {
            Issue.record("Expected a refusal")
            return
        }
        #expect(reason == "nope")
        #expect(buffer.isEmpty)
    }

    @Test("Oversized frames are refused")
    func oversized() {
        var buffer = Data([0xFF, 0xFF, 0xFF, 0xFF])
        #expect(throws: ChannelError.self) { try MessageFraming.next(TableMessage.self, from: &buffer) }
    }

    @Test("Pairing codes have four digits and ignore spaces when entered")
    func codes() {
        var generator = SystemRandomNumberGenerator()
        let code = PairingCode.make(using: &generator)
        #expect(code.count == 4 && code.allSatisfy(\.isNumber))
        #expect(PairingCode.matches("12 34", "1234"))
        #expect(!PairingCode.matches("1235", "1234"))
    }

    @Test("Errors say what failed")
    func errors() {
        #expect(TableError.refused("the code doesn't match.").errorDescription?.hasPrefix("Joining failed") == true)
        #expect(TableError.connectionLost("reset").errorDescription?.contains("reset") == true)
        #expect(TablePeer(name: "GM's iPad").id == "GM's iPad")
    }
}
