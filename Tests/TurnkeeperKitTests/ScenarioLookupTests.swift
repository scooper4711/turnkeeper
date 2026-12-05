import CryptoKit
import Foundation
import OrganizedPlay
import Testing
@testable import TurnkeeperKit

@Suite("Scenario lookup")
struct ScenarioLookupTests {
    private let cover = URL(string: "https://paizo.com/image/content/PathfinderSociety/PZO25604-Carnival.jpg")

    private func carnival(levels: ClosedRange<Int>? = 1...4, cover: URL? = nil) -> PublishedAdventure {
        var adventure = PublishedAdventure(campaign: .pathfinder2, title: "#6-04: An Enkindled Carnival")
        adventure.levelRange = levels
        adventure.coverArt = cover
        return adventure
    }

    private func scenario() -> Scenario { Scenario(campaignID: UUID(), name: "carnival") }

    @Test("A Society event searches its game's second edition; a home campaign searches nothing")
    func societyCampaign() {
        #expect(Campaign(name: "PFS", game: .pathfinder).societyCampaign == .pathfinder2)
        #expect(Campaign(name: "SFS", game: .starfinder).societyCampaign == .starfinder2)
        #expect(Campaign(name: "Home", game: .pathfinder, isSociety: false).societyCampaign == nil)
    }

    @Test("Picking an adventure sets the name, levels and cover, and the code is read from the name")
    func apply() {
        var picked = scenario()
        picked.apply(carnival(cover: cover))
        #expect(picked.name == "#6-04: An Enkindled Carnival")
        #expect(picked.code == "#6-04")
        #expect(picked.levelRange == "1–4")
        #expect(picked.coverURL == cover)
    }

    @Test("The code is the name's part before its colon when that holds a number, else empty")
    func codeFromName() {
        var named = scenario()
        for (name, code) in [("#6-04: An Enkindled Carnival", "#6-04"), ("Bounty #10: Hillcross Roundup", "Bounty #10"),
                             ("Chapter 1: The Docks", ""), ("#6-04 without a colon", ""), ("", "")] {
            named.name = name
            #expect(named.code == code, "\(name)")
        }
    }

    @Test("Levels already typed are kept, and an adventure without levels leaves them")
    func keepsLevels() {
        var typed = scenario()
        typed.levelRange = "3–6"
        typed.apply(carnival())
        #expect(typed.levelRange == "3–6")
        var none = scenario()
        none.apply(carnival(levels: nil))
        #expect(none.levelRange.isEmpty)
        var single = scenario()
        single.apply(carnival(levels: 5...5))
        #expect(single.levelRange == "5")
    }

    @Test("A cover from a server outside the allowed list is left out")
    func refusesOtherHosts() {
        var picked = scenario()
        picked.apply(carnival(cover: URL(string: "https://example.com/cover.jpg")))
        #expect(picked.coverURL == nil)
        #expect(picked.code == "#6-04")
    }

    @Test("A rename that changes the code drops the cover; editing the title after the colon keeps it")
    func rename() {
        var picked = scenario()
        picked.apply(carnival(cover: cover))
        picked.rename(to: "#6-04: The Enkindled Carnival")
        #expect(picked.coverURL == cover)
        picked.rename(to: "#6-05: Something Else")
        #expect(picked.coverURL == nil)
        #expect(picked.name == "#6-05: Something Else")
    }

    @Test("A name without a code keeps its cover only while it is unchanged")
    func renameWithoutCode() {
        var special = scenario()
        var adventure = PublishedAdventure(campaign: .pathfinder2, title: "Year of Boundless Wonder Special")
        adventure.coverArt = cover
        special.apply(adventure)
        special.rename(to: "Year of Boundless Wonder Special")
        #expect(special.coverURL == cover, "writing back the same name keeps the cover")
        special.rename(to: "Some Other Special")
        #expect(special.coverURL == nil)
    }

    @Test("The cover round-trips, and a scenario saved before it reads without it")
    func coding() throws {
        var picked = scenario()
        picked.apply(carnival(cover: cover))
        #expect(try JSONDecoder().decode(Scenario.self, from: JSONEncoder().encode(picked)) == picked)
        var saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(picked)) as? [String: Any])
        #expect(saved["code"] == nil, "the code is never stored")
        for key in ["coverURL", "notes", "levelRange", "lastVariantLabel", "sortIndex"] { saved[key] = nil }
        let old = try JSONDecoder().decode(Scenario.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(old.coverURL == nil && old.notes.isEmpty && old.sortIndex == 0)
        #expect(old.name == picked.name)
    }

    /// A scenario as 2.4.0 stored it, with the synthesized encoding.
    private struct ScenarioBeforeLookup: Codable {
        var id: UUID, campaignID: UUID, name: String, notes: String, levelRange: String
        var variantLabels: [String], lastVariantLabel: String, sortIndex: Int, modifiedAt: Date
        var deletedAt: Date?, sharedVersion: Date?, sharedVersions: [Date]?
    }

    @Test("A scenario without a cover is written byte for byte as 2.4.0 wrote it, so its sync digest is unchanged")
    func plainEncodingUnchanged() throws {
        var plain = scenario()
        plain.notes = "Docks"
        plain.levelRange = "1–4"
        plain.sharedVersions = [Date(timeIntervalSinceReferenceDate: 5)]
        let old = ScenarioBeforeLookup(
            id: plain.id, campaignID: plain.campaignID, name: plain.name, notes: plain.notes,
            levelRange: plain.levelRange, variantLabels: plain.variantLabels, lastVariantLabel: plain.lastVariantLabel,
            sortIndex: plain.sortIndex, modifiedAt: plain.modifiedAt, deletedAt: plain.deletedAt,
            sharedVersion: plain.sharedVersion, sharedVersions: plain.sharedVersions)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(plain) == encoder.encode(old))
        var stripped = old
        stripped.modifiedAt = Date(timeIntervalSinceReferenceDate: 0)
        stripped.sharedVersions = nil
        let oldDigest = SHA256.hash(data: try encoder.encode(stripped)).map { String(format: "%02x", $0) }.joined()
        #expect(try plain.contentDigest() == oldDigest)
    }

    @Test("A cover address that isn't one is dropped, and the scenario still reads")
    func badCoverAddress() throws {
        var saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(scenario())) as? [String: Any])
        saved["coverURL"] = 42
        let read = try JSONDecoder().decode(Scenario.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(read.coverURL == nil)
    }

    @Test("A scenario with a cover needs format 4, so an older build holds it; any other stays at 2")
    func format() {
        var library = Library()
        var picked = scenario()
        library.save(picked)
        #expect(StoredFormat.required(for: picked) == 2)
        #expect(StoredFormat.required(for: library) == 2)
        picked.apply(carnival())
        #expect(StoredFormat.required(for: picked) == 2, "a name and levels alone are what 2.4.0 stores")
        picked.apply(carnival(cover: cover))
        library.save(picked)
        #expect(StoredFormat.required(for: picked) == 4)
        #expect(StoredFormat.required(for: library) == 4)
        #expect(StoredFormat.current >= 4)
    }
}

@Suite("Scenario search and covers")
struct ScenarioSearchTests {
    private struct StubHTTP: HTTPClient {
        let status: Int
        var isOffline = false
        let counter = Counter()
        func send(_ request: URLRequest) async throws -> HTTPResponse {
            await counter.add()
            if isOffline { throw URLError(.notConnectedToInternet) }
            return HTTPResponse(data: Data("cover".utf8), statusCode: status)
        }
    }

    private actor Counter {
        var count = 0
        func add() { count += 1 }
    }

    private let cover = URL(string: "https://paizo.com/image/cover.jpg")!

    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    @Test("A failed search says why in one line")
    func failureText() {
        #expect(ScenarioSearch.failureText(for: URLError(.notConnectedToInternet)).hasPrefix("Offline"))
        let refused = CatalogError(operation: "Searching", reason: "Warhorn answered with HTTP 500")
        #expect(ScenarioSearch.failureText(for: refused) == "Warhorn answered with HTTP 500. The name stays as typed.")
        #expect(ScenarioSearch.failureText(for: CancellationError()).hasPrefix("Warhorn couldn't"))
    }

    @Test("The demo's catalog finds nothing")
    func noSearch() async {
        #expect(await NoAdventureSearch().adventures(matching: "6-04", in: [.pathfinder2]) == .none)
    }

    @Test("A cover is downloaded once and then read from this device")
    func cachesCover() async throws {
        let http = StubHTTP(status: 200)
        let cache = CoverCache(folder: folder(), http: http)
        #expect(await cache.data(for: cover) == Data("cover".utf8))
        #expect(await cache.data(for: cover) == Data("cover".utf8))
        #expect(await http.counter.count == 1)
        let again = CoverCache(folder: cache.fileURL(for: cover).deletingLastPathComponent(), http: http)
        #expect(await again.file(for: cover) == cache.fileURL(for: cover))
        #expect(await http.counter.count == 1)
    }

    @Test("A cover kept at hand is read without a download, and one from outside the list isn't kept")
    func keptCover() async throws {
        let http = StubHTTP(status: 404)
        let cache = CoverCache(folder: folder(), http: http)
        try cache.keep(Data("drawn".utf8), for: cover)
        #expect(await cache.data(for: cover) == Data("drawn".utf8))
        #expect(await cache.file(for: cover) == cache.fileURL(for: cover))
        let elsewhere = try #require(URL(string: "https://example.com/c.jpg"))
        try cache.keep(Data("drawn".utf8), for: elsewhere)
        #expect(!FileManager.default.fileExists(atPath: cache.fileURL(for: elsewhere).path))
        #expect(await http.counter.count < 1, "nothing was downloaded")
    }

    @Test("A cover that fails, or from a server outside the list, is nil and isn't asked for again")
    func missingCover() async throws {
        let http = StubHTTP(status: 404)
        let cache = CoverCache(folder: folder(), http: http)
        #expect(await cache.data(for: cover) == nil)
        #expect(await cache.file(for: cover) == nil)
        #expect(await http.counter.count == 1)
        #expect(await cache.data(for: URL(string: "https://example.com/c.jpg")!) == nil)
        #expect(await http.counter.count == 1)
    }

    @Test("A cover that couldn't be reached is asked for again on its next display")
    func offlineCover() async {
        let http = StubHTTP(status: 200, isOffline: true)
        let cache = CoverCache(folder: folder(), http: http)
        #expect(await cache.data(for: cover) == nil)
        #expect(await cache.data(for: cover) == nil)
        #expect(await http.counter.count == 2)
    }
}
