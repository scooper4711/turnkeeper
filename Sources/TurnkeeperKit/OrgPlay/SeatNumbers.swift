import Foundation

/// What saving a seat's numbers to its person (R14.5) couldn't do: a number the person already has otherwise is kept
/// and named here for the GM, never overwritten.
public struct NumbersConflict: Sendable, Hashable {
    /// The person's own Org Play ID, when the seat's differs.
    public var societyID: String?
    /// The character's own number, when the seat's differs.
    public var characterNumber: String?

    public var isEmpty: Bool { societyID == nil && characterNumber == nil }

    /// What People keeps, for the GM: "Org Play ID 123456 and character number 2003".
    public var keptText: String {
        [societyID.map { "Org Play ID \($0)" }, characterNumber.map { "character number \($0)" }]
            .compactMap(\.self).joined(separator: " and ")
    }
}

/// The numbers a seat held before the GM edited them in one sitting; empty ones correct nothing.
public struct HeldNumbers: Sendable, Hashable {
    public var societyID = ""
    public var characterNumber = ""

    public init(societyID: String = "", characterNumber: String = "") {
        self.societyID = societyID
        self.characterNumber = characterNumber
    }
}

/// One sitting at Who's here? or on a session's page (R14.12.4): what each seat's numbers were when it began, so a
/// number the GM corrects during it can be told from one the person had otherwise. A seat that sits down during the
/// sitting starts from what it was seated with, and a seat that takes another character starts from that character's
/// number.
public struct NumbersSitting: Sendable, Hashable {
    private struct Start: Sendable, Hashable {
        var societyID: String
        var characterID: UUID
        var characterNumber: String
    }

    private var starts: [UUID: Start] = [:]

    /// A sitting that begins with the session as it is.
    public init(_ session: OrgPlaySession) {
        follow(session)
    }

    /// Takes in the seats that sat down or took another character since: what they hold now is where they start.
    /// A seat's Org Play ID starts once, since it is the person's whatever the character.
    public mutating func follow(_ session: OrgPlaySession) {
        for seat in session.seats {
            guard var start = starts[seat.id] else {
                starts[seat.id] = Start(societyID: seat.societyID, characterID: seat.characterID,
                                        characterNumber: seat.characterNumber)
                continue
            }
            guard start.characterID != seat.characterID else { continue }
            start.characterID = seat.characterID
            start.characterNumber = seat.characterNumber
            starts[seat.id] = start
        }
    }

    /// Whether the GM typed on a seat's numbers during the sitting: they differ from what it began with. A seat
    /// the sitting never saw counts, as one whose character it didn't follow. Only such a seat's kept numbers are
    /// worth telling the GM about: an old session's seat keeps the numbers it was played with, whatever its person
    /// has now.
    public func wasEdited(_ seat: Seat) -> Bool {
        guard let start = starts[seat.id], start.characterID == seat.characterID else { return true }
        return seat.societyID != start.societyID || seat.characterNumber != start.characterNumber
    }

    /// What a seat held when the sitting began; nothing for a seat it never saw, or for another character's number.
    public func heldNumbers(of seat: Seat) -> HeldNumbers {
        guard let start = starts[seat.id] else { return HeldNumbers() }
        let number = start.characterID == seat.characterID ? start.characterNumber : ""
        return HeldNumbers(societyID: start.societyID, characterNumber: number)
    }
}

public extension Library {
    /// Saves the Org Play ID and character number typed on a seat to its person and character, filling only empty
    /// ones (R14.5). A number they already have otherwise is kept and returned as a conflict.
    @discardableResult
    mutating func saveNumbers(from seat: Seat) -> NumbersConflict {
        saveNumbers(from: seat, correcting: HeldNumbers())
    }

    /// Saves a seat's numbers as `saveNumbers(from:)` does, for a seat edited in one sitting (R14.12.4): a number
    /// of the person's that is the one the seat held when the sitting began was corrected by the GM, so the person
    /// takes the typed one too. A field left empty changes nothing: the person keeps their number.
    @discardableResult
    mutating func saveNumbers(from seat: Seat, correcting held: HeldNumbers) -> NumbersConflict {
        guard var player = livePerson(of: seat) else { return NumbersConflict() }
        var conflict = NumbersConflict()
        conflict.societyID = Self.fill(&player.societyID, with: seat.societyID, correcting: held.societyID)
        // An iconic's seat keeps its character number to itself (R14.27.4).
        if let index = player.characters.firstIndex(where: { $0.id == seat.characterID && !$0.isIconic }) {
            conflict.characterNumber = Self.fill(&player.characters[index].characterNumber,
                                                 with: seat.characterNumber, correcting: held.characterNumber)
        }
        save(player)
        return conflict
    }

    /// Saves the numbers typed on a session's seats to their people when Who's here? or the session's page is left
    /// (R14.12.4), not on every keystroke: a number may be half typed, and it would fill a person's empty one for
    /// good. Returns the numbers a person already has otherwise, by seat ID, for the GM: only for the seats typed
    /// on during the sitting, so looking at an old session whose seat differs from its person tells nothing.
    /// Nothing happens when the session is gone.
    @discardableResult
    mutating func saveSeatNumbers(of sessionID: UUID, since sitting: NumbersSitting) -> [UUID: NumbersConflict] {
        guard let session = liveOrgPlaySession(sessionID) else { return [:] }
        var conflicts: [UUID: NumbersConflict] = [:]
        for seat in session.seats {
            let conflict = saveNumbers(from: seat, correcting: sitting.heldNumbers(of: seat))
            if !conflict.isEmpty && sitting.wasEdited(seat) { conflicts[seat.id] = conflict }
        }
        return conflicts
    }

    /// Fills an empty value, or replaces the one held before the edit; returns the kept value when it differs from
    /// a typed one.
    private static func fill(_ value: inout String, with typed: String, correcting held: String) -> String? {
        let typed = typed.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty, value != typed else { return nil }
        guard value.isEmpty || value == held else { return value }
        value = typed
        return nil
    }
}

public extension OrgPlaySession {
    /// What to tell the GM when numbers typed on the seats differ from what People has, which is kept (R14.12.4):
    /// a sentence for each such seat, in the seats' order. Empty when there are none.
    func noteOfKeptNumbers(_ conflicts: [UUID: NumbersConflict]) -> String {
        let lines = seats.compactMap { seat -> String? in
            guard let conflict = conflicts[seat.id], !conflict.isEmpty else { return nil }
            return "\(seat.characterName): People keeps \(conflict.keptText)."
        }
        guard !lines.isEmpty else { return "" }
        return "Some numbers differ from People's, which were kept. " + lines.joined(separator: " ")
    }
}
