import Foundation

/// paizo.com for the demo and the UI tests: every step goes through at once and nothing leaves the device. It can
/// be made to ask to sign in first, taking any email and password, and not to know the first player's character,
/// so the sheets for both can be seen.
@MainActor
public final class DemoReportPage: ReportPage {
    public var url: URL? = PaizoReporter.coordinatorPage
    private let knowsEveryone: Bool
    private let findsCharacters: Bool
    private var isSignedIn: Bool

    /// With `findsCharacters` a character lookup finds a made-up character whatever the numbers.
    public init(asksToSignIn: Bool = false, knowsEveryone: Bool = true, findsCharacters: Bool = false) {
        self.knowsEveryone = knowsEveryone
        self.findsCharacters = findsCharacters
        isSignedIn = !asksToSignIn
    }

    public func load(_ url: URL) async throws { self.url = url }

    public func run(_ function: String, input: Data, loads: Bool) async throws -> Data {
        if function == "signIn" { isSignedIn = true }
        return Data(answer(to: function, input: input).utf8)
    }

    public func takeAlerts() -> [String] { [] }

    private func answer(to function: String, input: Data) -> String {
        switch function {
        case "page": #"{"kind":"\#(isSignedIn ? "other" : "signIn")","captcha":false,"title":"Demo"}"#
        case "fillPlayer": #"{"filled":true,"problem":"","name":"\#(name(ofRow: input))"}"#
        case "characterInfo" where findsCharacters: Self.foundCharacter
        default: Self.fixedAnswers[function] ?? "{}"
        }
    }

    /// The made-up character of the demo's lookups (R14.30), as paizo.com answers.
    private static let foundCharacter = #"{"failure":"","status":200,"text":""#
        + #"{\"characterName\":\"Demo Character\",\"faction\":\"VS\",\"characterType\":\"PFS(2ed)\"}"}"#

    /// What the functions answer whatever they are asked.
    private static let fixedAnswers = [
        "signIn": #"{"pressed":true}"#,
        "signInMessage": #"{"message":""}"#,
        "findEvent": #"{"found":true,"href":"https://paizo.com/demo"}"#,
        "formState": """
            {"hasForm":true,"heading":"Demo New Session","sessionType":"4","sessionTypes":["4","5"],\
            "scenario":"Demo","rows":12,"canAddRow":true,"canSave":true}
            """,
        "matchScenario": #"{"matches":1,"value":"0"}"#,
        "fillHeader": #"{"filled":true,"problem":"","gmName":"Demo GM"}"#,
        "setName": #"{"set":true}"#,
        // The stand-in reaches nothing, so unless it finds characters a lookup finds no network (R14.30.4).
        "characterInfo": #"{"failure":"network","status":0,"text":""}"#,
        "result": #"{"hasForm":true,"heading":"Demo Session # 1","messages":[]}"#
    ]

    /// The stand-in's name for a row's character, "Demo PC 2": none for the first row when the page doesn't know
    /// everyone.
    private func name(ofRow player: Data) -> String {
        guard let row = try? JSONDecoder().decode(Row.self, from: player) else { return "" }
        return row.index == 0 && !knowsEveryone ? "" : "Demo PC \(row.index + 1)"
    }

    private struct Row: Decodable {
        var index: Int
    }
}
