import OrganizedPlay
import PaizoReporting
import SwiftUI
import TurnkeeperKit

/// What a report sheet reports: a scenario, and the table to start from when its page had one chosen, or an Org
/// Play session, whose seats are the table (R14.24).
struct ReportTarget: Identifiable, Hashable {
    let scenarioID: UUID
    var partyID: UUID?
    var orgPlaySessionID: UUID?

    var id: UUID { orgPlaySessionID ?? scenarioID }
}

extension ReportTarget {
    init(session: OrgPlaySession) {
        self.init(scenarioID: session.scenarioID, partyID: session.tableID, orgPlaySessionID: session.id)
    }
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
    /// A session's draft as last kept on it, so closing without a change writes nothing to the session.
    @State private var keptSessionDraft: ReportDraft?

    var body: some View {
        NavigationStack {
            Group {
                if let draft = Binding(remembered) {
                    ReportForm(draft: draft, parties: parties, session: session, actions: formActions)
                } else {
                    ContentUnavailableView("Nothing to report", systemImage: "paperplane",
                                           description: Text(emptyReason))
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

    private var scenario: Scenario? { model.scenario(target.scenarioID) }
    private var campaign: Campaign? { model.campaign(scenario?.campaignID) }
    /// The tables to choose from; none for a session, whose seats are its table.
    private var parties: [Party] {
        guard target.orgPlaySessionID == nil else { return [] }
        return campaign.map { model.shownParties(in: $0.id) } ?? []
    }

    /// The session reported, while it is there; nil for a table's report.
    private var session: OrgPlaySession? { model.orgPlaySession(target.orgPlaySessionID) }

    private var emptyReason: String {
        target.orgPlaySessionID == nil ? "The scenario's event has no table." : "The session or its scenario is gone."
    }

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
        guard draft == nil else { return }
        if target.orgPlaySessionID != nil {
            startFromSession()
            return
        }
        guard let party = parties.first(where: { $0.id == target.partyID }) ?? parties.first,
              let fresh = fresh(for: party.id) else { return }
        draft = model.reportDrafts.opening(from: fresh)
        startRun()
    }

    // MARK: What the sheet remembers (R13.14)

    /// The draft, kept on every change.
    private var remembered: Binding<ReportDraft?> {
        Binding(get: { draft },
                set: { changed in
                    draft = changed
                    // A session keeps its edits on itself when the sheet closes (R14.24).
                    if let changed, target.orgPlaySessionID == nil { remember(changed) }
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

    /// Another table: what is kept for it, else its fresh draft. Nothing is carried over from the table shown and
    /// nothing is written (R13.14.4): each table remembers its own.
    private func choose(_ party: Party) {
        guard let fresh = fresh(for: party.id) else { return }
        draft = model.reportDrafts.opening(from: fresh)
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
        keep(record)
    }

    /// The GM finished the report by hand on paizo.com's page: keep it as sent from the sheet.
    private func markReported() {
        guard let draft else { return }
        keep(draft.report())
    }

    /// Keeps the report: on its session, which takes the sheet's edits first (R14.9), else as the table's,
    /// forgetting what the sheet kept for it.
    private func keep(_ report: SessionReport) {
        if let sessionID = target.orgPlaySessionID {
            keepSessionEdits()
            model.markReported(orgPlaySession: sessionID, with: report)
        } else {
            model.library.save(report)
            forgetKept()
        }
        dismiss()
    }

    // MARK: A session's sheet (R14.24)

    private func startFromSession() {
        guard let session, let fresh = model.library.reportDraft(for: session) else { return }
        draft = fresh
        keptSessionDraft = fresh
        startRun()
    }

    /// Keeps the sheet's edits on the session when it closes or reports; nothing when they are already kept.
    private func keepSessionEdits() {
        guard let sessionID = target.orgPlaySessionID, let draft, draft != keptSessionDraft else { return }
        let conflicts = model.library.keepEdits(of: draft, onOrgPlaySession: sessionID)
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
