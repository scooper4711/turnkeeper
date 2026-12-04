import Foundation
import Testing
@testable import PaizoReporting

/// Saved copies of paizo.com's pages, with names, numbers and session IDs replaced, and a small script standing in
/// for paizo.com's own (see `Fixtures/README.md`).
enum Fixture: String {
    case signIn = "sign-in"
    case coordinator
    case formNew = "form-new"
    case formType = "form-type"
    case formScenario = "form-scenario"
    case formSaved = "form-saved"

    var html: String {
        get throws {
            let url = try #require(Bundle.module.url(forResource: rawValue, withExtension: "html",
                                                     subdirectory: "Fixtures"))
            return try String(contentsOf: url, encoding: .utf8)
        }
    }
}

/// paizo.com for a test: a real web view whose every page load is answered from the fixtures, never the network.
@MainActor
final class PaizoSite {
    let page = WebReportPage(loadLimit: .seconds(10))
    /// The loads the page asked for, as "GET /path" or "POST /path".
    private(set) var requests: [String] = []
    /// Picks the saved page that answers a load; nil leaves it unanswered.
    var answer: (_ method: String, _ url: URL, _ count: Int) -> String? = { _, _, _ in nil }
    private var isServing = false

    init() {
        page.allowsLoad = { [unowned self] request in
            if isServing {
                isServing = false
                return true
            }
            guard let url = request.url else { return false }
            let method = request.httpMethod ?? "GET"
            requests.append("\(method) \(url.path())")
            if let html = answer(method, url, requests.count) {
                Task { @MainActor in
                    self.isServing = true
                    self.page.webView.loadHTMLString(html, baseURL: url)
                }
            }
            return false
        }
    }

    /// Shows a saved page as if paizo.com had served it.
    func show(_ fixture: Fixture, from address: URL = PaizoReporter.coordinatorPage,
              changing change: (String) -> String = { $0 }) async throws {
        isServing = true
        try await page.show(change(try fixture.html), baseURL: address)
    }

    /// A value read from the page, for checking what a function did.
    func read(_ script: String) async throws -> String {
        let value = try await page.webView.evaluateJavaScript("String(\(script))")
        return value as? String ?? ""
    }
}
