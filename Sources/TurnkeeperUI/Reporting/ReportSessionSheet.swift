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
/// paizo.com doesn't know, anything paizo.com says) comes up in a sheet over this one. What the GM enters is kept
/// as it is entered, and is there again when the sheet closed without a report (R13.14).
struct ReportSessionSheet: View {
    let target: ReportTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReportDraft?
    @State private var run: ReportRun?
    @State private var isAskingToRepeat = false
    /// When the sheet opened: the date of every fresh draft, so a draft nobody touched equals a fresh one.
    @State private var openedAt = Date()
    /// Whether the GM has been told that what they enter can't be kept, which is said once.
    @State private var hasToldOfKeeping = false

    var body: some View {
        NavigationStack {
            Group {
                if let draft = Binding(remembered) {
                    ReportForm(draft: draft, parties: parties, actions: formActions)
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
        guard draft == nil, let party = parties.first(where: { $0.id == target.partyID }) ?? parties.first,
              var opening = fresh(for: party.id) else { return }
        restoreKept(into: &opening)
        draft = opening
        startRun()
    }

    // MARK: What the sheet remembers (R13.14)

    /// The draft, kept on every change.
    private var remembered: Binding<ReportDraft?> {
        Binding(get: { draft },
                set: { changed in
                    draft = changed
                    if let changed { remember(changed) }
                })
    }

    private var formActions: ReportFormActions {
        ReportFormActions(chooseTable: choose, startOver: startOver, signedOut: startRun)
    }

    /// What the sheet opens with for a table when nothing is kept: its players, the event's default GM, and the
    /// GM and slow tracks of its last report.
    private func fresh(for partyID: UUID) -> ReportDraft? {
        guard let scenario, let party = parties.first(where: { $0.id == partyID }) else { return nil }
        return model.library.reportDraft(scenario: scenario, party: party, date: openedAt)
    }

    private func restoreKept(into draft: inout ReportDraft) {
        guard let kept = model.reportDrafts.kept(scenarioID: draft.scenarioID, partyID: draft.partyID) else { return }
        draft.restore(kept.entry)
    }

    /// Keeps what the draft holds for its table, or nothing when it is as a fresh one.
    private func remember(_ draft: ReportDraft) {
        guard let fresh = fresh(for: draft.partyID) else { return }
        keeping { try $0.remember(draft.entry, unless: fresh.entry) }
    }

    private func forgetKept() {
        guard let draft else { return }
        keeping { try $0.forget(scenarioID: draft.scenarioID, partyID: draft.partyID) }
    }

    /// Changes what is kept. A file that can't be written is said once, not on every key.
    private func keeping(_ change: (inout ReportDraftStore) throws -> Void) {
        do {
            try change(&model.reportDrafts)
        } catch {
            if !hasToldOfKeeping { model.errorMessage = error.localizedDescription }
            hasToldOfKeeping = true
        }
    }

    /// Another table: its players, with the date, the GM and the checkboxes as they are, unless something is kept
    /// for that table, which comes back instead.
    private func choose(_ party: Party) {
        guard var next = draft else { return }
        next.choose(party)
        if let last = model.library.lastReport(scenarioID: next.scenarioID, partyID: party.id) {
            next.prefill(from: last)
        }
        restoreKept(into: &next)
        remembered.wrappedValue = next
    }

    /// Forgets what is kept for the table and shows a fresh draft.
    private func startOver() {
        guard let partyID = draft?.partyID else { return }
        forgetKept()
        draft = fresh(for: partyID)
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
        model.library.save(record)
        forgetKept()
        dismiss()
    }

    /// The GM finished the report by hand on paizo.com's page: keep it as sent from the sheet.
    private func markReported() {
        guard let draft else { return }
        model.library.save(draft.report())
        forgetKept()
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
