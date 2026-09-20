import XCTest

final class PlazaFeedUITests: XCTestCase {
    @MainActor
    func testPlazaShowsMapItemWithoutChrome() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let plazaTab = app.tabBars.buttons["广场"]
        XCTAssertTrue(plazaTab.waitForExistence(timeout: 5))
        plazaTab.tap()

        XCTAssertTrue(app.buttons["plaza.item.map"].waitForExistence(timeout: 5))
        // 广场保持干净：没有导航标题，也没有任何说明文字。
        XCTAssertEqual(app.navigationBars.count, 0)
        XCTAssertEqual(app.staticTexts.count, 0)

        capture(app, name: "Plaza map item")
    }

    @MainActor
    func testOpeningMapAndReturningByDrag() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        app.tabBars.buttons["广场"].tap()
        let item = app.buttons["plaza.item.map"]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()

        let close = app.buttons["plaza.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        // 等过渡结束、地图瓦片加载完再截图。（app 是独立进程，测试这边等待它照常渲染。）
        Thread.sleep(forTimeInterval: 2)
        capture(app, name: "Plaza map detail")

        // 从左侧边缘向右拖动返回。
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.35))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.45))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(item.waitForExistence(timeout: 5))

        // 再打开一次，用关闭按钮返回。
        item.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(item.waitForExistence(timeout: 5))
    }

    @MainActor private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
