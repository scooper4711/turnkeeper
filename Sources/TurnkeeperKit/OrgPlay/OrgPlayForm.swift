import Foundation

/// The paper Event Reporting Form of a Society session, kept as one PDF of one or more pages (R14.28) so the GM
/// can read the handwriting when reporting. The PDF is a file in the form store, as a handout's image is in the
/// art store.
///
/// It is a record of its own and not a field of the session: a build from before kept forms rewrites a session
/// without what it doesn't know, and would take the form's file off the server with it. A kind such a build
/// doesn't know it leaves alone (R14.10).
public struct OrgPlayForm: LibraryRecord, Hashable {
    public var id = UUID()
    /// The session it is the form of, in `Library.orgPlaySessions`.
    public var sessionID: UUID
    /// The PDF in the form store. Every change of its pages is a new file under a new name, so a device that has
    /// a file by this name has these pages.
    public var fileName: String
    public var pageCount: Int
    public var byteCount: Int
    /// When its first page was kept; adding pages doesn't move it.
    public var keptAt: Date
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(sessionID: UUID, file: FormFile, keptAt: Date = Date()) {
        self.sessionID = sessionID
        fileName = file.fileName
        pageCount = file.pageCount
        byteCount = file.byteCount
        self.keptAt = keptAt
    }

    /// The file its pages are in.
    public var file: FormFile { FormFile(fileName: fileName, pageCount: pageCount, byteCount: byteCount) }
}

/// A form's PDF as it sits in the form store.
public struct FormFile: Sendable, Hashable {
    public var fileName: String
    public var pageCount: Int
    public var byteCount: Int

    public init(fileName: String, pageCount: Int, byteCount: Int) {
        self.fileName = fileName
        self.pageCount = pageCount
        self.byteCount = byteCount
    }

    /// What a shared copy of a session's form is called (R14.28.5): the scenario and the session's day, without
    /// the characters a file name can't hold, as "#7-22 The Handmaiden's Gaze 2026-12-12 form.pdf".
    public static func shareName(scenarioName: String, day: String) -> String {
        let unsafe = CharacterSet(charactersIn: "/\\:").union(.newlines).union(.controlCharacters)
        let words = "\(scenarioName) \(day)".components(separatedBy: unsafe).joined(separator: " ")
            .split(separator: " ").joined(separator: " ")
        return words.isEmpty ? "Reporting form.pdf" : "\(words) form.pdf"
    }

    /// A name no other form's file has, for a PDF about to be written.
    public static func newFileName() -> String { "\(UUID().uuidString).pdf" }
}
