import TurnkeeperKit
import SwiftUI

/// The table being built in Who's here? (R14.12): the seats so far, as on the session's page, under their number
/// and the challenge points they make, and Undo for the last seating (R14.12.6).
struct WhosHereTable: View {
    let session: OrgPlaySession
    @Binding var state: WhosHereState
    /// On an iPhone, while the GM searches: one line, so the people found are in view.
    let isFolded: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        if isFolded {
            Section {
                Text(foldedText).foregroundStyle(.secondary)
                    .accessibilityIdentifier("whosHereFoldedTable")
            }
        } else {
            Section {
                SessionSeatRows(session: session, prompts: $state.prompts, flashedSeatID: state.flashedSeatID)
                if session.seats.isEmpty { Text("No one is seated yet.").foregroundStyle(.secondary) }
                undoLine
            } header: {
                Text(title).accessibilityIdentifier("whosHereTableTitle")
            }
        }
    }

    /// "At the table (3) · 14 CP"; without the points until the scenario's levels and the seats give some.
    private var title: String {
        let count = "At the table (\(session.seats.count))"
        guard let points = model.library.challengePoints(of: session) else { return count }
        return "\(count) · \(points.pointsText)"
    }

    /// "At the table: Kyra, Valeros, Amiri".
    private var foldedText: String {
        guard !session.seats.isEmpty else { return "At the table: no one yet" }
        return "At the table: " + session.seats.map(\.characterName).joined(separator: ", ")
    }

    /// "Ben seated" with Undo, until the next seating or until that seat is gone.
    @ViewBuilder
    private var undoLine: some View {
        if let seating = state.lastSeating, model.library.canUndo(seating) {
            HStack {
                Label("\(seating.name) seated", systemImage: "checkmark.circle").foregroundStyle(.green)
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") { undo(seating) }
                    .accessibilityIdentifier("undoSeating")
            }
            // Without this a tap anywhere on the row presses Undo.
            .buttonStyle(.borderless)
        }
    }

    private func undo(_ seating: LastSeating) {
        withAnimation { model.undo(seating) }
        state.lastSeating = nil
    }
}
