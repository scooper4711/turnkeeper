import Foundation
import OrganizedPlay
import TablesideAccounts
import TablesideShared

/// The Paizo password the app keeps, shared by the reports, the lookups and Accounts: one for the whole app, since it
/// counts what is sent (R13.15.3). The kit's `KeptPassword` has the suite's rule: once paizo.com has refused the
/// password, only the GM's own sign-in sends one, also after a relaunch.
@MainActor
public final class PaizoPassword {
    /// The setting that remembers a refusal, by the same name in every app of the suite. It holds a date or `true`,
    /// never the password or anything made from it.
    static let refusalKey = "paizoRefusedSignIn"

    private let kept: KeptPassword
    /// Whether the background lookups leave paizo.com's sign-in alone until a sign-in works again. paizo.com
    /// answered one with something Turnkeeper can't act on, such as a CAPTCHA, or didn't answer at all.
    private(set) var isPausedInBackground = false

    public init(store: any CredentialStore, settings: any SettingsStorage) {
        kept = KeptPassword(store: store, refusals: SignInRefusals(storage: settings, key: Self.refusalKey))
    }

    /// A password that lasts as long as this object: for the demo, and for a check that keeps nothing.
    public static func inMemory() -> PaizoPassword {
        PaizoPassword(store: InMemoryCredentialStore(), settings: InMemorySettingsStorage())
    }

    /// The demo's: made up, and kept as long as this object.
    static func demo() -> PaizoPassword {
        PaizoPassword(store: InMemoryCredentialStore(Credentials(email: "player@example.com", password: "demo")),
                      settings: InMemorySettingsStorage())
    }

    /// The kept account's email address; nil without an account.
    var email: String? { kept.email }

    /// Whether paizo.com refused the kept password, so that only the GM's sign-in helps.
    var isRefused: Bool { kept.isRefused }

    func pauseInBackground() { isPausedInBackground = true }

    /// The GM pressed Report to Paizo: a password that got no answer before may go out once more.
    func userAsked() async { await kept.userAsked() }

    /// Sends the kept password through `attempt`, by the kit's rule.
    func signIn(with attempt: @Sendable (Credentials) async throws -> SignInAnswer) async throws {
        try await kept.signIn(with: attempt)
        isPausedInBackground = false
    }

    /// Keeps the account paizo.com just accepted from the GM.
    func keep(_ account: Credentials) async throws {
        try await kept.keep(account)
        isPausedInBackground = false
    }

    func forget() async throws {
        try await kept.forget()
        isPausedInBackground = false
    }
}
