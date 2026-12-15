import Foundation
import Observation
import OrganizedPlay
import TablesideAccounts

/// The Paizo Organized Play account in Accounts (Settings on the Mac, Accounts… on the iPad): whether Turnkeeper
/// keeps an email and password for paizo.com, and signing in and out. The account is the one Report to Paizo uses,
/// in the same store, so nobody signs in again for Accounts.
@MainActor
@Observable
public final class PaizoOrganizedPlayAccount: AccountProvider {
    public let serviceName = "Paizo Organized Play"
    public private(set) var state: AccountState = .signedOut
    /// How many times Sign Out forgot the account, so a report sheet drops its page's sign-in then, and not when a
    /// report forgot a refused password itself (it is asking for a new one).
    public private(set) var signOuts = 0
    /// The reports sending now: paizo.com gets one call at a time, so a sign-in check waits for none.
    @ObservationIgnored private var reportsSending = 0
    @ObservationIgnored public let store: any CredentialStore
    /// A page signed in to nothing for each check: a web view of its own in the app, never a report's.
    @ObservationIgnored private let makePage: @MainActor () -> any ReportPage
    @ObservationIgnored private let patience: PaizoReporter.Patience
    /// The app's queue for paizo.com, which a check waits in like any call (R13.15).
    @ObservationIgnored private let calls: PaizoCalls

    public init(store: any CredentialStore, patience: PaizoReporter.Patience = .standard, calls: PaizoCalls = .shared,
                makePage: @escaping @MainActor () -> any ReportPage) {
        self.store = store
        self.makePage = makePage
        self.patience = patience
        self.calls = calls
        refresh()
    }

    public var suggestedEmail: String {
        if case .signedIn(let email?) = state { return email }
        return ""
    }

    public var footnote: String? {
        "Turnkeeper signs in to paizo.com with this account when you report a session, and to look up a "
            + "character whose numbers you type. The password is kept in your Keychain."
    }

    public var signOutMessage: String {
        "Turnkeeper forgets your Paizo Organized Play email and password, kept in your Keychain, on this device "
            + "and on your devices that share its iCloud Keychain. Report to Paizo asks for them again."
    }

    /// Checks the account on a page of its own, signed in to nothing, and keeps it only when paizo.com accepted it
    /// and the form wasn't canceled meanwhile. A kept account stays as it is when the new one isn't accepted.
    public func signIn(_ credentials: Credentials) async throws {
        guard reportsSending == 0 else { throw PaizoSignInError(reason: Self.reportInProgress) }
        let checker = PaizoReporter(page: makePage(), credentials: InMemoryCredentialStore(), patience: patience,
                                    calls: calls)
        try await checker.checkSignIn(credentials)
        try Task.checkCancellation()
        try store.save(credentials)
        refresh()
    }

    /// Forgets the kept account, as the report sheet's Sign Out did. If the Keychain won't, it throws and the
    /// account stays shown, as it is still kept.
    public func signOut() async throws {
        defer { refresh() }
        try store.delete()
        signOuts += 1
    }

    /// What a sign-in says while a report is being sent.
    public static let reportInProgress = "A report is being sent. Try again when it's done."

    /// Runs a report's step on paizo.com, during which a sign-in check is refused.
    public func sendingReport(_ step: @MainActor () async -> Void) async {
        reportsSending += 1
        defer { reportsSending -= 1 }
        await step()
    }

    /// Reads the kept account again: Report to Paizo keeps or forgets it too, and another device may have.
    public func refresh() {
        let kept = store.load()
        let new: AccountState = kept.map { .signedIn(email: $0.email) } ?? .signedOut
        if new != state { state = new }
    }
}
