import Foundation
import Network
import Testing
@testable import TurnkeeperKit

/// A search that finds what the test tells it to.
private final class ScriptedSearch: TableSearch, @unchecked Sendable {
    private let lock = NSLock()
    private var update: (@Sendable ([TablePeer]) -> Void)?
    private var stops = 0

    var stopCount: Int { lock.withLock { stops } }

    func start(update: @escaping @Sendable ([TablePeer]) -> Void) {
        lock.withLock { self.update = update }
    }

    func stop() {
        lock.withLock { stops += 1 }
    }

    func find(_ names: String...) {
        lock.withLock { update }?(names.map { TablePeer(name: $0) })
    }
}

@Suite("Looking for tables")
struct TableBrowserTests {
    @Test("Every change of the tables nearby arrives, in order")
    func changes() async {
        let search = ScriptedSearch()
        var tables = TableBrowser.tables(from: search).makeAsyncIterator()
        search.find("iPad")
        search.find("iPad", "Mac")
        search.find()
        #expect(await tables.next()?.map(\.name) == ["iPad"])
        #expect(await tables.next()?.map(\.name) == ["iPad", "Mac"])
        #expect(await tables.next()?.isEmpty == true)
    }

    @Test("When one reader goes, only its own search ends, as when an iPad puts the sheet up twice")
    func endsOnlyItsOwn() async {
        let first = ScriptedSearch(), second = ScriptedSearch()
        let leaving = Task { for await _ in TableBrowser.tables(from: first) {} }
        var staying = TableBrowser.tables(from: second).makeAsyncIterator()
        leaving.cancel()
        await leaving.value
        #expect(first.stopCount == 1)
        #expect(second.stopCount == 0)
        second.find("iPad")
        #expect(await staying.next()?.map(\.name) == ["iPad"])
    }

    @Test("Tables are sorted by name, and what isn't a Bonjour service is left out")
    func names() {
        let found = TablePeer.found(at: [TablePeer(name: "Mac").endpoint, .hostPort(host: "127.0.0.1", port: 4321),
                                         TablePeer(name: "iPad (2)").endpoint, TablePeer(name: "Ada").endpoint])
        #expect(found.map(\.name) == ["Ada", "Mac", "iPad (2)"])
    }
}
