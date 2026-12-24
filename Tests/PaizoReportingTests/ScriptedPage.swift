import Foundation
@testable import PaizoReporting

/// A page that answers the script's functions from a list, to walk `PaizoReporter` down each path without a web
/// view. Each function has its answers in order; the last one repeats.
@MainActor
final class ScriptedPage: ReportPage {
    var url: URL? = PaizoReporter.coordinatorPage
    private(set) var loaded: [URL] = []
    /// The functions run, in order.
    private(set) var calls: [String] = []
    /// What each function was given, as JSON.
    private(set) var inputs: [String: [String]] = [:]
    var answers: [String: [String]] = [:]
    var alerts: [String] = []
    /// Alerts the page opens when a function runs.
    var alertsDuring: [String: [String]] = [:]
    /// Where a load ends up, when not where it was asked to go.
    var redirect: URL?
    var loadError: (any Error)?
    /// Failures of the next loads, one each, before loads work again: paizo.com stumbling.
    var stumbles: [any Error] = []
    /// Makes every load whose count divides by this time out, as when each answer to a step gets lost.
    var stumbleOnEvery: Int?
    /// Every load asked for, also the ones that failed.
    private(set) var loadsAsked = 0
    /// Functions that fail when run, as when a page never loads.
    var failing: [String: any Error] = [:]
    /// Runs while a function is under way, as when the GM does something meanwhile.
    var onRun: (String) async -> Void = { _ in }

    func load(_ url: URL) async throws {
        loadsAsked += 1
        if let loadError { throw loadError }
        if !stumbles.isEmpty { throw stumbles.removeFirst() }
        if let stumbleOnEvery, loadsAsked.isMultiple(of: stumbleOnEvery) { throw URLError(.timedOut) }
        loaded.append(url)
        self.url = redirect ?? url
    }

    func run(_ function: String, input: Data, loads: Bool) async throws -> Data {
        calls.append(function)
        await onRun(function)
        alerts += alertsDuring[function] ?? []
        if let failure = failing[function] { throw failure }
        inputs[function, default: []].append(String(bytes: input, encoding: .utf8) ?? "")
        guard var queue = answers[function], let next = queue.first else {
            throw ReportPageError(operation: function, reason: "the test has no answer for it")
        }
        if queue.count > 1 {
            queue.removeFirst()
            answers[function] = queue
        }
        return Data(next.utf8)
    }

    func takeAlerts() -> [String] {
        defer { alerts = [] }
        return alerts
    }

    func count(of function: String) -> Int { calls.filter { $0 == function }.count }
}

extension ScriptedPage {
    static let signedIn = #"{"kind":"other","captcha":false,"title":"My Organized Play"}"#
    static let signInForm = #"{"kind":"signIn","captcha":false,"title":"Sign In"}"#
    static let noForm = form(hasForm: false)

    static func form(hasForm: Bool = true, heading: String = "Otari Game Day New Session", type: String = "0",
                     scenario: String = "", rows: Int = 6) -> String {
        """
        {"hasForm":\(hasForm),"heading":"\(heading)","sessionType":"\(type)","sessionTypes":["0","3","4","5"],\
        "scenario":"\(scenario)","rows":\(rows),"canAddRow":true,"canSave":true}
        """
    }

    static func saved(messages: [String] = [], heading: String = "Otari Game Day Session # 8") -> String {
        let list = messages.map { "\"\($0)\"" }.joined(separator: ",")
        return #"{"hasForm":true,"heading":"\#(heading)","messages":[\#(list)]}"#
    }

    static func row(name: String) -> String { #"{"filled":true,"problem":"","name":"\#(name)"}"# }

    /// What the cooperative page's report leaves: three characters by paizo.com's names, and no name for the GM,
    /// whose lookup the scripted header leaves out.
    static let knownReceipt = ReportReceipt(playerNames: ["Valeros", "Kyra", "Merisiel"])

    /// A page on which a report of three known players goes through.
    static func cooperative() -> ScriptedPage {
        let page = ScriptedPage()
        let chosen = form(type: "4", scenario: "#6-04: An Enkindled Carnival")
        page.answers = [
            "page": [signedIn],
            "findEvent": [#"{"found":true,"href":"https://paizo.com/cgi-bin/report?event=abc","events":2}"#],
            // As it opens, before and after the type, after the scenario, and from then on.
            "formState": [form(), form(), form(type: "4"), chosen],
            "chooseSessionType": ["{}"], "chooseScenario": ["{}"], "addRow": ["{}"], "setName": [#"{"set":true}"#],
            "matchScenario": [#"{"matches":1,"value":"137","entry":"6-04: An Enkindled Carnival"}"#],
            "fillHeader": [#"{"filled":true,"problem":""}"#],
            "fillPlayer": [row(name: "Valeros"), row(name: "Kyra"), row(name: "Merisiel")],
            "save": ["{}"],
            "result": [saved()]
        ]
        return page
    }
}
