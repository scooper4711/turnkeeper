import Foundation

/// The last form PDF read from disk. Views ask for the kept form's PDF on every redraw, and a ten-page scan is tens
/// of megabytes. A file name never gets other pages (each change of pages is a new name), so an entry can't go stale.
/// A file that isn't there is not remembered: it may arrive from another device.
public final class FormPDFCache {
    private var fileName: String?
    private var data: Data?

    public init() {}

    /// The PDF called `fileName`: the remembered one, or what `load` reads, which is then remembered.
    public func data(for fileName: String, load: (String) -> Data?) -> Data? {
        if fileName == self.fileName, let data { return data }
        guard let loaded = load(fileName) else { return nil }
        self.fileName = fileName
        data = loaded
        return loaded
    }
}
