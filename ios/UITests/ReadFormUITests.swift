import UIKit
import Vision
import XCTest

/// Reads a session's kept form for the numbers a seat lacks (R14.29): Read Form… in the kept form's menu shows what
/// it read for the seat, and Fill In puts it on the seat. `--demo-form` adds Demo Form to Scan Form, a drawn page
/// that says "A. Player     123456-2003     Kyra", and puts A. Player on Kyra into People without numbers, so a tap
/// in Who's here? makes the seat the form's row names and nothing is typed. For an iPad, as the other session
/// tests: the session's row and its page are side by side.
final class ReadFormUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        // Where Vision reads nothing in any picture, as on some hosted CI virtual machines, the app has nothing to
        // show: the kit's tests cover what is done with the lines.
        try XCTSkipUnless(Self.visionReadsText, "Vision can't read text on this machine")
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-form"]
        app.launch()
    }

    func testAReadFormFillsInTheSeatsEmptyNumbers() {
        startSessionAndSeatThePlayer()
        keepTheDemoForm()
        readTheForm()
        fillIn()
    }

    private func startSessionAndSeatThePlayer() {
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        tap(app.buttons["startSession"])
        tap(app.buttons["whosHere"])
        app.seatInWhosHere("A. Player")
        app.closeWhosHere()
        XCTAssertTrue(app.seatCharacter("Kyra").waitForExistence(timeout: 5),
                      "Kyra isn't seated: \(app.debugDescription)")
    }

    private func keepTheDemoForm() {
        let scan = app.buttons["scanForm"]
        scrollSession(to: scan)
        tap(scan)
        tap(app.buttons["Demo Form"])
        let kept = app.staticTexts["sessionFormPages"]
        XCTAssertTrue(waitUntil { kept.exists && kept.label.hasPrefix("1 page ·") },
                      "The page doesn't say one page is kept: \(app.debugDescription)")
    }

    /// Read Form… reads the page and shows the seat with what would be filled in, on (R14.29.7).
    private func readTheForm() {
        let actions = app.buttons["formActions"]
        scrollSession(to: actions)
        tap(actions)
        let read = app.buttons["readForm"]
        XCTAssertTrue(read.waitForExistence(timeout: 5), "The form's menu has no Read Form…: \(app.debugDescription)")
        XCTAssertTrue(read.isEnabled, "Read Form… is off though Kyra's seat has no numbers")
        read.tap()
        // Whether the row is one element with its switch or its texts are their own: the words are on screen.
        let proposal = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Org Play ID 123456, character 2003")).firstMatch
        XCTAssertTrue(proposal.waitForExistence(timeout: 60),
                      "The sheet doesn't propose 123456 and 2003 for Kyra: \(app.debugDescription)")
        let seat = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Kyra (A. Player)")).firstMatch
        XCTAssertTrue(seat.exists, "The proposal doesn't name its seat: \(app.debugDescription)")
        attachScreenshot("What the form read")
    }

    /// Fill In closes the sheet, and the seat has the numbers as if they were typed (R14.29.8).
    private func fillIn() {
        let fillIn = app.buttons["readFormFillIn"]
        XCTAssertTrue(fillIn.waitForExistence(timeout: 5) && fillIn.isEnabled,
                      "Fill In is off with a number on: \(app.debugDescription)")
        fillIn.tap()
        XCTAssertTrue(waitUntil { !fillIn.exists }, "Fill In left the sheet open: \(app.debugDescription)")
        let societyID = app.textFields["seatSocietyID.Kyra"]
        scrollSession(to: societyID)
        XCTAssertTrue(waitUntil { societyID.exists && societyID.value as? String == "123456" },
                      "Kyra's seat lacks the Org Play ID: \(String(describing: societyID.value))")
        XCTAssertEqual(app.textFields["seatCharacterNumber.Kyra"].value as? String, "2003",
                       "Kyra's seat lacks the character number")
    }

    // MARK: Helpers

    /// Whether Vision reads a number drawn in a picture, here in the test's own process on the same simulator.
    private static let visionReadsText: Bool = {
        let size = CGSize(width: 400, height: 80)
        let picture = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 32), .foregroundColor: UIColor.black
            ]
            ("123456-2003" as NSString).draw(at: CGPoint(x: 20, y: 20), withAttributes: attributes)
        }
        guard let image = picture.cgImage else { return false }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return false }
        return (request.results ?? []).contains { $0.topCandidates(1).first?.string.contains("123456-2003") == true }
    }()

    /// Swipes the session's page, not the event's list beside it, until the element is on screen.
    private func scrollSession(to element: XCUIElement) {
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) { page.swipeUp() }
    }

    /// Kept with the run's result, to look at the layout after a run.
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }
}
