import TurnkeeperKit
import Foundation

/// A planning edit waiting for the GM to confirm, because it would reset a fight in progress.
struct PendingPlanChange: Identifiable {
    let id = UUID()
    let sessionID: UUID
    let apply: () -> Void
}

/// Starting, resuming, resetting and ending fights.
extension AppModel {
    /// Opens the fight for an encounter at a difficulty: the unfinished one if there is one, otherwise a new
    /// one in setup. Closing the board never loses a fight, because pressing Run again comes back to it.
    func startCombat(encounter: Encounter, variantLabel: String, party: Party?) {
        if let existing = library.unfinishedSession(encounterID: encounter.id, variantLabel: variantLabel) {
            activeSessionID = existing.id
            return
        }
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

    func resumeCombat(_ id: UUID) {
        activeSessionID = id
    }

    func closeBoard() {
        activeSessionID = nil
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

    /// Changes one difficulty of an encounter, asking first when that would reset a fight in progress.
    func editVariant(encounterID: UUID, variantLabel: String, edit: @escaping (inout EncounterVariant) -> Void) {
        changeVariant(encounterID: encounterID, variantLabel: variantLabel) { [self] in
            guard var edited = encounter(encounterID) else { return }
            var variant = edited.variant(variantLabel)
            edit(&variant)
            edited.setVariant(variant)
            library.save(edited)
        }
    }

    /// Changes the subsystem planned at one difficulty, asking first when that would reset a run in progress. A
    /// field that sets the value it already has changes nothing, so it doesn't ask.
    func editPlan(encounterID: UUID, variantLabel: String, edit: @escaping (inout SubsystemPlan) -> Void) {
        guard let plan = encounter(encounterID)?.plan(variantLabel) else { return }
        var edited = plan
        edit(&edited)
        guard edited != plan else { return }
        editVariant(encounterID: encounterID, variantLabel: variantLabel) { $0.editPlan(of: plan.kind, edit) }
    }

    /// The GM confirmed: end the fight the edit would have reset, then apply the edit.
    func confirm(_ pending: PendingPlanChange) {
        pendingPlanChange = nil
        finishSession(pending.sessionID)
        pending.apply()
    }

    /// Whether the encounter has the players it needs, telling the GM when it doesn't.
    private func confirmPlayers(for encounter: Encounter, in party: Party?) -> Bool {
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
