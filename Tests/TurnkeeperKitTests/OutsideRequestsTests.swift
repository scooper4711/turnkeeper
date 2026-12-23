import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Requests to outside services")
struct OutsideRequestsTests {
    @Test("The app names itself, its version and the suite's website, and nothing else")
    func userAgent() {
        let pattern = /Turnkeeper\/[0-9.]+ \(Tableside Toolkit; \+https:\/\/www\.tablesidetoolkit\.com\)/
        #expect(OutsideRequests.userAgent.wholeMatch(of: pattern) != nil, "\(OutsideRequests.userAgent)")
    }

    @Test("The session for requests outside the kit's client sends that name")
    func session() {
        let headers = OutsideRequests.session.configuration.httpAdditionalHeaders
        #expect(headers?["User-Agent"] as? String == OutsideRequests.userAgent)
    }
}
