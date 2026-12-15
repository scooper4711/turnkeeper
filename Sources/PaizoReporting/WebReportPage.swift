import Foundation
import WebKit

/// paizo.com in a web view the app controls. A report runs here unseen; when it stops, the same view, as far as it
/// got, is what the GM is shown. Its cookies live in memory only, so a paizo.com sign-in ends with the page.
@MainActor
public final class WebReportPage: NSObject, ReportPage {
    public let webView: WKWebView
    private let loadLimit: Duration
    private var alerts: [String] = []
    private var loading: CheckedContinuation<Void, any Error>?
    private var loadTimer: Task<Void, Never>?
    /// The status of the page being loaded when paizo.com's server answered with an error of its own (5xx).
    private var serverError: Int?
    /// For tests: asked before each page load; false keeps the load off the network.
    var allowsLoad: (URLRequest) -> Bool = { _ in true }

    public init(loadLimit: Duration = .seconds(30)) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        // The browser's own User-Agent with the app's part appended, so paizo.com still treats it as a browser.
        configuration.applicationNameForUserAgent = Self.appName(version: Self.bundleVersion)
        webView = WKWebView(frame: .zero, configuration: configuration)
        self.loadLimit = loadLimit
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    /// What the app calls itself to a site, as every request of the suite does (`Turnkeeper/2.5.0 (Tableside
    /// Toolkit; +https://www.tablesidetoolkit.com)`): its name, its marketing version and the website.
    static func appName(version: String) -> String {
        "Turnkeeper/\(version) (Tableside Toolkit; +https://www.tablesidetoolkit.com)"
    }

    private static var bundleVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    public var url: URL? { webView.url }

    public func load(_ url: URL) async throws {
        try await waitForLoad(of: "Opening \(url.host() ?? "the page")") { self.webView.load(URLRequest(url: url)) }
    }

    /// Shows a saved page as if it had come from `baseURL`. For tests.
    func show(_ html: String, baseURL: URL) async throws {
        try await waitForLoad(of: "Showing a saved page") { self.webView.loadHTMLString(html, baseURL: baseURL) }
    }

    public func run(_ function: String, input: Data, loads: Bool) async throws -> Data {
        let arguments: [String: Any] = ["fn": function, "input": String(bytes: input, encoding: .utf8) ?? "{}"]
        guard loads else { return try await answer(of: function, arguments) }
        // The page the function ran on is going away, and its answer may go with it: what counts is the next page.
        try await waitForLoad(of: "Waiting for paizo.com (\(function))") {
            self.webView.callAsyncJavaScript(PaizoScript.callBody, arguments: arguments, in: nil, in: .page,
                                             completionHandler: nil)
        }
        return Data("{}".utf8)
    }

    public func takeAlerts() -> [String] {
        defer { alerts = [] }
        return alerts
    }

    private func answer(of function: String, _ arguments: [String: Any]) async throws -> Data {
        let operation = "Reading paizo.com's page (\(function))"
        do {
            let result = try await webView.callAsyncJavaScript(
                PaizoScript.callBody, arguments: arguments, in: nil, contentWorld: .page)
            guard let json = result as? String else {
                throw ReportPageError(operation: operation, reason: "the page gave no answer")
            }
            return Data(json.utf8)
        } catch let error as ReportPageError {
            throw error
        } catch {
            throw ReportPageError(operation: operation, reason: error.localizedDescription)
        }
    }

    // MARK: Waiting for a page

    /// Starts something that loads a page and waits until it has loaded, failed, or taken too long.
    private func waitForLoad(of operation: String, starting start: () -> Void) async throws {
        finishLoad(.failure(ReportPageError(operation: operation, reason: "another page load took its place")))
        serverError = nil
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            loading = continuation
            let limit = loadLimit
            loadTimer = Task { [weak self] in
                try? await Task.sleep(for: limit)
                guard !Task.isCancelled else { return }
                self?.finishLoad(.failure(ReportPageError(operation: operation, reason: "paizo.com didn't answer",
                                                          isTransient: true)))
            }
            start()
        }
        // The page is shown as it came, for Open Browser; the step that asked for it failed.
        if let serverError {
            throw ReportPageError(operation: operation, reason: "paizo.com answered with an error (\(serverError))",
                                  isTransient: true)
        }
    }

    private func finishLoad(_ result: Result<Void, any Error>) {
        loadTimer?.cancel()
        loadTimer = nil
        guard let waiting = loading else { return }
        loading = nil
        waiting.resume(with: result)
    }

    /// A load stopped by another one starting, or by `allowsLoad`, isn't a failure of its own.
    private static func isInterruption(_ error: any Error) -> Bool {
        let error = error as NSError
        return (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}

extension WebReportPage: WKNavigationDelegate {
    public func webView(_ webView: WKWebView,
                        decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        allowsLoad(action.request) ? .allow : .cancel
    }

    /// Notes a server error (5xx) of the page itself, so the load counts as failed (R13.15). What is shown and
    /// what is canceled stay as without this: a page is shown when the web view can show its type.
    public func webView(_ webView: WKWebView,
                        decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if response.isForMainFrame, let status = (response.response as? HTTPURLResponse)?.statusCode,
           (500..<600).contains(status) {
            serverError = status
        }
        return response.canShowMIMEType ? .allow : .cancel
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        finishLoad(.success(()))
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation?, withError error: any Error) {
        if !Self.isInterruption(error) { finishLoad(.failure(error)) }
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?,
                        withError error: any Error) {
        if !Self.isInterruption(error) { finishLoad(.failure(error)) }
    }
}

extension WebReportPage: WKUIDelegate {
    /// An alert no one can see would stop the page for good: it is recorded and dismissed.
    public func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                        initiatedByFrame frame: WKFrameInfo) async {
        alerts.append(message)
    }

    /// A question no one can see is answered no.
    public func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                        initiatedByFrame frame: WKFrameInfo) async -> Bool {
        alerts.append(message)
        return false
    }

    /// A link that asks for a new window opens in this one.
    public func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                        for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(action.request)
        return nil
    }
}
