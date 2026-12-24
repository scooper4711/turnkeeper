import Observation

/// Notices that something expected from the local network takes too long: this device's table being announced, or
/// another table turning up. The system doesn't tell an app that it may not use the local network, so the time is
/// all there is to go by.
@Observable
@MainActor
public final class NetworkWait {
    /// Long enough for Bonjour, and for reading the system's question about the local network.
    public static let limit = 10

    /// Whether the limit has passed without an end to the wait.
    public private(set) var isTooLong = false
    /// The time counts only while this is on: not while the system's question covers the app.
    @ObservationIgnored public var isCounting = true
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored private var search: Task<Void, Never>?
    @ObservationIgnored private let second: @Sendable () async -> Void

    /// - Parameter second: Waits for a second; tests pass their own.
    public init(second: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: .seconds(1)) }) {
        self.second = second
    }

    /// Starts counting anew. The wait ends by itself when `isFound` comes back true, also after the limit; until
    /// then, or without it, `stop` ends it.
    public func start(until isFound: (@Sendable () async -> Bool)? = nil) {
        stop()
        clock = Task { [weak self, second] in
            var seconds = 0
            while seconds < Self.limit {
                await second()
                guard !Task.isCancelled, let self else { return }
                if self.isCounting { seconds += 1 }
            }
            self?.isTooLong = true
        }
        guard let isFound else { return }
        search = Task { [weak self] in
            // An old search that ends late, as when sharing stops, must not end the wait that came after it.
            guard await isFound(), !Task.isCancelled else { return }
            self?.stop()
        }
    }

    public func stop() {
        clock?.cancel()
        search?.cancel()
        clock = nil
        search = nil
        isTooLong = false
    }
}
