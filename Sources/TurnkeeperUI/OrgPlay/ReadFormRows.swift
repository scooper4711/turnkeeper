import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The numbers a read form gives to seats (R14.29.7): a row for each seat with what would be filled in, the form's
/// own text under it, and a switch that is on until the GM turns it off.
struct FormFindingsSection: View {
    let session: OrgPlaySession
    @Binding var choices: FormFillChoices

    var body: some View {
        if !choices.reading.findings.isEmpty {
            PaintedSection {
                ForEach(choices.reading.findings) { finding in
                    if let seat = session.seats.first(where: { $0.id == finding.seatID }) {
                        FormFindingRow(finding: finding, seat: seat, isOn: isOn(finding))
                    }
                }
            } header: {
                Text("Read for the seats")
            } footer: {
                Text("Only empty fields are filled in. Check each number against the form first.")
            }
        }
    }

    private func isOn(_ finding: FormFinding) -> Binding<Bool> {
        Binding { choices.isOn(finding) } set: { choices.setIsOn($0, for: finding) }
    }
}

/// "Kyra (A. Player)", "Org Play ID 123456, character 2003" and the row of the form it was read from.
private struct FormFindingRow: View {
    let finding: FormFinding
    let seat: Seat
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(seat.nameWithPlayer).paintedValue()
                Text(finding.fillText).monospacedDigit().paintedLabel { $0.font(.subheadline) }
                FormReadText(text: finding.readText)
            }
        }
        .paintedAccent(font: .system)
        .accessibilityIdentifier("readFormFinding.\(seat.characterName)")
    }
}

/// The numbers a read form could give to no seat (R14.29.4): each with the seats that still have an empty field to
/// pick from, and no one picked until the GM does.
struct UnassignedNumbersSection: View {
    let session: OrgPlaySession
    @Binding var choices: FormFillChoices

    var body: some View {
        if !choices.reading.unassigned.isEmpty {
            PaintedSection {
                ForEach(choices.reading.unassigned) { unassigned in
                    UnassignedNumberRow(unassigned: unassigned,
                                        seats: choices.seats(toGive: unassigned, in: session),
                                        seatID: seatID(of: unassigned))
                }
            } header: {
                Text("Not matched to a seat")
            } footer: {
                Text("Pick the seat a number belongs to, or leave it out.")
            }
        }
    }

    /// The seat a number is given to. A seat that has left, or has its numbers by now, is no one.
    private func seatID(of unassigned: UnassignedNumber) -> Binding<UUID?> {
        Binding {
            let seats = choices.seats(toGive: unassigned, in: session)
            return choices.seatID(of: unassigned).flatMap { id in seats.first { $0.id == id }?.id }
        } set: {
            choices.give(unassigned, to: $0)
        }
    }
}

/// "200002-2004" with a menu of seats, and the row of the form it was read from.
private struct UnassignedNumberRow: View {
    let unassigned: UnassignedNumber
    let seats: [Seat]
    @Binding var seatID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Picker(selection: $seatID) {
                Text("No one").tag(UUID?.none)
                ForEach(seats) { Text($0.nameWithPlayer).tag(UUID?.some($0.id)) }
            } label: {
                Text(unassigned.number.text).monospacedDigit().paintedLabel()
            }
            .paintedAccent()
            .accessibilityIdentifier("readFormUnassigned.\(unassigned.number.text)")
            FormReadText(text: unassigned.readText)
        }
    }
}

/// What the form says in a number's row, small, for the GM to check against the paper.
private struct FormReadText: View {
    let text: String

    var body: some View {
        Text(verbatim: "On the form: \(text)").font(.caption).quiet().lineLimit(2)
    }
}
