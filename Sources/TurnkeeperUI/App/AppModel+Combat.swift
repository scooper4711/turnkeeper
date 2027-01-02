import FightRules
import TurnkeeperKit
import Foundation

/// A planning edit waiting for the GM to confirm, because it would reset a fight in progress.
struct PendingPlanChange: Identifiable {
    let id = UUID()
    let sessionID: UUID
    let apply: () -> Void
}

/// A fight in setup whose plan or party has changed since, waiting for the GM to choose which setup to use.
struct OutdatedFight {
    let sessionID: UUID
    /// The party the fight was asked for, which a rebuilt one takes.
    let party: Party?
}

/// Starting, resuming, resetting and ending fights.
extension AppModel {
    /// Opens the fight for an encounter at a difficulty: the unfinished one if there is one, otherwise a new
    /// one in setup. Closing the board never loses a fight, because pressing Run again comes back to it. A subsystem
    /// that was never begun, nor changed on its board, follows its plan and its party; for a fight the GM is asked.
    func startCombat(encounter: Encounter, variantLabel: String, party: Party?) {
        if let existing = library.unfinishedSession(encounterID: encounter.id, variantLabel: variantLabel) {
            open(existing, party: party)
            return
        }
        guard confirmPlayers(for: encounter, in: party) else { return }
        startNewCombat(encounter: encounter, variantLabel: variantLabel, party: party)
    }

    /// Starts a new fight, leaving any other unfinished one alone: an Org Play session's fight, which must not take
    /// over another session's.
    func startSeparateCombat(encounter: Encounter, variantLabel: String, party: Party?) {
        guard confirmPlayers(for: encounter, in: party) else { return }
        startNewCombat(encounter: encounter, variantLabel: variantLabel, party: party)
    }

    /// Ends any unfinished fight for the encounter at that difficulty and starts a new one.
    func startOver(encounter: Encounter, variantLabel: String, party: Party?) {
        guard confirmPlayers(for: encounter, in: party) else { return }
        if let existing = library.unfinishedSession(encounterID: encounter.id, variantLabel: variantLabel) {
            finishSession(existing.id)
        }
        startNewCombat(encounter: encounter, variantLabel: variantLabel, party: party)
    }

    /// The fight for an encounter at a difficulty that has real state to lose, if any.
    func inProgressSession(encounterID: UUID, variantLabel: String) -> CombatSession? {
        library.unfinishedSession(encounterID: encounterID, variantLabel: variantLabel).flatMap {
            $0.isInProgress ? $0 : nil
        }
    }

    /// Whether a change to an encounter difficulty would have to wait for the GM to agree to reset its fight. A list
    /// row's swipe or drag can't wait: SwiftUI takes the row away at once, so those are turned off meanwhile (#378).
    func isFightInProgress(encounterID: UUID, variantLabel: String) -> Bool {
        inProgressSession(encounterID: encounterID, variantLabel: variantLabel) != nil
    }

    func resumeCombat(_ id: UUID) {
        guard let session = library.sessions.first(where: { $0.id == id }) else { return }
        open(session, party: party(session.partyID))
    }

    func closeBoard() {
        activeSessionID = nil
    }

    /// Deletes a fight, which can't be undone; the next Run builds a fresh one. When the board shows it, the board is
    /// closed first, as End Combat does.
    func deleteFight(_ id: UUID) {
        if activeSessionID == id { closeBoard() }
        library.deleteSession(id)
    }

    /// Marks a fight over. It leaves Saved fights, and the next Run builds a fresh one.
    func finishSession(_ id: UUID) {
        guard var session = library.sessions.first(where: { $0.id == id }) else { return }
        session.finishedAt = Date()
        library.save(session)
    }

    /// Takes a finished fight up again.
    func reopenSession(_ id: UUID) {
        guard var session = library.sessions.first(where: { $0.id == id }) else { return }
        session.finishedAt = nil
        library.save(session)
    }

    /// The opening state of a session's encounter as it is planned now, for Reset Combat.
    func freshState(for session: CombatSession) -> CombatState? {
        guard let encounter = encounter(session.encounterID) else { return nil }
        return CombatSetup.state(for: encounter.variant(session.variantLabel), party: party(session.partyID)) {
            entry($0)
        }
    }

    /// The opening run of a session's subsystem as its encounter is planned now, for Reset. An encounter that has
    /// since become a fight gives the session's own type.
    func freshRun(for session: CombatSession) -> SubsystemRun? {
        guard let encounter = encounter(session.encounterID),
              let kind = encounter.subsystemKind ?? session.subsystem?.plan.kind else { return nil }
        return SubsystemSetup.run(for: encounter.variant(session.variantLabel), kind: kind,
                                  party: party(session.partyID))
    }

    /// Shows a session's board. When its plan or party has changed since, a subsystem is built again first (see
    /// `CombatSession.isOutdated`), and for a fight the GM is asked (`isFightOutdated`).
    private func open(_ session: CombatSession, party: Party?) {
        if let encounter = encounter(session.encounterID), isFightOutdated(session, encounter, party) {
            outdatedFight = OutdatedFight(sessionID: session.id, party: party)
            return
        }
        guard let encounter = encounter(session.encounterID), session.isOutdated(by: encounter, party: party),
              let scenario = scenario(encounter.scenarioID) else {
            activeSessionID = session.id
            return
        }
        rebuild(session, of: encounter, in: scenario, party: party)
    }

    private func isFightOutdated(_ session: CombatSession, _ encounter: Encounter, _ party: Party?) -> Bool {
        let fresh = CombatSetup.state(for: encounter.variant(session.variantLabel), party: party) { entry($0) }
        return session.isFightOutdated(by: fresh, encounter: encounter, party: party)
    }

    /// The GM's answer about an outdated fight: build it again from its plan, dropping what was set up on its board.
    /// One that has begun or ended meanwhile, on another device, opens as it is.
    func useNewPlan(for fight: OutdatedFight) {
        guard let session = library.sessions.first(where: { $0.id == fight.sessionID && !$0.isDeleted }) else { return }
        guard !session.isInProgress, !session.isFinished, let encounter = encounter(session.encounterID),
              let scenario = scenario(encounter.scenarioID) else {
            activeSessionID = session.id
            return
        }
        rebuild(session, of: encounter, in: scenario, party: fight.party)
    }

    /// The GM's other answer: open the fight as it was set up. It keeps its own party, whose characters are on its
    /// board, so with another party chosen Run asks again until the fight starts.
    func keepSetup(of fight: OutdatedFight) {
        library.keepSetup(of: fight.sessionID)
        activeSessionID = fight.sessionID
    }

    /// Builds a session again from its encounter's plan, for a party, and shows its board.
    private func rebuild(_ session: CombatSession, of encounter: Encounter, in scenario: Scenario, party: Party?) {
        guard confirmPlayers(for: encounter, in: party) else { return }
        var rebuilt = session
        rebuilt.partyID = party.map { settleTableBuddies($0, in: scenario) }?.id
        if rebuilt.subsystem == nil {
            rebuilt.state = freshState(for: rebuilt) ?? rebuilt.state
        } else {
            rebuilt.subsystem = freshRun(for: rebuilt)
        }
        library.save(rebuilt)
        activeSessionID = rebuilt.id
    }

    // MARK: Planning edits during a fight

    /// Applies a change to an encounter difficulty's creatures or events, first asking when a fight in
    /// progress would be reset by it.
    func changeVariant(encounterID: UUID, variantLabel: String, apply: @escaping () -> Void) {
        guard let session = inProgressSession(encounterID: encounterID, variantLabel: variantLabel) else {
            apply()
            return
        }
        pendingPlanChange = PendingPlanChange(sessionID: session.id, apply: apply)
    }

    /// Changes one difficulty of an encounter, asking first when that would reset a fight in progress. An edit that
    /// changes nothing doesn't ask.
    func editVariant(encounterID: UUID, variantLabel: String, edit: @escaping (inout EncounterVariant) -> Void) {
        guard let variant = encounter(encounterID)?.variant(variantLabel) else { return }
        var edited = variant
        edit(&edited)
        guard edited != variant else { return }
        changeVariant(encounterID: encounterID, variantLabel: variantLabel) { [self] in
            saveVariant(encounterID: encounterID, variantLabel: variantLabel, edit: edit)
        }
    }

    /// Changes the subsystem planned at one difficulty, asking first when that would reset a run in progress. A
    /// field that sets the value it already has changes nothing, so it doesn't ask. Neither does what the players
    /// see, which the run in progress takes over.
    func editPlan(encounterID: UUID, variantLabel: String, edit: @escaping (inout SubsystemPlan) -> Void) {
        guard let plan = encounter(encounterID)?.plan(variantLabel) else { return }
        var edited = plan
        edit(&edited)
        guard edited != plan else { return }
        if edited.differsOnlyInPlayerSettings(from: plan) {
            saveVariant(encounterID: encounterID, variantLabel: variantLabel) { $0.editPlan(of: plan.kind, edit) }
            showPlayers(edited, in: inProgressSession(encounterID: encounterID, variantLabel: variantLabel))
            return
        }
        editVariant(encounterID: encounterID, variantLabel: variantLabel) { $0.editPlan(of: plan.kind, edit) }
    }

    /// The GM confirmed: end the fight the edit would have reset, then apply the edit.
    func confirm(_ pending: PendingPlanChange) {
        pendingPlanChange = nil
        finishSession(pending.sessionID)
        pending.apply()
    }

    private func saveVariant(encounterID: UUID, variantLabel: String, edit: (inout EncounterVariant) -> Void) {
        guard var edited = encounter(encounterID) else { return }
        var variant = edited.variant(variantLabel)
        edit(&variant)
        edited.setVariant(variant)
        library.save(edited)
    }

    /// Applies a plan's player settings to a run of it. One that wasn't begun takes the whole plan when it is opened.
    private func showPlayers(_ plan: SubsystemPlan, in session: CombatSession?) {
        guard var session else { return }
        session.subsystem?.plan.takePlayerSettings(from: plan)
        library.save(session)
    }

    /// Whether the encounter has the players it needs, telling the GM when it doesn't.
    func confirmPlayers(for encounter: Encounter, in party: Party?) -> Bool {
        guard encounter.canRun(with: party) else {
            errorMessage = encounter.needsPlayersMessage
            return false
        }
        return true
    }

    private func startNewCombat(encounter: Encounter, variantLabel: String, party: Party?) {
        guard let scenario = scenario(encounter.scenarioID) else { return }
        let party = party.map { settleTableBuddies($0, in: scenario) }
        var context = SessionContext(campaignID: scenario.campaignID, encounterID: encounter.id,
                                     variantLabel: variantLabel, name: "\(encounter.name) · \(variantLabel)")
        context.partyID = party?.id
        var session = CombatSession(context: context, state: CombatState())
        let variant = encounter.variant(variantLabel)
        if let kind = encounter.subsystemKind {
            session.subsystem = SubsystemSetup.run(for: variant, kind: kind, party: party)
        } else {
            session.state = CombatSetup.state(for: variant, party: party) { entry($0) }
        }
        library.save(session)
        activeSessionID = session.id
    }
}
