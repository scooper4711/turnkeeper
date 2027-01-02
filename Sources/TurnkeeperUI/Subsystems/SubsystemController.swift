import FightRules
import TurnkeeperKit
import Foundation
import Observation

/// Runs a subsystem on the board: changes go through here so they're saved, can be undone, and tell the GM what
/// they reached.
@Observable
@MainActor
final class SubsystemController {
    let sessionID: UUID
    let model: AppModel
    /// What the GM is told, first one showing. Turns wait until they're all gone.
    private(set) var notices: [SubsystemNotice] = []
    /// The ending the GM is asked about, once the notices are gone.
    private(set) var endingToShow: Ending?
    /// Whose turn the next result is for.
    var selection = TurnSelection.next
    /// The GM is asked whether to end a round that someone hasn't acted in.
    var isAskingAboutUnacted = false
    /// The complication or opportunity being made on the spot. Here, not in the tray that offers it: turning an iPhone
    /// builds the tray anew, which would close the sheet over what was typed (#433).
    var newEvent: SubsystemTarget?
    private var undoStack: [SubsystemRun] = []
    private var redoStack: [SubsystemRun] = []

    init(sessionID: UUID, model: AppModel) {
        self.sessionID = sessionID
        self.model = model
    }

    var session: CombatSession? { model.library.sessions.first { $0.id == sessionID } }
    var run: SubsystemRun {
        session?.subsystem ?? SubsystemRun(plan: .starting(.victoryPoints), participants: [])
    }
    /// What the players are shown of the run; nil when its session is gone.
    var playerScreen: PlayerScreenSubsystem? {
        session?.subsystem?.playerScreen { [model] in model.picturePath(handoutID: $0) }
    }

    /// A card's picture, the image of the handout it links; nil without one.
    func picturePath(of target: SubsystemTarget) -> String? {
        target.pictureHandoutID.flatMap(model.picturePath)
    }
    var actor: Participant? { run.actor(for: selection) }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var isBlocked: Bool { !notices.isEmpty || endingToShow != nil }
    var canRecord: Bool { run.hasStarted && !isBlocked && actor != nil }
    /// Whether Begin or Next Round does anything.
    var canAdvance: Bool { run.hasRounds && !isBlocked && !run.isOutOfRounds }
    var isFinished: Bool { session?.isFinished ?? false }

    /// The encounter's name, without the difficulty the session's name carries.
    var encounterName: String {
        session.flatMap { model.encounter($0.encounterID)?.name } ?? session?.name ?? ""
    }

    // MARK: Changes

    /// Applies a change, saving it and keeping the previous run for undo.
    func change(_ edit: (inout SubsystemRun) -> Void) {
        var newRun = run
        edit(&newRun)
        guard newRun != run else { return }
        newRun.isAdjusted = true
        replace(with: newRun)
    }

    /// A complication or opportunity made on the spot joins the run's plan, in play at once.
    func bringUpNew(_ saved: SubsystemTarget) {
        change { run in
            run.plan.setTarget(saved)
            guard let id = run.plan.targets.last?.id else { return }
            run.bringUp(id)
            // Like the planned ones, which are all shown from the start.
            run.revealed.append(id)
        }
    }

    private func replace(with newRun: SubsystemRun) {
        undoStack.append(run)
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack.removeAll()
        save(newRun)
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(run)
        restore(previous)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(run)
        restore(next)
    }

    // MARK: Turns and rounds

    /// The selected player's turn, against a target or none.
    func record(_ action: TurnAction, on targetID: UUID?) {
        guard canRecord, let actor else { return }
        apply(SubsystemAdvancer.record(TurnRequest(action, by: actor.id, on: targetID), in: run))
        selection = .next
    }

    /// The selected player's failure turned into a success by the party's next Edge Point.
    func recordEdge(on targetID: UUID?) {
        guard canRecord, let actor, let request = run.edgeRequest(by: actor.id, on: targetID) else { return }
        apply(SubsystemAdvancer.record(request, in: run))
        selection = .next
    }

    /// What Edge Point would change; "0" when the party has none left.
    func previewEdge(on targetID: UUID?) -> String {
        run.edgeRequest(by: actor?.id ?? UUID(), on: targetID).map { SubsystemAdvancer.preview($0, in: run) } ?? "0"
    }

    /// What a turn's button says it would change.
    func preview(_ action: TurnAction, on targetID: UUID?) -> String {
        let player = actor?.id ?? UUID()
        return SubsystemAdvancer.preview(TurnRequest(action, by: player, on: targetID), in: run)
    }

    /// Begin before round 1, else Next Round, first asking when someone hasn't acted.
    func advance() {
        guard canAdvance else { return }
        if !run.hasStarted {
            apply(SubsystemAdvancer.begin(run))
        } else if run.unacted.isEmpty || run.hasEndedRound {
            // A round already ended (Keep Going, or a raised limit) has had its passes: don't ask again.
            nextRound()
        } else {
            isAskingAboutUnacted = true
        }
    }

    /// Ends the round. Whoever hasn't acted passes, as the GM chose when asked.
    func nextRound() {
        guard canAdvance else { return }
        apply(SubsystemAdvancer.nextRound(run, passingFor: run.unacted.map(\.id)))
        selection = .next
    }

    /// Ends the round without a turn for those who haven't acted. In a chase, unlike passing, it costs nothing.
    func nextRoundWithoutPassing() {
        guard canAdvance else { return }
        apply(SubsystemAdvancer.nextRound(run))
        selection = .next
    }

    /// In a chase, the GM moves the party to an obstacle, such as by a shortcut.
    func moveParty(to position: Int) {
        guard !isBlocked else { return }
        apply(SubsystemAdvancer.moveParty(to: position, in: run))
    }

    /// In a chase, the GM marks an obstacle skipped, such as the other of two ways around, or not.
    func setSkipped(_ id: UUID, _ isSkipped: Bool) {
        guard !isBlocked else { return }
        apply(SubsystemAdvancer.setSkipped(id, isSkipped, in: run))
    }

    /// In a chase, every obstacle needs as many Chase Points as there are players at the table.
    func matchChasePointsToTable() {
        guard !isBlocked else { return }
        apply(SubsystemAdvancer.matchChasePointsToTable(in: run))
    }

    /// In a chase, the GM moves the NPC side forward or back.
    func moveOpponent(by steps: Int) {
        guard !isBlocked else { return }
        apply(SubsystemAdvancer.moveOpponent(by: steps, in: run))
    }

    /// The GM's own change to a total or a target's points.
    func adjust(_ place: PointPlace, by amount: Int) {
        guard !isBlocked else { return }
        apply(SubsystemAdvancer.adjust(place, by: amount, in: run))
    }

    func dismissNotice() {
        guard !notices.isEmpty else { return }
        notices.removeFirst()
    }

    // MARK: The whole run

    /// Puts the run back to before round 1, from the encounter's current plan. It can be undone.
    func reset() {
        guard let session, let fresh = model.freshRun(for: session) else { return }
        clearQuestions()
        replace(with: fresh)
    }

    func keepGoing() {
        endingToShow = nil
    }

    /// Ends the run and closes the board. The next Run starts a new one.
    func end() {
        clearQuestions()
        model.finishSession(sessionID)
        model.closeBoard()
        model.offerDonePlaying(afterFinishing: sessionID)
    }

    func reopen() {
        model.reopenSession(sessionID)
    }

    private func apply(_ advance: SubsystemAdvance) {
        change { $0 = advance.run }
        for notice in advance.notices {
            if case let .ended(ending) = notice.kind {
                endingToShow = ending
            } else {
                notices.append(notice)
            }
        }
    }

    private func restore(_ other: SubsystemRun) {
        clearQuestions()
        save(other)
    }

    /// Drops what was asked or said about a run that is being replaced.
    private func clearQuestions() {
        notices.removeAll()
        endingToShow = nil
        isAskingAboutUnacted = false
        selection = .next
    }

    private func save(_ newRun: SubsystemRun) {
        guard var session else { return }
        session.subsystem = newRun
        model.library.save(session)
    }
}
