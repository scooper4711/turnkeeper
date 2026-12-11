import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("A form's PDF is read once")
struct FormPDFCacheTests {
    private final class Disk {
        var files: [String: Data]
        var reads: [String] = []
        init(_ files: [String: Data]) { self.files = files }
        func read(_ name: String) -> Data? {
            reads.append(name)
            return files[name]
        }
    }

    @Test("The second ask for the same name doesn't read the file again")
    func hit() {
        let disk = Disk(["a.pdf": Data([1, 2])])
        let cache = FormPDFCache()
        #expect(cache.data(for: "a.pdf", load: disk.read) == Data([1, 2]))
        #expect(cache.data(for: "a.pdf", load: disk.read) == Data([1, 2]))
        #expect(disk.reads == ["a.pdf"])
    }

    @Test("Another name reads its own file")
    func missAfterNameChanges() {
        let disk = Disk(["a.pdf": Data([1]), "b.pdf": Data([2])])
        let cache = FormPDFCache()
        _ = cache.data(for: "a.pdf", load: disk.read)
        #expect(cache.data(for: "b.pdf", load: disk.read) == Data([2]))
        #expect(disk.reads == ["a.pdf", "b.pdf"])
    }

    @Test("A missing file isn't remembered, so it is found once it arrives")
    func missingNotCached() {
        let disk = Disk([:])
        let cache = FormPDFCache()
        #expect(cache.data(for: "a.pdf", load: disk.read) == nil)
        disk.files["a.pdf"] = Data([9])
        #expect(cache.data(for: "a.pdf", load: disk.read) == Data([9]))
        #expect(disk.reads == ["a.pdf", "a.pdf"])
    }
}
