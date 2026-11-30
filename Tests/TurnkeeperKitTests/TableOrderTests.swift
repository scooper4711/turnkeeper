import Foundation
import Network
import Testing
@testable import TurnkeeperKit

@Suite("The order a table's snapshots go out in", .timeLimit(.minutes(1)))
struct TableOrderTests {
    @Test("A device that joins as the GM changes something is welcomed before it is sent anything")
    func welcomeComesFirst() async throws {
        let joined = AsyncStream.makeStream(of: Void.self)
        let published = DispatchSemaphore(value: 0)
        // Holds the host where it has just counted the newcomer, until a change has gone out.
        let host = try TableHost(name: nil, code: "4321", art: { _ in nil }, followersChanged: { names in
            guard !names.isEmpty else { return }
            joined.continuation.yield()
            _ = published.wait(timeout: .now() + 5)
        })
        let port = try await host.start()
        defer { host.stop() }
        await host.publish(.waiting)

        let channel = MessageChannel<TableMessage>(
            connection: NWConnection(to: .hostPort(host: "127.0.0.1", port: port), using: .tcp),
            queue: DispatchQueue(label: "turnkeeper.tests.newcomer"))
        defer { channel.close() }
        try await channel.open()
        try await channel.send(.join(code: "4321", name: "Phone", version: TableProtocolVersion.current))
        for await _ in joined.stream { break }
        await host.publish(.handout(name: "Map", artID: "Pasted/map.jpg"))
        published.signal()
        #expect(try await channel.receive() == .welcome)
    }

    @Test("Changes shown in quick succession arrive in order, and followers end on the last one")
    func quickChangesKeepTheirOrder() async throws {
        let host = try tableHost()
        let port = try await host.start()
        defer { host.stop() }
        let follower = tableFollower(port)
        let (events, _) = startFollowing(follower)
        defer { follower.stop() }
        await host.publish(.waiting)
        _ = await events.waitForSnapshots(1)
        let contents = (1...500).map { TableSnapshot.Content.handout(name: "\($0)", artID: "") }
        for content in contents { host.show(content) }
        let received = await events.waitForSnapshot(showing: contents[499])
        #expect(received.last?.content == contents[499])
        let places = received.dropFirst().compactMap { contents.firstIndex(of: $0.content) }
        #expect(places == places.sorted())
    }
}
