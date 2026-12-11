import Foundation
import TablesideSync

/// Where the engine's fetch of changes stands.
enum FetchProgress {
    /// Under way: more pages can follow.
    case underWay
    /// It couldn't fetch a zone, so what came may be half of a change, until a later fetch finishes.
    case failed
    /// The last fetch brought everything there was, or none has started.
    case finished
}

/// Moving what a sync brought into sessions and People (R14.11), once it has all arrived (R14.11.8, #298).
///
/// A fetch comes in pages, and a change can span two of them: a report in one and the session that sent it in the
/// next, or a session that dropped its report in one and the report's deletion in the next. A move-in after each
/// page would build a session from that report. So the merge only notes that a move-in is due, and it runs when the
/// engine says the fetch has finished. A fetch that failed leaves it due for the next fetch that finishes, and the
/// app moves in at its next start whatever happened.
extension CampaignSync {
    public func phaseChanged(_ phase: SyncPhase) {
        switch phase {
        case .willFetch:
            fetch = .underWay
        case .fetchFailed:
            fetch = .failed
        case .didFetch where fetch != .failed:
            fetch = .finished
            moveInFetchedRecords()
        default:
            break
        }
    }

    /// Moves in what was merged since the last time, on every device the same, unless a fetch is under way or
    /// failed. What it makes is saved at once and sent with the app's next changes.
    func moveInFetchedRecords() {
        defer { finish() }
        guard isMoveInDue, fetch == .finished, let host else { return }
        isMoveInDue = false
        var library = host.library
        guard library.adoptOrgPlayRecords() else { return }
        host.library = library
        host.saveNow()
    }
}
