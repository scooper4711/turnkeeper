import Foundation

/// What the GM chose to fill in from a read form (R14.29.7): a number read for a seat is on until the GM turns it
/// off, and a number no seat could be told for is off until the GM gives it a seat. A seat takes one number.
public struct FormFillChoices: Sendable, Hashable {
    public let reading: FormReading
    /// The seats whose finding the GM turned off.
    private var declinedSeatIDs: Set<UUID> = []
    /// The seat the GM gave each unassigned number to.
    private var seatIDOfNumber: [FormNumber: UUID] = [:]

    public init(_ reading: FormReading) {
        self.reading = reading
    }

    public func isOn(_ finding: FormFinding) -> Bool {
        !declinedSeatIDs.contains(finding.seatID)
    }

    /// Turns a seat's finding on or off. Turned on, it is the seat's number: one the GM gave the seat is taken back.
    public mutating func setIsOn(_ isOn: Bool, for finding: FormFinding) {
        guard isOn else {
            declinedSeatIDs.insert(finding.seatID)
            return
        }
        declinedSeatIDs.remove(finding.seatID)
        seatIDOfNumber = seatIDOfNumber.filter { $0.value != finding.seatID }
    }

    /// The seat the GM gave an unassigned number to; nil while it has none.
    public func seatID(of unassigned: UnassignedNumber) -> UUID? {
        seatIDOfNumber[unassigned.number]
    }

    /// Gives an unassigned number to a seat, or to no one.
    public mutating func give(_ unassigned: UnassignedNumber, to seatID: UUID?) {
        seatIDOfNumber[unassigned.number] = seatID
    }

    /// The seats an unassigned number can go to: those of the session with an empty field that the number agrees
    /// with, and that take no other number, from a finding that is on or from the GM.
    public func seats(toGive unassigned: UnassignedNumber, in session: OrgPlaySession) -> [Seat] {
        let found = Set(reading.findings.filter(isOn).map(\.seatID))
        let given = Set(seatIDOfNumber.filter { $0.key != unassigned.number }.values)
        return session.seatsLackingNumbers.filter {
            $0.agrees(with: unassigned.number) && !found.contains($0.id) && !given.contains($0.id)
        }
    }

    /// Whether Fill In has anything to fill in.
    public var isAnythingOn: Bool { !fillings.isEmpty }

    /// The numbers to fill in, each on its seat: the findings that are on, then the numbers the GM gave a seat.
    public var fillings: [SeatFilling] {
        let found = reading.findings.filter(isOn).map { SeatFilling(seatID: $0.seatID, number: $0.number) }
        let given = reading.unassigned.compactMap { unassigned in
            seatIDOfNumber[unassigned.number].map { SeatFilling(seatID: $0, number: unassigned.number) }
        }
        return found + given
    }
}

/// A number to fill in on a seat.
public struct SeatFilling: Sendable, Hashable {
    public var seatID: UUID
    public var number: FormNumber

    public init(seatID: UUID, number: FormNumber) {
        self.seatID = seatID
        self.number = number
    }
}

public extension OrgPlaySession {
    /// Fills in numbers read on the form, as if the GM typed them on the seats (R14.29.8): only the fields a seat
    /// has empty now, so a number typed meanwhile, here or on another device, is never overwritten, and a seat whose
    /// filled field is another number's takes nothing, so no pair is made that is on nobody's row. A seat that has
    /// left takes nothing. The numbers go to the people as typed ones do (R14.12.4).
    mutating func fillEmptyNumbers(_ fillings: [SeatFilling]) {
        for filling in fillings {
            guard let index = seats.firstIndex(where: { $0.id == filling.seatID && !$0.isTableBuddy }) else {
                continue
            }
            guard seats[index].agrees(with: filling.number) else { continue }
            if seats[index].lacksSocietyID { seats[index].societyID = filling.number.societyID }
            if seats[index].lacksCharacterNumber { seats[index].characterNumber = filling.number.characterNumber }
        }
    }
}
