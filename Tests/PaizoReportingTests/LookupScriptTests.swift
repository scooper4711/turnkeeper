import Foundation
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// The script's character lookup, in a real web view. The page's `fetch` is replaced before every call, and the
/// test stops if it isn't: nothing here may ever reach paizo.com.
@MainActor
@Suite("The script asks paizo.com for a character from its own page (R14.30)", .timeLimit(.minutes(1)))
struct LookupScriptTests {
    private let site = PaizoSite()
    private let input = LookupInput(body: "playerID=123456&characterID=2003&playerNum=0&canReplay=false",
                                    timeout: 5000)

    /// Puts a stand-in in place of the page's `fetch`, and makes sure it is there.
    private func stubFetch(_ stub: String) async throws {
        _ = try await site.read("(window.fetch = \(stub), window.fetch.isStub = true)")
        try #require(try await site.read("window.fetch.isStub === true") == "true")
    }

    @Test("It posts the numbers as paizo.com's form does, with the page's sign-in, and returns the answer as text")
    func asks() async throws {
        try await site.show(.coordinator)
        try await stubFetch("""
            async (url, options) => {
              window.asked = [url, options.method, options.body, options.credentials,
                              options.headers['X-Requested-With'], options.headers['Content-Type']].join(' | ');
              return { status: 200, text: async () => '{"characterName":"PF Character 12","faction":"VS"}' };
            }
            """)
        let reply: LookupReply = try await site.page.call("characterInfo", input)
        #expect(reply.failure.isEmpty && reply.status == 200)
        #expect(reply.text == #"{"characterName":"PF Character 12","faction":"VS"}"#)
        #expect(try await site.read("window.asked") == [
            "/cgi-bin/WebObjects/Store.woa/wa/PathfinderSociety/getCharacterInfo", "POST", input.body, "same-origin",
            "XMLHttpRequest", "application/x-www-form-urlencoded; charset=UTF-8"
        ].joined(separator: " | "))
        #expect(site.requests.isEmpty, "the lookup is no page load")
    }

    @Test("No network and an answer that takes too long are told apart")
    func failures() async throws {
        try await site.show(.coordinator)
        try await stubFetch("async () => { throw new TypeError('Load failed'); }")
        let offline: LookupReply = try await site.page.call("characterInfo", input)
        #expect(offline.failure == "network" && offline.status == 0 && offline.text.isEmpty)
        try await stubFetch("""
            (url, options) => new Promise((resolve, reject) => {
              options.signal.addEventListener('abort', () => reject(new DOMException('Aborted', 'AbortError')));
            })
            """)
        let slow: LookupReply = try await site.page.call(
            "characterInfo", LookupInput(body: input.body, timeout: 50))
        #expect(slow.failure == "timeout")
    }

    @Test("A long page, such as the sign-in page of a sign-in that ran out, comes back cut short")
    func longAnswer() async throws {
        try await site.show(.coordinator)
        try await stubFetch("async () => ({ status: 200, text: async () => '<html>' + 'x'.repeat(5000) })")
        let reply: LookupReply = try await site.page.call("characterInfo", input)
        #expect(reply.text.count == 2000 && reply.text.hasPrefix("<html>"))
    }

    @Test("It asks only from paizo.com's own https page")
    func onlyFromPaizo() async throws {
        for address in ["https://paizo.com.example.net/coord", "http://paizo.com/coord", "https://example.com/"] {
            try await site.show(.coordinator, from: try #require(URL(string: address)))
            let stub = "async () => { window.asked = 'asked'; return { status: 200, text: async () => '{}' }; }"
            try await stubFetch(stub)
            let reply: LookupReply = try await site.page.call("characterInfo", input)
            #expect(reply.failure == "page", "\(address)")
            #expect(try await site.read("window.asked") == "undefined", "\(address)")
        }
    }
}
