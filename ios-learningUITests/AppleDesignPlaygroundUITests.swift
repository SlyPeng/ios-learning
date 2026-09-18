import XCTest

final class AppleDesignPlaygroundUITests: XCTestCase {
    @MainActor
    func testGalleryAndInteractiveControls() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        capture("Design gallery", in: app)

        openDemo("response", in: app)
        let save = app.buttons["response.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(save.label.contains("已收藏"))
        save.tap()
        XCTAssertTrue(save.label.contains("收藏这份灵感"))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openDemo("spring", in: app)
        for _ in 0..<4 { app.buttons["spring.redirect"].tap() }
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openDemo("materials", in: app)
        app.buttons["切换背景"].tap()
        capture("Materials demo", in: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openDemo("sheets", in: app)
        app.buttons["sheet.open"].tap()
        let resize = app.buttons["sheet.resize"]
        XCTAssertTrue(resize.waitForExistence(timeout: 5))
        resize.tap()
        app.buttons["sheet.done"].tap()
        XCTAssertTrue(app.buttons["sheet.open"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openDemo("typography", in: app)
        XCTAssertTrue(app.buttons["typography.size"].waitForExistence(timeout: 5))
        capture("Typography demo", in: app)
    }

    @MainActor
    func testMomentumDragSnapsToCorner() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        openDemo("momentum", in: app)
        let tile = app.descendants(matching: .any).matching(identifier: "momentum.tile").firstMatch
        let surface = app.descendants(matching: .any).matching(identifier: "momentum.surface").firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        let start = tile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.8))
        start.press(forDuration: 0.1, thenDragTo: end)
        let landed = app.staticTexts["吸附位置：右下"]
        XCTAssertTrue(landed.waitForExistence(timeout: 5))
    }

    @MainActor
    func testAccessibilityPreviews() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        app.buttons["体验设置"].tap()
        let motion = app.switches["减少动态效果"]
        let transparency = app.switches["减少透明度"]
        motion.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        transparency.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(motion.value as? String, "1")
        XCTAssertEqual(transparency.value as? String, "1")
        app.buttons["完成"].tap()

        openDemo("materials", in: app)
        XCTAssertTrue(app.staticTexts["不透明材质"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        openDemo("typography", in: app)
        app.buttons["typography.size"].tap()
        app.buttons["辅助功能字号"].tap()
        capture("Accessibility typography", in: app)
    }

    @MainActor
    private func capture(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func openDemo(_ name: String, in app: XCUIApplication) {
        let link = app.buttons["demo.\(name)"]
        for _ in 0..<6 {
            if link.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(link.isHittable, "Missing demo: \(name)")
        link.tap()
    }
}
