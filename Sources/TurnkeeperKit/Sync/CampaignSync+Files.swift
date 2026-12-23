import Foundation

/// The files that go with synced records: a handout's image and a kept form's PDF.
extension CampaignSync {
    /// The files of records held back here. The library doesn't name them yet, and the server doesn't send them
    /// again, so a sweep must keep them until the records are released (#274).
    public var heldFileNames: Set<String> { state.heldFileNames }

    /// The same, read from the state kept in `folder`, for a sweep made before syncing runs.
    public static func heldFileNames(in folder: URL) -> Set<String> {
        CampaignSyncState.load(from: stateFile(in: folder)).heldFileNames
    }

    static func stateFile(in folder: URL) -> URL {
        folder.appendingPathComponent("campaign-sync-state.json")
    }

    /// Copies a handout's image or a kept form's PDF out of CloudKit's cache before the record that points to it
    /// is merged.
    func storeImage(of record: RemoteCampaignRecord) {
        guard let store = fileStore(for: record.reference.kind), let name = record.imageName,
              Self.isPlainFileName(name), !store.contains(name), let file = record.imageFile,
              let data = try? Data(contentsOf: file) else { return }
        do {
            try store.write(data, as: name)
        } catch {
            problem = error.localizedDescription
        }
    }

    /// The files live records name and this device lacks, by record: a download that failed.
    var missingFiles: [CampaignRecordReference: String] {
        guard let library = host?.library else { return [:] }
        let records = Library.entries(library.handouts, .handout) + Library.entries(library.orgPlayForms, .orgPlayForm)
        return records.reduce(into: [:]) { missing, entry in
            let (reference, record) = entry
            guard !record.isDeleted, let name = Self.fileName(of: record),
                  let store = fileStore(for: reference.kind), !store.contains(name) else { return }
            missing[reference] = name
        }
    }

    /// Whether a record stays as the server has it because its file `name` isn't on this device: sent without the
    /// file, it would take the file off the server for every device. A form always waits. A handout goes without its
    /// picture once a refetch found that the server lacks it too, and a deleted one goes at once (#388).
    func mustWait(for name: String, of record: any LibraryRecord) -> Bool {
        guard !record.isDeleted else { return false }
        return record is OrgPlayForm || state.filesServerLacks?.contains(name) != true
    }

    /// Where the file that goes with a record of this kind is kept.
    func fileStore(for kind: CampaignRecordKind) -> ArtStore? {
        kind == .orgPlayForm ? host?.formFiles : host?.handoutImages
    }

    /// A name from the server stays inside the image folder.
    static func isPlainFileName(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains("\\")
    }

    /// The file that goes up with a record: a handout's image, or a kept form's PDF until the form is deleted.
    static func fileName(of record: any LibraryRecord) -> String? {
        switch record {
        case let handout as Handout: handout.hasImage ? handout.fileName : nil
        case let form as OrgPlayForm: form.isDeleted ? nil : form.fileName
        default: nil
        }
    }
}
