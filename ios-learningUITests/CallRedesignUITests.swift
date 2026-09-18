import XCTest

final class CallRedesignUITests: XCTestCase {
    @MainActor
    func testOpenCloseAndDiagonalReturn() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Call"].tap()
        let row = app.buttons["call.profile.Janme smith"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let close = app.buttons["call.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Call redesigned detail"
        attachment.lifetime = .keepAlways
        add(attachment)
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let below = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.8))
        let originalCloseFrame = close.frame
        middle.press(forDuration: 0.1, thenDragTo: below)
        XCTAssertTrue(close.exists)
        XCTAssertEqual(close.frame, originalCloseFrame)
        let middleEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.3))
        middle.press(forDuration: 0.1, thenDragTo: middleEnd)
        XCTAssertTrue(close.exists)
        XCTAssertEqual(close.frame, originalCloseFrame)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.35))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(close.exists)
    }
}
