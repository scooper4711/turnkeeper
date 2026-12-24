import Foundation
import OrganizedPlay
import TurnkeeperKit

/// How the app's calls to paizo.com are paced and tried again (R13.15, #334): the queue they all wait in, and the
/// retries a step gets. The app has one, so a report, a sign-in check and a character lookup never call at once.
@MainActor
public struct PaizoCalls {
    public let queue: PaizoCallQueue
    public let retry: PaizoRetries

    public init(queue: PaizoCallQueue, retry: PaizoRetries) {
        self.queue = queue
        self.retry = retry
    }

    /// The app's: one call at a time, half a second apart, and at most five retries.
    public static let shared = PaizoCalls(queue: PaizoCallQueue(), retry: .standard)

    /// No pause and no retry: for the demo's stand-in page, which reaches nothing, and for tests.
    public static func immediate() -> PaizoCalls {
        PaizoCalls(queue: PaizoCallQueue(pause: .zero), retry: .none)
    }
}

/// Which failures of a step on paizo.com a later try may not meet (R13.15): a dropped, slow or missing connection,
/// and a server error. Never what paizo.com said in so many words: a refused password, an event the account can't
/// report, a form that didn't take a value; nor a page that isn't the form where it should be, which comes only
/// after New Session opened (#339).
enum PaizoFailure {
    static func isTransient(_ error: any Error) -> Bool {
        switch error {
        case let error as ReportPageError: error.isTransient
        case let error as URLError: transientCodes.contains(error.code)
        default: false
        }
    }

    private static let transientCodes: Set<URLError.Code> = [
        .timedOut, .networkConnectionLost, .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost,
        .dnsLookupFailed, .badServerResponse
    ]
}

/// paizo.com showed something else where a page Turnkeeper knows should be, such as an error page.
struct UnreadablePage: Error, LocalizedError {
    /// What to tell the GM.
    let message: String

    var errorDescription: String? { message }
}
