import CharacterImport
import Foundation
import OrganizedPlay

/// The internet for the demo: there is none, so nothing the demo does can leave the device by it.
public struct DemoNetwork: HTTPClient, HTTPTransport {
    public init() {}

    public func send(_ request: URLRequest) async throws -> HTTPResponse { throw DemoNetworkError() }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) { throw DemoNetworkError() }
}

/// What the GM reads after asking the demo for something from the internet.
public struct DemoNetworkError: LocalizedError, Equatable {
    public init() {}

    public var errorDescription: String? {
        "The demo doesn't use the internet. Leave the demo to import a character from Demiplane."
    }
}
