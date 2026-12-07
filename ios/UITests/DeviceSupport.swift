import XCTest

/// What differs between running the tests on an iPad and on an iPhone, where the board shows the ladder alone
/// and the planner one column at a time.
enum TestDevice {
    /// The model the tests run on, such as "iPhone18,1": the simulated one in a simulator.
    static var isPhone: Bool {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated.hasPrefix("iPhone")
        }
        var system = utsname()
        uname(&system)
        let machine = withUnsafeBytes(of: &system.machine) { String(bytes: $0.prefix { $0 != 0 }, encoding: .utf8) }
        return machine?.hasPrefix("iPhone") ?? false
    }
}

/// What every UI test launches the app with, before its own arguments.
enum UITestLaunch {
    /// Animations off: XCUITest otherwise waits for them after a menu closes, up to 60 seconds each time (#235).
    static let arguments = ["-UITestNoAnimations"]
}

extension XCUIApplication {
    /// The acting combatant's battle card: beside the ladder on an iPad, opened from the Card button on an iPhone.
    func showBoardCard() {
        guard TestDevice.isPhone else { return }
        let card = buttons["Card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
    }

    /// Back to the ladder: on an iPhone, closes the card's sheet.
    func closeBoardCard() {
        guard TestDevice.isPhone else { return }
        buttons["Done"].firstMatch.tap()
    }

    /// From the planner's detail page to the campaign's list: on an iPhone they are one behind the other.
    func showCampaignList() {
        guard TestDevice.isPhone else { return }
        goBack()
    }

    /// Swipes up until the element is on screen; a form makes its rows as they come into view.
    func scroll(to element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { swipeUp() }
    }

    /// Back to the page before, or on an iPad to its hidden sidebar. The navigation bar's first button, except on an
    /// iPhone Duo, which puts the bar's buttons in a bar of its own along the side of the display.
    func goBack() {
        let back = buttons["BackButton"].firstMatch
        let first = navigationBars.buttons.element(boundBy: 0)
        let deadline = Date().addingTimeInterval(10)
        while !back.exists, !first.exists, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        let button = back.exists && back.isHittable ? back : first
        XCTAssertTrue(button.exists, "Nothing to go back with")
        button.tap()
    }
}

extension XCTestCase {
    /// Whether the condition holds within the timeout, checked every 0.2 seconds.
    func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }
}
