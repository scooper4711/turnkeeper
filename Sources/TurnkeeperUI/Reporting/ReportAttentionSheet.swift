import OrganizedPlay
import PaintedSkins
import PaizoReporting
import SwiftUI
import TablesideAccounts
import WebKit

/// What a report needs from the GM before it can go on, or why it stopped: the Paizo sign-in, the characters
/// paizo.com doesn't know, or what paizo.com said. Open Browser shows paizo.com's page as far as the report got.
struct ReportAttentionSheet: View {
    let run: ReportRun
    let signIn: (Credentials) -> Void
    let sendAnyway: () -> Void
    let markReported: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            // The sign-in is the system's, as in Accounts (R11.7): no ground, bar or plates of the skin. The other
            // phases are a small sheet over the painted report, painted too. Opened from outside the report's
            // painted scope, the sheet gets no skin but its own.
            if isSignIn {
                framed(content)
            } else {
                framed(content).paintedSheet()
            }
        }
        .sheetFrame(minWidth: 440, minHeight: 360)
        // Work started from here keeps the sheet up until it ends: closing and opening it again between two steps
        // loses the second sheet on an iPad.
        .interactiveDismissDisabled(run.isWorking)
    }

    private var isSignIn: Bool {
        if case .needsSignIn = run.phase { true } else { false }
    }

    /// The sheet's form style and Cancel, which read as Flat where no page skin is set.
    private func framed(_ view: some View) -> some View {
        view
            .formStyle(.grouped)
            .toolbar {
                PaintedBarItem(.cancellationAction) {
                    Button("Cancel") { dismiss() }.paintedButton().disabled(run.isWorking)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch run.phase {
        case .needsSignIn(let message):
            PaizoSignInForm(message: message, signIn: signIn).navigationTitle("Sign In to Paizo Organized Play")
        case .unknownCharacters(let names):
            Form {
                PaintedSection {
                    ForEach(names, id: \.self) {
                        Label($0, systemImage: "person.crop.circle.badge.questionmark").paintedValue()
                    }
                } header: {
                    Text("paizo.com doesn't know these characters")
                } footer: {
                    Text("That is normal for a new player whose card isn't claimed yet. Submit Anyway reports "
                         + "them with the names they have in Turnkeeper.")
                }
                PaintedSection {
                    Button("Submit Anyway", action: sendAnyway).paintedButton(.primary)
                    openBrowser
                }
            }
            .navigationTitle("Unknown Characters")
        case .stopped(let messages, let mayBeSaved):
            Form {
                PaintedSection(mayBeSaved ? "The report may have been sent" : "The report wasn't sent") {
                    ForEach(messages, id: \.self) { Text($0).paintedValue() }
                }
                PaintedSection {
                    openBrowser
                    if mayBeSaved {
                        Button("Mark as Reported", action: markReported)
                            .paintedButton()
                            .help("After checking on paizo.com that the session was saved")
                    }
                }
            }
            .navigationTitle(mayBeSaved ? "Check paizo.com" : "Report Stopped")
        case .working(let doing):
            ReportProgress(doing: doing).navigationTitle("Report to Paizo")
        case .editing, .reported:
            ProgressView()
        }
    }

    /// The page the report ran on, when it is a real one.
    @ViewBuilder
    private var openBrowser: some View {
        if let page = run.webPage {
            NavigationLink {
                PaizoWebView(webView: page.webView)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("paizo.com")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Mark as Reported", action: markReported)
                                .help("After saving the session on this page yourself")
                        }
                    }
                    // paizo.com's page, under the system's bar and buttons.
                    .systemLook()
            } label: {
                Text("Open Browser").paintedValue()
            }
        }
    }
}

/// Asks for the Paizo account, a step of the report: the kit's fields for the shared look (R13.7.3), with this
/// sheet's own button. The fields take Passwords AutoFill, so a saved paizo.com entry fills them in. Once the run
/// works the sheet shows its progress in their place, so they can't be changed meanwhile.
private struct PaizoSignInForm: View {
    let message: String
    let signIn: (Credentials) -> Void
    @Environment(AppModel.self) private var model
    @State private var fields = SignInFormModel()

    var body: some View {
        Form {
            SignInFields(model: fields, message: message.isEmpty ? nil : message,
                         footnote: model.paizoAccount.demoFootnote ?? Self.footnote, onSubmit: send)
            // The system's look, as the kit's fields above it: the sign-in is never painted.
            Section {
                Button("Sign In and Submit", action: send).disabled(!fields.isComplete)
            }
        }
    }

    private static let footnote = "Turnkeeper types them into paizo.com's own sign-in page, and keeps them in your "
        + "Keychain once paizo.com accepts them. Sign Out in Accounts forgets them."

    private func send() {
        if fields.isComplete { signIn(fields.credentials) }
    }
}

/// paizo.com's page, in the web view the report ran in: it has the sign-in and the form's state, which Safari
/// wouldn't.
#if os(macOS)
struct PaizoWebView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ view: WKWebView, context: Context) {}
}
#else
struct PaizoWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
#endif
