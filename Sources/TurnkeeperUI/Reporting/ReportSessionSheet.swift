import OrganizedPlay
import PaizoReporting
import SwiftUI
import TurnkeeperKit

/// What a report sheet reports: a scenario, and the table to start from when its page had one chosen.
struct ReportTarget: Identifiable, Hashable {
    let scenarioID: UUID
    var partyID: UUID?

    var id: UUID { scenarioID }
}

/// Reports a Society session to Paizo (R13): the table, the date, the GM, the checkboxes and each player, then
/// Submit, which fills in and saves paizo.com's form. What needs the GM along the way (a sign-in, characters
/// paizo.com doesn't know, anything paizo.com says) comes up in a sheet over this one.
struct ReportSessionSheet: View {
    let target: ReportTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReportDraft?
    @State private var run: ReportRun?
    @State private var isAskingToRepeat = false

    var body: some View {
        NavigationStack {
            Group {
                if let draft = Binding($draft) {
                    ReportForm(draft: draft, parties: parties, lastReport: lastReport, signedOut: startRun)
                } else {
                    ContentUnavailableView("Nothing to report", systemImage: "paperplane",
                                           description: Text("The scenario's event has no table."))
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

    private var scenario: Scenario? { model.scenario(target.scenarioID) }
    private var campaign: Campaign? { model.campaign(scenario?.campaignID) }
    private var parties: [Party] { campaign.map { model.shownParties(in: $0.id) } ?? [] }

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
        guard draft == nil, let scenario, let campaign,
              let party = parties.first(where: { $0.id == target.partyID }) ?? parties.first else { return }
        var draft = ReportDraft(campaign: campaign, scenario: scenario, party: party)
        if let last = model.library.lastReport(scenarioID: scenario.id, partyID: party.id) {
            draft.prefill(from: last)
        }
        self.draft = draft
        startRun()
    }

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
        model.library.save(record)
        dismiss()
    }

    /// The GM finished the report by hand on paizo.com's page: keep it as sent from the sheet.
    private func markReported() {
        guard let draft else { return }
        model.library.save(draft.report())
        dismiss()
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
