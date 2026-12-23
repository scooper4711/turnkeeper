import DocumentCapture
import Foundation
import TurnkeeperKit

/// The kept reporting forms of Society sessions (R14.28): the records are the library's, the PDFs the form store's.
extension AppModel {
    func orgPlayForm(of sessionID: UUID) -> OrgPlayForm? {
        library.orgPlayForm(of: sessionID)
    }

    /// The kept form's PDF; nil while its file hasn't arrived on this device.
    func pdf(of form: OrgPlayForm) -> Data? {
        _ = fileArrivals
        guard let formStore else { return nil }
        return formPDFs.data(for: form.fileName, load: formStore.data(for:))
    }

    /// Keeps a scan as the session's form, in place of one it has (R14.28.2).
    func keepForm(_ document: CapturedDocument, of sessionID: UUID) {
        guard let file = store(document) else { return }
        library.keepForm(file, of: sessionID)
    }

    /// Adds a scan's pages after the ones the session keeps. Without the kept pages on this device there is
    /// nothing to add to: the form stays as it was, and the GM is told.
    func addFormPages(_ document: CapturedDocument, of sessionID: UUID) {
        guard let form = orgPlayForm(of: sessionID) else { return keepForm(document, of: sessionID) }
        guard let kept = pdf(of: form), let combined = DocumentPDF.appending(document, to: kept) else {
            errorMessage = "Adding pages failed: the kept form's pages aren't on this device. Nothing was changed."
            return
        }
        guard let file = store(combined) else { return }
        library.addFormPages(file, of: sessionID)
    }

    func removeForm(of sessionID: UUID) {
        library.removeForm(of: sessionID)
    }

    /// Reads the session's kept form for the numbers its seats lack (R14.29), for the GM to confirm: nothing is
    /// changed. The pages are recognized off the main actor, and the seats are the session's when that is done.
    /// An empty reading when the form's pages aren't on this device or the session is gone. Throws
    /// `CancellationError` when its task is canceled, and what kept the pages from being read.
    func readForm(of sessionID: UUID) async throws -> FormReading {
        guard let pdf = orgPlayForm(of: sessionID).flatMap(pdf(of:)) else { return FormReading() }
        #if canImport(Vision)
        let lines = try await FormRecognizer.lines(inPDF: pdf)
        guard let session = orgPlaySession(sessionID) else { return FormReading() }
        return library.formReading(of: lines, for: session)
        #else
        return FormReading()
        #endif
    }

    /// Fills in the numbers the GM confirmed from a read form (R14.29.8), as typing them on the seats does: they
    /// are the seats' at once, and the people's when the session's page is left (R14.12.4).
    func fillIn(_ fillings: [SeatFilling], of sessionID: UUID) {
        changeOrgPlaySession(sessionID) { $0.fillEmptyNumbers(fillings) }
    }

    /// Opens the folder of the kept forms' PDFs at a launch, without what an earlier run left there.
    func openFormStore() {
        formStore = try? ArtStore.forms()
        sweepFormFiles()
    }

    /// Deletes the PDFs no kept form points to anymore, once the kept forms have changed: a removed or replaced
    /// form's pages, and those of a deleted session, here or on another device. The pages of a form that syncing
    /// holds back stay (#274).
    func sweepFormFiles() {
        let live = library.liveFormFileNames
        guard live != sweptFormFiles else { return }
        sweptFormFiles = live
        formStore?.sweep(keeping: live.union(heldFileNames))
    }

    private var heldFileNames: Set<String> {
        if let campaignSync { return campaignSync.heldFileNames }
        return file.map { CampaignSync.heldFileNames(in: $0.url.deletingLastPathComponent()) } ?? []
    }

    /// What a shared copy of the session's form is called.
    func formShareName(of session: OrgPlaySession) -> String {
        FormFile.shareName(scenarioName: scenario(session.scenarioID)?.name ?? "", day: session.day)
    }

    /// Writes a document's PDF into the form store under a new name; nil, with the reason shown, when it can't.
    private func store(_ document: CapturedDocument) -> FormFile? {
        guard let formStore else {
            errorMessage = "Keeping the form failed: there's no folder to keep it in."
            return nil
        }
        let file = FormFile(fileName: FormFile.newFileName(), pageCount: document.pageCount,
                            byteCount: document.pdf.count)
        do {
            try formStore.write(document.pdf, as: file.fileName)
            return file
        } catch {
            errorMessage = "Keeping the form failed: \(error.localizedDescription)"
            return nil
        }
    }
}
