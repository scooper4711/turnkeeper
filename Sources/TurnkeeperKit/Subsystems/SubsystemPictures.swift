import Foundation

public extension Encounter {
    /// The handouts its subsystem cards show as their pictures, at every difficulty.
    var pictureHandoutIDs: [UUID] {
        variants.flatMap { $0.subsystem?.targets ?? [] }.compactMap(\.pictureHandoutID)
    }
}

/// A subsystem card that shows a handout as its picture, to name before the handout is deleted.
public struct PictureUse: Hashable, Sendable {
    public var encounterName: String
    public var cardName: String
}

public extension Library {
    /// Adds a handout holding a stored image, named after the card it is for ("Picture" when the card has no name
    /// yet), and returns its ID.
    mutating func addPictureHandout(named name: String, image: StoredImage, in scenarioID: UUID) -> UUID {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        var handout = Handout(scenarioID: scenarioID, name: trimmed.isEmpty ? "Picture" : trimmed)
        handout.fileName = image.fileName
        handout.byteCount = image.byteCount
        save(handout)
        return handout.id
    }

    /// The live encounters' cards, and the runs' own copies of them, that show a handout as their picture, each
    /// named once.
    func pictureUses(of handoutID: UUID) -> [PictureUse] {
        let planned = encounters.filter { !$0.isDeleted }.flatMap { encounter in
            encounter.variants.flatMap { $0.subsystem?.targets ?? [] }
                .filter { $0.pictureHandoutID == handoutID }
                .map { PictureUse(encounterName: encounter.name, cardName: $0.name) }
        }
        let running = sessions.filter { !$0.isDeleted && !$0.isFinished }.flatMap { session in
            (session.subsystem?.plan.targets ?? []).filter { $0.pictureHandoutID == handoutID }.map { target in
                PictureUse(encounterName: encounters.first { $0.id == session.encounterID }?.name ?? session.name,
                           cardName: target.name)
            }
        }
        var seen = Set<PictureUse>()
        return (planned + running).filter { seen.insert($0).inserted }
    }
}

public extension [PictureUse] {
    /// "The Landlord in D: Dinner uses this picture." or a list of them, for the question before a delete.
    var warning: String {
        let named = map { "\($0.cardName) in \($0.encounterName)" }
        guard let first = named.first else { return "" }
        let who = named.count == 1 ? first : named.dropLast().joined(separator: ", ") + " and " + (named.last ?? "")
        return "\(who) \(named.count == 1 ? "uses" : "use") this picture. Deleting it leaves "
            + (named.count == 1 ? "that card" : "those cards") + " without one."
    }
}
