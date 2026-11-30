import Foundation
import Network
@testable import TurnkeeperKit

/// A sharing device that listens without advertising.
func tableHost(code: String = "4321", art: [String: Data] = [:],
               names: FollowerNames = FollowerNames()) throws -> TableHost {
    try TableHost(name: nil, code: code, art: { art[$0] }, followersChanged: { names.set($0) })
}

func tableFollower(_ port: NWEndpoint.Port, code: String = "4321", name: String = "Phone") -> TableFollower {
    TableFollower(endpoint: .hostPort(host: "127.0.0.1", port: port), code: code, name: name)
}

/// Follows in the background and collects what arrives.
func startFollowing(_ follower: TableFollower) -> (TableEvents, Task<TableError?, Never>) {
    let events = TableEvents()
    let task = Task { () -> TableError? in
        do {
            try await follower.follow { await events.add($0) }
        } catch {
            return error as? TableError
        }
    }
    return (events, task)
}

/// What a follower was sent, in order.
actor TableEvents {
    private var events: [TableFollower.Event] = []

    func add(_ event: TableFollower.Event) {
        events.append(event)
    }

    private var snapshots: [TableSnapshot] {
        events.compactMap { if case let .snapshot(snapshot) = $0 { snapshot } else { nil } }
    }

    private var art: [TableFollower.Event] {
        events.filter { if case .art = $0 { true } else { false } }
    }

    /// The snapshots so far, once there are `count` of them (or after five seconds).
    func waitForSnapshots(_ count: Int) async -> [TableSnapshot] {
        for _ in 0..<250 where snapshots.count < count { try? await Task.sleep(for: .milliseconds(20)) }
        return snapshots
    }

    /// The snapshots so far, once the newest shows this content (or after five seconds).
    func waitForSnapshot(showing content: TableSnapshot.Content) async -> [TableSnapshot] {
        for _ in 0..<250 where snapshots.last?.content != content { try? await Task.sleep(for: .milliseconds(20)) }
        return snapshots
    }

    func waitForArt(_ count: Int) async -> [TableFollower.Event] {
        for _ in 0..<250 where art.count < count { try? await Task.sleep(for: .milliseconds(20)) }
        return art
    }
}

/// The followers' names, as the sharing device last reported them.
final class FollowerNames: @unchecked Sendable {
    private let lock = NSLock()
    private var names: [String] = []

    var value: [String] { lock.withLock { names } }

    func set(_ names: [String]) {
        lock.withLock { self.names = names }
    }
}
