import TurnkeeperKit
import Foundation

/// Run for (R14.25): in a Society event a scenario's fights are run for one of its sessions, whose table the board
/// shows, or as a trial run with stand-ins, which lands in Other fights. Elsewhere they are run for a party.
extension AppModel {
    /// A scenario's live sessions, the newest first.
    func orgPlaySessions(of scenario: Scenario) -> [OrgPlaySession] {
        library.orgPlaySessions(of: scenario)
    }

    /// The sessions a scenario's fights can be run for: its live sessions not yet reported, the newest first.
    func runForSessions(of scenario: Scenario) -> [OrgPlaySession] {
        orgPlaySessions(of: scenario).filter { $0.reportID == nil }
    }

    /// The table a scenario's page and its encounters start with: in a Society event the table of its current
    /// session (a session not yet reported, one being played first), else the trial run's; elsewhere the
    /// campaign's party.
    func defaultRunTable(for scenario: Scenario?) -> Party? {
        guard let scenario else { return nil }
        guard isSociety(scenario.campaignID) else { return defaultParty(for: scenario.campaignID) }
        if let session = library.currentOrgPlaySession(of: scenario) {
            return library.table(for: session)
        }
        return library.trialTable(for: scenario)
    }

    /// The table an encounter's page starts with: in a Society event the session whose unfinished fight of the
    /// encounter is the newest, so Resume finds it (R14.25); else the scenario's.
    func startingRunTable(for encounter: Encounter, in scenario: Scenario?) -> Party? {
        guard let scenario, isSociety(scenario.campaignID),
              let tableID = library.sessionTableID(resuming: encounter.id, in: scenario) else {
            return defaultRunTable(for: scenario)
        }
        return party(tableID)
    }

    /// The difficulty an encounter's page shows for a table: that of the table's unfinished fight of it, so Resume
    /// shows, else the one the table plays the scenario at.
    func runLabel(for encounter: Encounter, table: Party?, in scenario: Scenario) -> String? {
        if let table, library.isTrialTable(table.id),
           let fight = library.unfinishedTrialFight(encounterID: encounter.id, variantLabel: nil, table: table) {
            return fight.variantLabel
        }
        return runLabel(for: table, in: scenario)
    }

    /// The difficulty a table plays a scenario at: a session's own (R14.21), else the one the table's points
    /// pick; nil when neither says.
    func runLabel(for table: Party?, in scenario: Scenario) -> String? {
        if let session = orgPlaySession(table: table?.id) { return library.difficulty(of: session) }
        guard let table else { return nil }
        return scenario.difficulty(for: table)?.label
    }

    /// Runs an encounter at a difficulty for a table. A session's fight is recorded on the session; a trial run
    /// takes up an unfinished Other fight, else starts one apart from the sessions'; any other table runs as Run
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

    /// The unfinished fight Run goes back to for a table: a session's own, an Other fight for a trial run, else any.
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
