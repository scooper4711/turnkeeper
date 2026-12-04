import OrganizedPlay
import PaizoReporting
import SwiftUI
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
            content
                .formStyle(.grouped)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(run.isWorking)
                    }
                }
        }
        .sheetFrame(minWidth: 440, minHeight: 360)
        // Work started from here keeps the sheet up until it ends: closing and opening it again between two steps
        // loses the second sheet on an iPad.
        .interactiveDismissDisabled(run.isWorking)
    }

    @ViewBuilder
    private var content: some View {
        switch run.phase {
        case .needsSignIn(let message):
            PaizoSignInForm(message: message, signIn: signIn).navigationTitle("Sign In to Paizo")
        case .unknownCharacters(let names):
            Form {
                Section {
                    ForEach(names, id: \.self) { Label($0, systemImage: "person.crop.circle.badge.questionmark") }
                } header: {
                    Text("paizo.com doesn't know these characters")
                } footer: {
                    Text("That is normal for a new player whose card isn't claimed yet. Submit Anyway reports "
                         + "them with the names they have in Turnkeeper.")
                }
                Section {
                    Button("Submit Anyway", action: sendAnyway)
                    openBrowser
                }
            }
            .navigationTitle("Unknown Characters")
        case .stopped(let messages, let mayBeSaved):
            Form {
                Section(mayBeSaved ? "The report may have been sent" : "The report wasn't sent") {
                    ForEach(messages, id: \.self) { Text($0) }
                }
                Section {
                    openBrowser
                    if mayBeSaved {
                        Button("Mark as Reported", action: markReported)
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
            NavigationLink("Open Browser") {
                PaizoWebView(webView: page.webView)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("paizo.com")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Mark as Reported", action: markReported)
                                .help("After saving the session on this page yourself")
                        }
                    }
            }
        }
    }
}

/// Asks for the Paizo account. The fields take Passwords AutoFill, so a saved paizo.com entry fills them in.
private struct PaizoSignInForm: View {
    let message: String
    let signIn: (Credentials) -> Void
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        Form {
            Section {
                TextField("Paizo email", text: $email)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    #endif
                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .onSubmit(send)
            } header: {
                if !message.isEmpty { Label(message, systemImage: "exclamationmark.triangle") }
            } footer: {
                Text("Turnkeeper types them into paizo.com's own sign-in page, and keeps them in your Keychain "
                     + "once paizo.com accepts them. Sign Out forgets them.")
            }
            Section {
                Button("Sign In and Submit", action: send).disabled(!account.isComplete)
            }
        }
    }

    private var account: Credentials {
        Credentials(email: email.trimmingCharacters(in: .whitespaces), password: password)
    }

    private func send() {
        if account.isComplete { signIn(account) }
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
