import XCTest

/// The planner without a campaign, as a new user opens it. An iPhone shows the Campaigns column alone, which was an
/// empty dark screen; an iPad says it in its right-hand column, the only one that is always there.
final class FirstStartUITests: XCTestCase {
    /// Deletes the demo's only campaign rather than start without one: the demo's library is only in memory, while
    /// the simulator's own may hold what another test left.
    func testWithoutACampaignThePlannerSaysHowToStart() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let addCampaign = app.buttons["addFirstCampaign"]
        XCTAssertTrue(app.navigationBars.firstMatch.appears(within: 20))
        XCTAssertFalse(addCampaign.exists, "It shows beside a campaign")
        app.deleteTheOnlyCampaign()
        XCTAssertTrue(addCampaign.isHittable)
        addCampaign.tap()
        XCTAssertTrue(app.navigationBars["New Campaign"].appears(within: 5))
    }
}

extension XCUIApplication {
    /// Deletes the launched demo's only campaign, which leaves the app as a new user finds it.
    func deleteTheOnlyCampaign() {
        let campaign = cells.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Demo:'")).firstMatch
        XCTAssertTrue(navigationBars.firstMatch.appears(within: 20))
        // An iPhone opens deeper in, and a smaller iPad held upright folds the Campaigns column away.
        for _ in 0..<3 where !(campaign.appears(within: 2) && campaign.isHittable) { goBack() }
        XCTAssertTrue(campaign.appears(within: 5))
        campaign.press(forDuration: 1.2)
        let delete = buttons["Delete"].firstMatch
        XCTAssertTrue(delete.appears(within: 5))
        delete.tap()
        XCTAssertTrue(staticTexts["Add a campaign to start planning."].appears(within: 5))
        // On that iPad the column now lies over the page, and the first tap beside it only closes it.
        if !TestDevice.isPhone { coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.2)).tap() }
    }
}
