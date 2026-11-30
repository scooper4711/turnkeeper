import Foundation
import Network
import Testing
@testable import TurnkeeperKit

@Suite("Sharing a subsystem's player screen")
struct TableSubsystemSharingTests {
    private let content = TableSnapshot.Content.subsystem(subsystemRun().playerScreen)

    @Test("A subsystem's snapshot comes back the same, with no art to ask for and no strip acting")
    func roundTrip() throws {
        let sent = TableSnapshot(sequence: 3, content: content)
        let received = try JSONDecoder().decode(TableSnapshot.self, from: JSONEncoder().encode(sent))
        #expect(received == sent)
        #expect(content.artIDs.isEmpty)
        #expect(content.activeLine == nil)
    }

    @Test("A follower of this version is shown the subsystem")
    func currentFollower() async throws {
        let host = try tableHost()
        let port = try await host.start()
        defer { host.stop() }
        await host.publish(content)
        let follower = tableFollower(port)
        let (events, _) = startFollowing(follower)
        #expect(await events.waitForSnapshots(1) == [TableSnapshot(sequence: 1, content: content)])
        follower.stop()
    }

    @Test("A follower from before subsystems is told to wait, under the same numbers",
          .timeLimit(.minutes(1)), arguments: [nil, TableProtocolVersion.first])
    func olderFollower(version: Int?) async throws {
        let host = try tableHost()
        let port = try await host.start()
        defer { host.stop() }
        await host.publish(content)
        let channel = MessageChannel<TableMessage>(
            connection: NWConnection(to: .hostPort(host: "127.0.0.1", port: port), using: .tcp),
            queue: DispatchQueue(label: "turnkeeper.tests.older-follower"))
        defer { channel.close() }
        try await channel.open()
        try await channel.send(.join(code: "4321", name: "Old phone", version: version))
        #expect(try await channel.receive() == .welcome)
        // The snapshot it joined to, then one published while it follows.
        #expect(try await channel.receive() == .snapshot(TableSnapshot(sequence: 1, content: .waiting)))
        await host.publish(content)
        #expect(try await channel.receive() == .snapshot(TableSnapshot(sequence: 2, content: .waiting)))
    }

    @Test("Only a subsystem is held back from an older follower")
    func downgrade() {
        let handout = TableSnapshot.Content.handout(name: "Map", artID: "Pasted/map.jpg")
        #expect(handout.downgraded(for: TableProtocolVersion.first) == handout)
        #expect(content.downgraded(for: TableProtocolVersion.first) == .waiting)
        #expect(content.downgraded(for: TableProtocolVersion.current) == content)
    }

    @Test("A join from a follower that names no version still reads")
    func joinWithoutVersion() throws {
        let json = Data(#"{"join":{"code":"4321","name":"Phone"}}"#.utf8)
        let message = try JSONDecoder().decode(TableMessage.self, from: json)
        #expect(message == .join(code: "4321", name: "Phone", version: nil))
    }
}
