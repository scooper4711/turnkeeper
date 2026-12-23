import Foundation
import OrganizedPlay
import TablesideShared

/// How the app asks outside services for something: every request names Turnkeeper and its version (#372).
public enum OutsideRequests {
    public static let userAgent = TablesideUserAgent.forRunningApp(named: "Turnkeeper")

    /// For Warhorn and the scenario covers.
    public static var client: URLSessionHTTPClient { URLSessionHTTPClient(appName: "Turnkeeper") }

    /// For requests that don't go through the kit's client (Demiplane): the system's default session otherwise.
    public static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.httpAdditionalHeaders = ["User-Agent": userAgent]
        return URLSession(configuration: configuration)
    }()
}
