import XCTest

/// The planner without a campaign, as a new user opens it. An iPhone shows the Campaigns column alone, which was an
/// empty dark screen; an iPad says it in the column beside it.
final class FirstStartUITests: XCTestCase {
    /// Deletes the demo's only campaign rather than start without one: the demo's library is only in memory, while
    /// the simulator's own may hold what another test left.
    func testWithoutACampaignThePlannerSaysHowToStart() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let campaign = app.cells.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Demo:'")).firstMatch
        XCTAssertTrue(app.navigationBars.firstMatch.appears(within: 20))
        // An iPhone opens deeper in, at the campaign's own list or a page of it.
        for _ in 0..<3 where TestDevice.isPhone && !campaign.appears(within: 2) { app.goBack() }
        XCTAssertTrue(campaign.appears(within: 5))
        let addCampaign = app.buttons["addFirstCampaign"]
        XCTAssertFalse(addCampaign.exists, "It shows beside a campaign")
        campaign.press(forDuration: 1.2)
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.appears(within: 5))
        delete.tap()

        XCTAssertTrue(app.staticTexts["Add a campaign to start planning."].appears(within: 5))
        XCTAssertTrue(addCampaign.isHittable)
        addCampaign.tap()
        XCTAssertTrue(app.navigationBars["New Campaign"].appears(within: 5))
    }
}
