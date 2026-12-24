import Bestiary
import Foundation
import SharedLibraries

/// Art pasted in for a creature, shown everywhere in place of the bundled art. The library only points to
/// the image; the file lives in the `ArtStore`, and packages carry its bytes alongside the library.
public struct CustomArt: LibraryRecord, Hashable {
    public var id = UUID()
    /// The creature the art is for: a bestiary key or a custom creature's `custom.<id>` key.
    public var subject: String
    /// The image file in the `ArtStore`, such as `<id>.jpg`.
    public var fileName: String
    public var byteCount: Int
    /// The name and size of the creature the art shows, for an app without the bestiary: Pawn Shop prints the art
    /// as a pawn under them (shared libraries R4.11, whose `ArtSubjectLabel` reads these two keys). Nil for a
    /// custom creature's or a character's art, whose names the library has, and until `labelArtSubjects` runs.
    public var subjectName: String?
    public var subjectSize: CreatureSize?
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    /// Art paths starting with this are pasted art in the `ArtStore`, not bundled art.
    public static let pathPrefix = "Pasted/"

    public init(subject: String, fileName: String, byteCount: Int) {
        self.subject = subject
        self.fileName = fileName
        self.byteCount = byteCount
    }

    /// The path the art views load, such as `Pasted/<id>.jpg`.
    public var path: String { Self.pathPrefix + fileName }

    /// The creature the art shows, when the art says.
    public var subjectLabel: ArtSubjectLabel? {
        subjectName.map { ArtSubjectLabel(name: $0, size: subjectSize) }
    }
}

public extension CustomArt {
    /// When art carried in a file last changed: always the same time, and long ago. So sending the same art again
    /// changes nothing where it has arrived, and art removed there stays removed.
    static let carriedDate = Date(timeIntervalSinceReferenceDate: 0)

    /// The record for art this device draws from the GM's PDFs, sent in a file as the creature's pasted art
    /// (R1.2b). `source` is the art's ID in the art library: the same art for the same creature makes the same
    /// record every time, so importing it twice adds it once.
    static func carried(_ source: UUID, for subject: String, image: PreparedImage) -> CustomArt {
        let id = UUID(seed: "carried art \(source.uuidString) \(subject)")
        var art = CustomArt(subject: subject, fileName: "\(id.uuidString).\(image.fileExtension)",
                            byteCount: image.data.count)
        art.id = id
        art.modifiedAt = carriedDate
        return art
    }

    /// The art with the name and size of the creature it shows (R3.5c1).
    func labeled(_ label: ArtSubjectLabel) -> CustomArt {
        var art = self
        art.subjectName = label.subjectName
        art.subjectSize = label.subjectSize
        return art
    }
}

public extension Library {
    /// The creatures in the encounters that have no pasted art, in order of their keys: those whose art, if they
    /// have any, this device draws from the GM's PDFs.
    var creatureKeysWithoutPastedArt: [String] {
        let pasted = Set(customArt.filter { !$0.isDeleted }.map(\.subject))
        let keys = Set(encounters.flatMap { $0.variants.flatMap { $0.slots.map(\.creatureKey) } })
        return keys.subtracting(pasted).sorted()
    }

    /// Makes the art a file brought the only pasted art of its creatures, as pasting it would (R1.2b): any other
    /// art those creatures had is removed, so an organizer who changes a creature's art and sends the file again
    /// leaves no unused picture behind. Call it after merging `imported`. Where this device's GM removed the
    /// file's art, the creature keeps what it has: the GM chose otherwise.
    mutating func replaceArt(withThatOf imported: Library) {
        let arrived = Dictionary(grouping: imported.customArt.filter { !$0.isDeleted }, by: \.subject)
        let now = ChangeClock.now()
        for (subject, art) in arrived {
            let ids = Set(art.map(\.id))
            guard customArt.contains(where: { ids.contains($0.id) && !$0.isDeleted }) else { continue }
            for index in customArt.indices where customArt[index].subject == subject
                && !ids.contains(customArt[index].id) && !customArt[index].isDeleted {
                customArt[index].deletedAt = now
                customArt[index].modifiedAt = now
            }
        }
    }

    /// Saves with each pasted picture the name and size of the creature it shows (R3.5c1), which `label` gives
    /// from the creature's key, or nil for a creature this app doesn't know. Art is stamped as changed only when
    /// its name or size differs. A custom creature's and a character's art are left alone.
    mutating func labelArtSubjects(_ label: (String) -> ArtSubjectLabel?) {
        for index in customArt.indices {
            let art = customArt[index]
            guard !art.isDeleted, !CustomCreature.isCustomKey(art.subject), !PlayerCharacter.isKey(art.subject),
                  let label = label(art.subject), art.subjectLabel != label else { continue }
            customArt[index].subjectName = label.subjectName
            customArt[index].subjectSize = label.subjectSize
            customArt[index].modifiedAt = ChangeClock.now()
        }
    }
}

public extension ArtReference {
    /// The path of the picture that stands for the creature, on a card's back and in a small circle: the portrait,
    /// since Foundry's ring tokens have wide margins, else the token. Empty without either: then there is nothing
    /// to draw, and a card has no back to turn to (#62).
    var picture: String { portrait.isEmpty ? token : portrait }

    /// The same art references with pasted art taking the place of the portrait and token. The card
    /// back is cleared, so the player view frames the pasted art in a drawn card back.
    func replacing(with art: CustomArt) -> ArtReference {
        var replaced = self
        replaced.portrait = art.path
        replaced.token = art.path
        replaced.cardBack = ""
        return replaced
    }
}
