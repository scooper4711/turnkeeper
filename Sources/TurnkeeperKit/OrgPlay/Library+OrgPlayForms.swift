import Foundation

/// The kept reporting forms of Society sessions (R14.28).
public extension Library {
    /// The session's kept form. Two devices can each keep one before they sync; the one changed last is the
    /// form, on every device alike.
    func orgPlayForm(of sessionID: UUID) -> OrgPlayForm? {
        orgPlayForms.filter { $0.sessionID == sessionID && !$0.isDeleted }
            .max { ($0.modifiedAt, $0.id.uuidString) < ($1.modifiedAt, $1.id.uuidString) }
    }

    /// The sessions that have a kept form, for the mark on their rows.
    var orgPlaySessionIDsWithForm: Set<UUID> {
        Set(orgPlayForms.filter { !$0.isDeleted }.map(\.sessionID))
    }

    /// The files of live forms, which the form store keeps.
    var liveFormFileNames: Set<String> { Set(orgPlayForms.filter { !$0.isDeleted }.map(\.fileName)) }

    /// Keeps `file` as the session's form, from `time`. A form the session already has is replaced: the old pages
    /// go. Nothing happens, returning false, when the session is gone.
    @discardableResult
    mutating func keepForm(_ file: FormFile, of sessionID: UUID, at time: Date = Date()) -> Bool {
        setFormFile(file, of: sessionID, keptAt: time, isReplacing: true)
    }

    /// Makes `file`, the session's pages with new ones after them, its form. The form stays kept from its first
    /// page. A session without a form gets one, kept from `time`. Returns false when the session is gone.
    @discardableResult
    mutating func addFormPages(_ file: FormFile, of sessionID: UUID, at time: Date = Date()) -> Bool {
        setFormFile(file, of: sessionID, keptAt: time, isReplacing: false)
    }

    /// Removes the session's kept form, every copy of it. The session is left as it was.
    mutating func removeForm(of sessionID: UUID) {
        mark(\.orgPlayForms, ChangeClock.now()) { $0.sessionID == sessionID }
    }
}

extension Library {
    /// Points the session's form at a new file. It stays the same record, so the change is one record's on every
    /// device; a second form another device kept meanwhile is removed, so the session has one.
    private mutating func setFormFile(
        _ file: FormFile, of sessionID: UUID, keptAt time: Date, isReplacing: Bool
    ) -> Bool {
        guard orgPlaySessions.contains(where: { $0.id == sessionID && !$0.isDeleted }) else { return false }
        guard var form = orgPlayForm(of: sessionID) else {
            upsert(OrgPlayForm(sessionID: sessionID, file: file, keptAt: time), into: \.orgPlayForms)
            return true
        }
        form.fileName = file.fileName
        form.pageCount = file.pageCount
        form.byteCount = file.byteCount
        if isReplacing { form.keptAt = time }
        upsert(form, into: \.orgPlayForms)
        mark(\.orgPlayForms, ChangeClock.now()) { $0.sessionID == sessionID && $0.id != form.id }
        return true
    }

    /// Marks the sessions that match deleted, and their kept forms with them (R14.28.6).
    mutating func markOrgPlaySessions(_ time: Date, where matches: (OrgPlaySession) -> Bool) {
        let ids = Set(orgPlaySessions.filter(matches).map(\.id))
        mark(\.orgPlaySessions, time) { ids.contains($0.id) }
        mark(\.orgPlayForms, time) { ids.contains($0.sessionID) }
    }
}
