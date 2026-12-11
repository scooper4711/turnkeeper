import TurnkeeperKit
import SwiftUI

/// The session's seats (R14.4): player, character, level with a stepper, Org Play #, and a warning when the numbers
/// were seen with another character (R14.6), then Who's here? to seat more, which the page opens.
struct OrgPlaySeatsSection: View {
    let session: OrgPlaySession
    let pickPeople: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(session.seats) { seat in
                OrgPlaySeatRow(seat: seat, warning: warning(for: seat), level: level(of: seat))
                    .contextMenu {
                        Button("Remove from Session", systemImage: "person.badge.minus", role: .destructive) {
                            model.removeSeat(seat, from: session.id)
                        }
                    }
                if let offer = model.tableBuddyLevelOffer(for: seat, in: session) {
                    tableBuddyOffer(offer, for: seat)
                }
            }
            if session.seats.isEmpty { Text("No one is seated yet.").foregroundStyle(.secondary) }
            Button("Who's here?", systemImage: "person.badge.plus", action: pickPeople)
                .accessibilityIdentifier("whosHere")
        } header: {
            Text("Seats")
        }
    }

    /// "Table Buddy should be level 3: Change", offered once players sat down or left; never applied without the GM
    /// (R14.27). Keep stops this offer until the Guide's level changes again.
    private func tableBuddyOffer(_ level: Int, for seat: Seat) -> some View {
        HStack {
            Label("Table Buddy \(seat.characterName) should be level \(level)", systemImage: "arrow.up.arrow.down")
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("tableBuddyLevelOffer")
            Spacer()
            Button("Keep") {
                model.changeOrgPlaySession(session.id) { $0.keepTableBuddyLevel(against: level, seatID: seat.id) }
            }
            .accessibilityIdentifier("keepTableBuddyLevel")
            Button("Change") {
                model.changeOrgPlaySession(session.id) { $0.takeTableBuddyLevel(level, seatID: seat.id) }
            }
            .accessibilityIdentifier("changeTableBuddyLevel")
        }
        // Two buttons in one row of a list: without this a tap anywhere on the row presses both.
        .buttonStyle(.borderless)
    }

    private func warning(for seat: Seat) -> String? {
        let others = model.library.otherCharacterNames(for: seat)
        return others.isEmpty ? nil : "Seen as \(others.formatted(.list(type: .or)))"
    }

    /// The seat's level; a change goes to the seat and back to the person's character.
    private func level(of seat: Seat) -> Binding<Int> {
        Binding(get: { seat.level },
                set: { level in
                    model.changeOrgPlaySession(session.id) { session in
                        guard let index = session.seats.firstIndex(where: { $0.id == seat.id }) else { return }
                        session.seats[index].level = level
                    }
                    updateCharacterLevel(of: seat, to: level)
                })
    }

    private func updateCharacterLevel(of seat: Seat, to level: Int) {
        guard var player = model.orgPlayPlayer(seat.playerID),
              let index = player.characters.firstIndex(where: { $0.id == seat.characterID }) else { return }
        player.characters[index].level = level
        model.library.save(player)
    }
}

/// "Anna · Kyra · level 10 · 123456-2003", with the "seen as" warning under it.
private struct OrgPlaySeatRow: View {
    let seat: Seat
    let warning: String?
    @Binding var level: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                // A seat without a player's name, as one moved in from a table, shows its character once.
                if seat.playerName.isEmpty {
                    Text(seat.characterName).bold()
                } else {
                    Text(seat.playerName).bold()
                    Text(seat.characterName)
                }
                Spacer()
                Stepper("Level \(level)", value: $level, in: 1...20).fixedSize()
            }
            Text(numberText).font(.caption).foregroundStyle(.secondary)
            if let warning {
                Label(warning, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }
        }
    }

    private var numberText: String {
        if seat.isTableBuddy { return "Table Buddy · not reported" }
        guard !seat.societyID.isEmpty else { return "Org Play # later" }
        return seat.characterNumber.isEmpty ? seat.societyID : "\(seat.societyID)-\(seat.characterNumber)"
    }
}
