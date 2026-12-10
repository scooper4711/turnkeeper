import TurnkeeperKit
import Foundation

/// Run for (R14.25): in a Society event a scenario's fights are run for one of its sessions, whose table the board
/// shows, or as a trial run with stand-ins, which lands in Other fights. Elsewhere they are run for a party.
extension AppModel {
    /// A scenario's live sessions, the newest first.
    func orgPlaySessions(of scenario: Scenario) -> [OrgPlaySession] {
        library.orgPlaySessions(in: scenario.campaignID).filter { $0.scenarioID == scenario.id }
    }

    /// The sessions a scenario's fights can be run for: its live sessions not yet reported, the newest first.
    func runForSessions(of scenario: Scenario) -> [OrgPlaySession] {
        orgPlaySessions(of: scenario).filter { $0.reportID == nil }
    }

    /// The table a scenario's page and its encounters start with: in a Society event the table of the newest
    /// session being played, else the trial run's; elsewhere the campaign's party.
    func defaultRunTable(for scenario: Scenario?) -> Party? {
        guard let scenario else { return nil }
        guard isSociety(scenario.campaignID) else { return defaultParty(for: scenario.campaignID) }
        if let playing = runForSessions(of: scenario).first(where: { $0.step == .playing }) {
            return library.table(for: playing)
        }
        return library.trialTable(for: scenario)
    }

    /// The difficulty a table plays a scenario at: a session's own (R14.21), else the one the table's points
    /// pick; nil when neither says.
    func runLabel(for table: Party?, in scenario: Scenario) -> String? {
        if let session = orgPlaySession(table: table?.id) { return library.difficulty(of: session) }
        guard let table else { return nil }
        return scenario.difficulty(for: table)?.label
    }

    /// Runs an encounter at a difficulty for a table. A session's fight is recorded on the session; a trial run
    /// takes up its own unfinished fight, else starts one apart from the sessions'; any other table runs as Run
    /// always has.
    func run(encounter: Encounter, variantLabel: String, table: Party?) {
        if let session = orgPlaySession(table: table?.id) {
            startFight(encounter: encounter, variantLabel: variantLabel, for: session)
        } else if let table, library.isTrialTable(table.id) {
            if let own = unfinishedFight(encounterID: encounter.id, variantLabel: variantLabel, table: table) {
                resumeCombat(own.id)
            } else {
                startSeparateCombat(encounter: encounter, variantLabel: variantLabel, party: table)
            }
        } else {
            startCombat(encounter: encounter, variantLabel: variantLabel, party: table)
        }
    }

    /// Ends the table's unfinished fight of an encounter at a difficulty and starts a new one.
    func startOver(encounter: Encounter, variantLabel: String, table: Party?) {
        guard isRunFor(table) else {
            startOver(encounter: encounter, variantLabel: variantLabel, party: table)
            return
        }
        guard confirmPlayers(for: encounter, in: table) else { return }
        if let own = unfinishedFight(encounterID: encounter.id, variantLabel: variantLabel, table: table) {
            finishSession(own.id)
        }
        run(encounter: encounter, variantLabel: variantLabel, table: table)
    }

    /// The unfinished fight Run goes back to for a table: a session's own, a trial run's own, else any.
    func unfinishedFight(encounterID: UUID, variantLabel: String, table: Party?) -> CombatSession? {
        guard let table, isRunFor(table) else {
            return library.unfinishedSession(encounterID: encounterID, variantLabel: variantLabel)
        }
        if let session = orgPlaySession(table: table.id) {
            return library.unfinishedFight(encounterID: encounterID, variantLabel: variantLabel, of: session)
        }
        return library.unfinishedTrialFight(encounterID: encounterID, variantLabel: variantLabel, table: table)
    }

    /// The table's fight of an encounter at a difficulty that has real state to lose, if any.
    func inProgressFight(encounterID: UUID, variantLabel: String, table: Party?) -> CombatSession? {
        unfinishedFight(encounterID: encounterID, variantLabel: variantLabel, table: table)
            .flatMap { $0.isInProgress ? $0 : nil }
    }

    /// Whether a table is a session's or a trial run's, the tables Run for picks.
    private func isRunFor(_ table: Party?) -> Bool {
        guard let table else { return false }
        return orgPlaySession(table: table.id) != nil || library.isTrialTable(table.id)
    }
}
