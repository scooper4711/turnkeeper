#if os(iOS)
import GameController
#endif
import OrganizedPlay
import PaintedSkins
import PaizoReporting
import SwiftUI
import TurnkeeperKit

/// What a report sheet reports: an Org Play session, whose seats are the table (R14.24). Society events have
/// sessions instead of tables, and home campaigns don't report, so a report always comes from a session.
struct ReportTarget: Identifiable, Hashable {
    let orgPlaySessionID: UUID
    /// Whether the session had a kept form when the sheet was asked for: the sheet then opens wide enough for
    /// the form beside the fields (R14.28.4). Decided once, so a form scanned in the sheet doesn't reopen it.
    var hasFormBeside = false

    var id: UUID { orgPlaySessionID }

    /// Whether the sheet takes the whole screen: on an iPhone or iPad with a form beside it; never on the Mac,
    /// whose sheet is made wider instead.
    var opensFullScreen: Bool {
        #if os(macOS)
        false
        #else
        hasFormBeside
        #endif
    }
}

/// Reports a Society session to Paizo (R13): the date, the GM, the checkboxes and each player, then one of the two
/// buttons the sheet ends in (R14.7). Report to Paizo fills in and saves paizo.com's form; what needs the GM along
/// the way (a sign-in, characters paizo.com doesn't know, anything paizo.com says) comes up in a sheet over this
/// one. Save sends nothing: the GM is done playing, and the session is To report. What the GM enters is kept on the
/// session when the sheet closes, whichever way (R14.24).
struct ReportSessionSheet: View {
    let target: ReportTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReportDraft?
    @State private var run: ReportRun?
    @State private var isAskingToRepeat = false
    /// A session's draft as last kept on it, so closing without a change writes nothing to the session.
    @State private var keptSessionDraft: ReportDraft?
    /// The draft as last kept on the session alone when the app left the foreground, so that writes it once.
    @State private var keptBeforeBackground: ReportDraft?
    /// Scan Form in this sheet: its pickers come up over the sheet, not under it.
    @State private var formScan = FormScan()
    /// Whether the kept form shows beside the fields; the GM can hide it.
    @State private var showsForm = true

    var body: some View {
        NavigationStack {
            Group {
                if let draft = Binding($draft) {
                    ReportWithForm(pdf: showsForm ? keptFormPDF : nil) {
                        ReportForm(draft: draft, session: session)
                    }
                } else {
                    ContentUnavailableView("Nothing to report", systemImage: "paperplane",
                                           description: Text("The session or its scenario is gone."))
                }
            }
            .navigationTitle("Report to Paizo")
            #if os(iOS)
            .onSubmit(saveOnHardwareReturn)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.paintedButton().disabled(run?.isWorking == true)
                }
                ToolbarItem(placement: .primaryAction) {
                    ReportFormMenu(sessionID: target.orgPlaySessionID, showsForm: $showsForm)
                }
                #if os(macOS)
                // Return saves: it keeps the sheet's edits and sends nothing. Reporting sends to paizo.com, so it
                // is a deliberate click, never a key, and stays out of the confirmation placement, which would make
                // it a default button too.
                ToolbarItem(placement: .confirmationAction) {
                    actions.saveButton.paintedButton().keyboardShortcut(.defaultAction)
                }
                ToolbarItem(placement: .primaryAction) { actions.reportButton.paintedButton(.primary) }
                #endif
            }
            #if os(iOS)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if draft != nil { ReportActionBar(actions: actions) }
            }
            #endif
            // After the bars, so the toolbar and the bottom bar are painted too; before the sheets and the dialog
            // attached below, which stay the system's or paint themselves.
            .paintedSheet(isFullScreen: target.opensFullScreen)
        }
        .formScanHost(formScan)
        .sheetFrame(minWidth: target.hasFormBeside ? 1000 : 480, minHeight: 600)
        // A report under way isn't left by a swipe or Escape: it would go on unseen, and might save.
        .interactiveDismissDisabled(run?.isWorking == true)
        .onAppear(perform: open)
        .onDisappear(perform: close)
        // Signing out in Accounts (Settings on the Mac, which can be open beside the sheet) drops the page's own
        // paizo.com sign-in with it. Only Sign Out: a run that forgot a refused password is asking for a new one.
        .onChange(of: model.paizoAccount.signOuts) {
            if run?.isWorking != true { startRun() }
        }
        .overlay {
            if case .working(let doing) = run?.phase, run?.needsAttention == false {
                // Over the painted sheet, but outside it: the board's skin, by the device's style.
                ReportProgress(doing: doing).boardSkin(for: model.game)
            }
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

    /// Save and Report to Paizo, each off while a report is under way; Report to Paizo also until the report has
    /// all paizo.com needs (R13.6).
    #if os(iOS)
    /// Return in a field saves on an iPad with a keyboard, as on the Mac (R14.7). On the screen's keyboard Return
    /// only leaves the field: a tap meant for the keyboard never closes the sheet.
    private func saveOnHardwareReturn() {
        guard GCKeyboard.coalesced != nil, actions.canSave else { return }
        actions.save()
    }
    #endif

    private var actions: ReportActions {
        let isIdle = run?.isWorking != true
        return ReportActions(canSave: draft != nil && isIdle, canReport: draft?.canSubmit == true && isIdle,
                             save: save, report: submitOrAsk)
    }

    /// The session reported, while it is there.
    private var session: OrgPlaySession? { model.orgPlaySession(target.orgPlaySessionID) }

    /// The session's kept form, while its pages are on this device.
    private var keptFormPDF: Data? {
        model.orgPlayForm(of: target.orgPlaySessionID).flatMap(model.pdf(of:))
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
        guard draft == nil, let session, let fresh = model.library.reportDraft(for: session) else { return }
        draft = fresh
        keptSessionDraft = fresh
        startRun()
    }

    private func open() {
        start()
        model.keepBeforeBackground = keepBeforeBackground
    }

    private func close() {
        model.keepBeforeBackground = nil
        keepSessionEdits()
    }

    // MARK: Sending

    /// A run on a page of its own. Signing out in Accounts starts a new one, so the old page's paizo.com sign-in goes
    /// with it.
    private func startRun() {
        run = ReportRun(page: model.makeReportPage(), credentials: model.paizoCredentials)
    }

    private func submitOrAsk() {
        if lastReport == nil { send() } else { isAskingToRepeat = true }
    }

    private func send(signingInWith account: Credentials? = nil) {
        guard let draft, let run else { return }
        Task {
            await model.paizoAccount.sendingReport { await run.submit(draft, signingInWith: account) }
            finishIfReported()
        }
    }

    private func sendAnyway() {
        guard let run else { return }
        Task {
            await model.paizoAccount.sendingReport { await run.sendAnyway() }
            finishIfReported()
        }
    }

    private func finishIfReported() {
        guard let run else { return }
        // The run may have kept a new account, or forgotten a refused one: Accounts shows what is kept.
        model.paizoAccount.refresh()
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

    /// Save (R14.7): keeps the sheet's edits as closing it does, and the GM is done playing, so the session is To
    /// report. Nothing is sent.
    private func save() {
        keepSessionEdits()
        model.library.wrapUp(orgPlaySession: target.orgPlaySessionID)
        dismiss()
    }

    /// Keeps the sheet's edits on the session when it saves, closes or reports; nothing when they are already kept.
    /// After a keep for the background it always keeps, so a number typed, kept and taken out again leaves the
    /// session too.
    private func keepSessionEdits() {
        guard let draft, draft != keptSessionDraft || keptBeforeBackground != nil else { return }
        let conflicts = model.library.keepEdits(of: draft, onOrgPlaySession: target.orgPlaySessionID)
        model.reportEditsKept.note(target.orgPlaySessionID)
        keptSessionDraft = draft
        keptBeforeBackground = nil
        tellOfKeptNumbers(conflicts, in: draft)
    }

    /// Keeps the sheet's edits on the session alone when the app leaves the foreground, where iOS may end it
    /// (#301). The people's numbers wait for the sheet to close, as a number may be half typed. Compared with what the
    /// session last got, so taking an entry out again is kept too.
    private func keepBeforeBackground() {
        guard let draft, draft != (keptBeforeBackground ?? keptSessionDraft) else { return }
        model.library.keepEditsOnSessionOnly(of: draft, onOrgPlaySession: target.orgPlaySessionID)
        keptBeforeBackground = draft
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

/// What the report is doing, over the sheet while it runs: on a panel of the skin of the page or sheet it covers.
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
            .skinPanel { $0.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reportProgress")
    }
}
