import TurnkeeperKit
import Foundation

/// Org Play sessions and People: moving older libraries in, starting sessions, and running their fights.
extension AppModel {
    /// Moves Society tables and reports into People and sessions (R14.11), saving only when something was made.
    func adoptOrgPlayRecords() {
        var adopted = library
        if adopted.adoptOrgPlayRecords() { library = adopted }
    }
}
