import CryptoKit
import Foundation
import OrganizedPlay

/// Scenario covers on this device. Only a cover's address syncs: each device downloads it once, on first display,
/// into a folder of its own, named by a hash of the address. A cover is decoration, so one that can't be had is
/// nil, with no message. One the server refused isn't asked for again until the app restarts; one that couldn't be
/// reached (offline) is asked for again on its next display.
public actor CoverCache {
    private let folder: URL
    private let http: any HTTPClient
    private var loading: [URL: Task<Download, Never>] = [:]
    private var failed: Set<URL> = []

    public init(folder: URL, http: any HTTPClient) {
        self.folder = folder
        self.http = http
    }

    /// The cache in the app's Caches folder, which the system may empty when space runs short.
    public static func standard() -> CoverCache {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return CoverCache(folder: caches.appendingPathComponent("Covers", isDirectory: true),
                          http: OutsideRequests.client)
    }

    /// The cover's bytes, from this device or downloaded; nil for an address outside `CoverHost`'s list or a cover
    /// that can't be downloaded.
    public func data(for url: URL) async -> Data? {
        guard CoverHost.isAllowed(url), !failed.contains(url) else { return nil }
        let file = fileURL(for: url)
        if let saved = try? Data(contentsOf: file) { return saved }
        if let running = loading[url] { return await running.value.data }
        let download = Task { await self.download(url, to: file) }
        loading[url] = download
        let result = await download.value
        loading[url] = nil
        if case .refused = result { failed.insert(url) }
        return result.data
    }

    /// How a download went.
    enum Download {
        case saved(Data)
        /// The server answered, but not with a cover.
        case refused
        /// No answer, as when offline.
        case unreachable

        var data: Data? {
            if case .saved(let data) = self { return data }
            return nil
        }
    }

    /// The file the cover is kept in, once it is on this device; nil as for `data(for:)`.
    public func file(for url: URL) async -> URL? {
        let file = fileURL(for: url)
        if CoverHost.isAllowed(url), FileManager.default.fileExists(atPath: file.path) { return file }
        return await data(for: url) == nil ? nil : file
    }

    /// Keeps a cover that is already at hand, as the demo's drawn one is, so it is never downloaded. Nothing is
    /// kept for an address outside `CoverHost`'s list, which would never be read back.
    public nonisolated func keep(_ data: Data, for url: URL) throws {
        guard CoverHost.isAllowed(url) else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: fileURL(for: url), options: .atomic)
    }

    /// Where the cover at this address is kept.
    nonisolated func fileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        return folder.appendingPathComponent(digest.map { String(format: "%02x", $0) }.joined())
    }

    private func download(_ url: URL, to file: URL) async -> Download {
        guard let response = try? await http.send(URLRequest(url: url)) else { return .unreachable }
        guard (200..<300).contains(response.statusCode), !response.data.isEmpty else { return .refused }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? response.data.write(to: file, options: .atomic)
        return .saved(response.data)
    }
}
