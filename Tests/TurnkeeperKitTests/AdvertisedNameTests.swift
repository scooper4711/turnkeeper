import Network
import Testing
@testable import TurnkeeperKit

@Suite("The name a table is advertised under")
struct AdvertisedNameTests {
    private func added(_ name: String) -> NWListener.ServiceRegistrationChange {
        .add(.service(name: name, type: tableServiceType, domain: "local.", interface: nil))
    }

    @Test("A registration's name is the one Bonjour gave, a removal or another endpoint has none")
    func nameOfAChange() {
        #expect(AdvertisedName.name(of: added("CI simulator 1 (2)")) == "CI simulator 1 (2)")
        #expect(AdvertisedName.name(of: .remove(.service(name: "iPad", type: tableServiceType, domain: "local.",
                                                         interface: nil))) == nil)
        #expect(AdvertisedName.name(of: .add(.hostPort(host: "127.0.0.1", port: 4321))) == nil)
    }

    @Test("Asking before the table is registered waits for its name")
    func waitsForTheRegistration() async {
        let advertised = AdvertisedName()
        let first = Task { await advertised.value() }
        let second = Task { await advertised.value() }
        try? await Task.sleep(for: .milliseconds(50))
        advertised.update(.remove(.service(name: "iPad", type: tableServiceType, domain: "local.", interface: nil)))
        advertised.update(added("iPad (2)"))
        #expect(await first.value == "iPad (2)")
        #expect(await second.value == "iPad (2)")
    }

    @Test("Asking later gives the newest name, after Bonjour renamed the table")
    func newestName() async {
        let advertised = AdvertisedName()
        advertised.update(added("iPad"))
        advertised.update(added("iPad (2)"))
        #expect(await advertised.value() == "iPad (2)")
    }

    @Test("Stopping before the table is registered ends the wait, and a name arriving later is harmless")
    func finishedBeforeRegistration() async {
        let advertised = AdvertisedName()
        let first = Task { await advertised.value() }
        let second = Task { await advertised.value() }
        try? await Task.sleep(for: .milliseconds(50))
        advertised.finish()
        #expect(await first.value == nil)
        #expect(await second.value == nil)
        #expect(await advertised.value() == nil)
        advertised.update(added("iPad"))
        #expect(await advertised.value() == "iPad")
    }

    @Test("Stopping the host ends a wait for its name")
    func stoppedHost() async throws {
        let host = try TableHost(name: "iPad", code: "4321", art: { _ in nil })
        let name = Task { await host.advertisedName() }
        try? await Task.sleep(for: .milliseconds(50))
        host.stop()
        #expect(await name.value == nil)
    }

    @Test("A table that isn't advertised has no name")
    func notAdvertised() async throws {
        let host = try TableHost(name: nil, code: "4321", art: { _ in nil })
        #expect(await host.advertisedName() == nil)
    }
}
