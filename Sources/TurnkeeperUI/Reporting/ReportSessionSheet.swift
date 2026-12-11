import OrganizedPlay
import PaizoReporting
import SwiftUI
import TurnkeeperKit

/// What a report sheet reports: an Org Play session, whose seats are the table (R14.24). Society events have
/// sessions instead of tables, and home campaigns don't report, so a report always comes from a session.
struct ReportTarget: Identifiable, Hashable {
    let orgPlaySessionID: UUID

    var id: UUID { orgPlaySessionID }
}

extension ReportTarget {
    init(session: OrgPlaySession) {
        self.init(orgPlaySessionID: session.id)
    }
}

/// Reports a Society session to Paizo (R13): the date, the GM, the checkboxes and each player, then Submit, which
/// fills in and saves paizo.com's form. What needs the GM along the way (a sign-in, characters paizo.com doesn't
/// know, anything paizo.com says) comes up in a sheet over this one. What the GM enters is kept on the session
/// when the sheet closes (R14.24).
struct ReportSessionSheet: View {
    let target: ReportTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReportDraft?
    @State private var run: ReportRun?
    @State private var isAskingToRepeat = false
    /// A session's draft as last kept on it, so closing without a change writes nothing to the session.
    @State private var keptSessionDraft: ReportDraft?

    var body: some View {
        NavigationStack {
            Group {
                if let draft = Binding($draft) {
                    ReportForm(draft: draft, session: session, signedOut: startRun)
                } else {
                    ContentUnavailableView("Nothing to report", systemImage: "paperplane",
                                           description: Text("The session or its scenario is gone."))
                }
            }
            .navigationTitle("Report to Paizo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(run?.isWorking == true)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Submit", action: submitOrAsk)
                        .disabled(draft?.canSubmit != true || run?.isWorking == true)
                        .accessibilityIdentifier("reportSubmit")
                }
            }
        }
        .sheetFrame(minWidth: 480, minHeight: 600)
        // A report under way isn't left by a swipe or Escape: it would go on unseen, and might save.
        .interactiveDismissDisabled(run?.isWorking == true)
        .onAppear(perform: start)
        .onDisappear(perform: keepSessionEdits)
        .overlay {
            if case .working(let doing) = run?.phase, run?.needsAttention == false { ReportProgress(doing: doing) }
        }
        .sheet(isPresented: needsAttention) {
            if let run {
                ReportAttentionSheet(run: run, signIn: { account in send(signingInWith: account) },
                                     sendAnyway: sendAnyway, markReported: markReported)
            }
        }
        .confirmationDialog("This table was reported on \(lastReport?.day ?? ""). Report it again?",
                            isPresented: $isAskingToRepeat, titleVisibility: .visible) {
            Button("Report Again") { send() }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// The session reported, while it is there.
    private var session: OrgPlaySession? { model.orgPlaySession(target.orgPlaySessionID) }

    private var lastReport: SessionReport? {
        draft.flatMap { model.library.lastReport(scenarioID: $0.scenarioID, partyID: $0.partyID) }
    }

    /// Whether the sheet over this one is up; closing it by hand goes back to the form.
    private var needsAttention: Binding<Bool> {
        Binding(get: { run?.needsAttention ?? false },
                set: { isShown in
                    if !isShown { run?.edit() }
                })
    }

    private func start() {
        guard draft == nil, let session, let fresh = model.library.reportDraft(for: session) else { return }
        draft = fresh
        keptSessionDraft = fresh
        startRun()
    }

    // MARK: Sending

    /// A run on a page of its own. Signing out starts a new one, so the old page's paizo.com sign-in goes with it.
    private func startRun() {
        run = ReportRun(page: model.makeReportPage(), credentials: model.paizoCredentials)
    }

    private func submitOrAsk() {
        if lastReport == nil { send() } else { isAskingToRepeat = true }
    }

    private func send(signingInWith account: Credentials? = nil) {
        guard let draft, let run else { return }
        Task {
            await run.submit(draft, signingInWith: account)
            finishIfReported()
        }
    }

    private func sendAnyway() {
        guard let run else { return }
        Task {
            await run.sendAnyway()
            finishIfReported()
        }
    }

    private func finishIfReported() {
        guard let run else { return }
        // The report went on, but the GM should know the Keychain didn't keep, or forget, the account.
        if let problem = run.keychainProblem { model.errorMessage = "The Paizo account: \(problem)" }
        guard run.phase == .reported, let record = run.record else { return }
        keep(record)
    }

    /// The GM finished the report by hand on paizo.com's page: keep it as sent from the sheet.
    private func markReported() {
        guard let draft else { return }
        keep(draft.report())
    }

    /// Keeps the report on its session, which takes the sheet's edits first (R14.9).
    private func keep(_ report: SessionReport) {
        keepSessionEdits()
        model.markReported(orgPlaySession: target.orgPlaySessionID, with: report)
        dismiss()
    }

    // MARK: Keeping the edits (R14.24)

    /// Keeps the sheet's edits on the session when it closes or reports; nothing when they are already kept.
    private func keepSessionEdits() {
        guard let draft, draft != keptSessionDraft else { return }
        let conflicts = model.library.keepEdits(of: draft, onOrgPlaySession: target.orgPlaySessionID)
        keptSessionDraft = draft
        tellOfKeptNumbers(conflicts, in: draft)
    }

    /// Says which numbers typed here differ from what People already has, which are kept there (R14.12.4).
    private func tellOfKeptNumbers(_ conflicts: [UUID: NumbersConflict], in draft: ReportDraft) {
        let lines = draft.players.compactMap { player -> String? in
            guard let conflict = conflicts[player.id], !conflict.isEmpty else { return nil }
            let kept = [conflict.societyID.map { "Org Play ID \($0)" },
                        conflict.characterNumber.map { "character number \($0)" }].compactMap(\.self)
            return "\(player.name): People keeps \(kept.joined(separator: " and "))."
        }
        guard !lines.isEmpty else { return }
        model.errorMessage = "Some numbers differ from People's, which were kept. " + lines.joined(separator: " ")
    }
}

/// What the report is doing, over the sheet while it runs.
struct ReportProgress: View {
    let doing: String

    var body: some View {
        ZStack {
            Rectangle().fill(.background.opacity(0.7)).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                Text(doing).font(.callout)
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reportProgress")
    }
}
