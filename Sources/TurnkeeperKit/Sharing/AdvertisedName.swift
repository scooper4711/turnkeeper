import Foundation
import Network

/// The name a table is advertised under once Bonjour has registered it. Bonjour keeps names unique on the network:
/// when another device already has the name asked for, this one gets another, such as "iPad (2)". So only this name
/// reaches this device's own table, while the device's name can reach another device that shares it (#263).
final class AdvertisedName: @unchecked Sendable {
    private let lock = NSLock()
    private var name: String?
    private var isFinished = false
    private var waiting: [CheckedContinuation<String?, Never>] = []

    /// The registered name, waiting for Bonjour to register it; nil when the table stopped or failed first.
    func value() async -> String? {
        await withCheckedContinuation { continuation in
            lock.lock()
            defer { lock.unlock() }
            if let name { return continuation.resume(returning: name) }
            if isFinished { return continuation.resume(returning: nil) }
            waiting.append(continuation)
        }
    }

    /// Takes the name from a registration, the newest when Bonjour renames the table later.
    func update(_ change: NWListener.ServiceRegistrationChange) {
        guard let registered = Self.name(of: change) else { return }
        lock.lock()
        name = registered
        let resumed = waiting
        waiting = []
        lock.unlock()
        resumed.forEach { $0.resume(returning: registered) }
    }

    /// Ends the wait, as when the listener stops or fails before Bonjour registered the table: every waiter gets
    /// nil, and so does anyone asking later who has no name.
    func finish() {
        lock.lock()
        isFinished = true
        let resumed = waiting
        waiting = []
        lock.unlock()
        resumed.forEach { $0.resume(returning: nil) }
    }

    /// The service name a registration added; nil for a removal or another kind of endpoint.
    static func name(of change: NWListener.ServiceRegistrationChange) -> String? {
        guard case let .add(.service(name, _, _, _)) = change else { return nil }
        return name
    }
}
