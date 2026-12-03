import Foundation

/// Reads and writes the library as `library.json`, with the `StoredFormat` its records need under `format`. A file in
/// a later format than this build reads isn't opened, so nothing it can't read is dropped and saved over.
public struct LibraryFile: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `library.json` in the app's Application Support folder.
    public static func standard() throws -> LibraryFile {
        let folder = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("Turnkeeper", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return LibraryFile(url: folder.appendingPathComponent("library.json"))
    }

    /// The saved library, or an empty one when nothing has been saved yet. A file without a format is from before
    /// formats were recorded, and reads as before.
    public func load() throws -> Library {
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        let data: Data
        let format: Int64
        do {
            data = try Data(contentsOf: url)
            format = try JSONDecoder().decode(StoredFormatKey.self, from: data).format ?? 0
        } catch {
            throw LibraryFileError.unreadable(url.lastPathComponent, underlying: error.localizedDescription)
        }
        guard format <= StoredFormat.current else { throw LibraryFileError.newerFormat(url.lastPathComponent) }
        do {
            return try JSONDecoder().decode(Library.self, from: data)
        } catch {
            throw LibraryFileError.unreadable(url.lastPathComponent, underlying: error.localizedDescription)
        }
    }

    /// Writes atomically, so a crash mid-save never leaves a half-written library.
    public func save(_ library: Library) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(StoredLibrary(library: library)).write(to: url, options: .atomic)
    }
}

/// `library.json`'s `format`, read before the library so a later one is never decoded.
private struct StoredFormatKey: Decodable {
    var format: Int64?
}

/// `library.json`'s contents: the library's own keys, and `format` beside them.
private struct StoredLibrary: Encodable {
    var library: Library

    private enum CodingKeys: String, CodingKey {
        case format
    }

    func encode(to encoder: any Encoder) throws {
        try library.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(StoredFormat.required(for: library), forKey: .format)
    }
}

public enum LibraryFileError: Error, LocalizedError, Equatable {
    case unreadable(String, underlying: String)
    case newerFormat(String)

    public var errorDescription: String? {
        switch self {
        case let .unreadable(name, underlying):
            return "Loading the library failed: \(name) is unreadable (\(underlying))."
        case let .newerFormat(name):
            return "Loading the library failed: \(name) was saved by a newer version of Turnkeeper. Update Turnkeeper "
                + "to open it. Nothing in it has been changed, and until then nothing you do here is saved."
        }
    }
}
