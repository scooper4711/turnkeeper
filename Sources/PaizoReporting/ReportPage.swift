import Foundation

/// The web page a report is made on, as `PaizoReporter` uses it: a `WKWebView` in the app (`WebReportPage`), a
/// scripted stand-in in tests.
@MainActor
public protocol ReportPage: AnyObject {
    /// The address of the page showing, after any redirect.
    var url: URL? { get }

    /// Opens an address and waits until the page has loaded.
    func load(_ url: URL) async throws

    /// Runs one function of `PaizoScript` on the page with JSON input, and returns its JSON output. With `loads`,
    /// the function sets off a page load (a form posting back, a button), which is waited for.
    func run(_ function: String, input: Data, loads: Bool) async throws -> Data

    /// The JavaScript alerts the page has opened since this was last asked, each already dismissed.
    func takeAlerts() -> [String]
}

/// A page that didn't do what a step needed.
public struct ReportPageError: Error, Equatable, LocalizedError {
    public let operation: String
    public let reason: String
    /// Whether a later try may not meet it (R13.15): paizo.com didn't answer in time, or answered with an error
    /// of its server's.
    public let isTransient: Bool

    public init(operation: String, reason: String, isTransient: Bool = false) {
        self.operation = operation
        self.reason = reason
        self.isTransient = isTransient
    }

    public var errorDescription: String? { "\(operation) failed: \(reason)" }
}

extension ReportPage {
    /// Runs a function of the script, encoding its input and decoding its answer.
    func call<Input: Encodable, Output: Decodable>(
        _ function: String, _ input: Input, loads: Bool = false, as output: Output.Type = Output.self
    ) async throws -> Output {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let answer = try await run(function, input: encoder.encode(input), loads: loads)
        do {
            return try JSONDecoder().decode(Output.self, from: answer)
        } catch {
            throw ReportPageError(operation: "Reading paizo.com's page (\(function))",
                                  reason: "the page answered in a form Turnkeeper doesn't know")
        }
    }
}

/// No input, for the functions that only read.
struct NoInput: Encodable {}
