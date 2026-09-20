import XCTest

final class DishTableUITests: XCTestCase {
    @MainActor
    func testExploreOpenCloseAndServeDish() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        let dish = app.buttons["dish.宫保鸡丁"]
        XCTAssertTrue(dish.waitForExistence(timeout: 5))
        let original = dish.frame
        XCTAssertFalse(app.buttons["dishes.zoomOut"].exists)
        XCTAssertFalse(app.buttons["dishes.zoomIn"].exists)
        let canvas = app.scrollViews["dishes.canvas"]
        // 画布是全屏的（会延伸到悬浮 tab bar 下面），直接 canvas.pinch 的手指会落到 tab bar 上。
        // 改成在盘子本身上捏合，触点始终留在画布中间。
        dish.pinch(withScale: 0.7, velocity: -1)
        XCTAssertLessThan(dish.frame.width, original.width)
        dish.pinch(withScale: 1.4, velocity: 1)
        capture(app, name: "Compact table")
        canvas.swipeLeft()
        canvas.swipeRight()
        capture(app, name: "Dish table")
        dish.tap()
        let close = app.buttons["dish.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["宫保鸡丁"].exists)
        capture(app, name: "Dish recipe")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(dish.isHittable)
        dish.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        app.buttons["dishes.add"].tap()
        let confirm = app.buttons["dish.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["dish.template.0"].tap()
        XCTAssertTrue(confirm.isEnabled)
        let name = app.textFields["dish.name"]
        name.tap()
        name.typeText("测试")
        confirm.tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        let newDish = app.buttons["dish.宫保鸡丁测试"]
        XCTAssertTrue(newDish.isHittable)
        // The shrinking form leaves accessibility before the plate and sheet finish landing.
        let landed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            abs(newDish.frame.midX - canvas.frame.midX) < 3 && abs(newDish.frame.midY - canvas.frame.midY) < 3
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [landed], timeout: 5), .completed)
        XCTAssertLessThan(abs(newDish.frame.midX - canvas.frame.midX), 3)
        XCTAssertLessThan(abs(newDish.frame.midY - canvas.frame.midY), 3)
        capture(app, name: "Dish served")
    }

    @MainActor
    func testBoundedPanningAndInteractiveReturnInDarkAppearance() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        let canvas = app.scrollViews["dishes.canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        canvas.swipeRight()
        canvas.swipeRight()
        XCTAssertLessThan(abs(app.buttons["dish.青椒牛肉"].frame.midX - canvas.frame.midX), 3)
        canvas.swipeLeft()
        canvas.swipeLeft()
        XCTAssertLessThan(abs(app.buttons["dish.红烧肉"].frame.midX - canvas.frame.midX), 3)
        canvas.swipeUp()
        canvas.swipeUp()
        XCTAssertLessThan(abs(app.buttons["dish.蒜香鲜虾"].frame.midY - canvas.frame.midY), 3)
        canvas.swipeDown()
        canvas.swipeDown()
        XCTAssertLessThan(abs(app.buttons["dish.鲜肉小馄饨"].frame.midY - canvas.frame.midY), 3)
        app.buttons["dish.缤纷蛋炒饭"].tap()
        let close = app.buttons["dish.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        capture(app, name: "Dark glass detail")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.25))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.8))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["dish.缤纷蛋炒饭"].isHittable)
        app.buttons["dish.缤纷蛋炒饭"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        app.scrollViews.firstMatch.swipeUp()
        app.scrollViews.firstMatch.swipeUp()
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["dish.缤纷蛋炒饭"].isHittable)
    }

    @MainActor
    func testFullScreenEditorKeyboardDismissalAndRepeatedServing() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        app.buttons["dishes.add"].tap()
        let confirm = app.buttons["dish.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.isHittable)
        capture(app, name: "Full screen dish editor")
        app.buttons["取消"].tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        for suffix in ["滑动", "再次"] {
            app.buttons["dishes.add"].tap()
            XCTAssertTrue(confirm.waitForExistence(timeout: 5))
            app.buttons["dish.template.0"].tap()
            let name = app.textFields["dish.name"]
            name.tap()
            name.typeText(suffix)
            confirm.tap()
            XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
            let added = app.buttons["dish.宫保鸡丁" + suffix]
            XCTAssertTrue(added.waitForExistence(timeout: 5))
            XCTAssertTrue(added.isHittable)
            XCTAssertTrue(app.buttons["dishes.add"].isHittable)
        }
    }

    @MainActor
    func testPullDownImmediatelyAfterOpeningEditorCanReopen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        for attempt in 0..<3 {
            app.buttons["dishes.add"].tap()
            let confirm = app.buttons["dish.confirm"]
            XCTAssertTrue(confirm.waitForExistence(timeout: 5))
            if attempt == 1 {
                app.buttons["dish.template.0"].tap()
                app.textFields["dish.name"].tap()
                app.textFields["dish.name"].typeText("键盘")
            }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: attempt == 1 ? 0.12 : 0.28))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
            start.press(forDuration: 0.05, thenDragTo: end)
            XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.buttons["dishes.add"].isHittable)
        }
    }

    @MainActor
    func testPeripheralDishReturnsToOriginalPosition() {
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        for name in ["番茄炒蛋", "青椒牛肉", "鲜肉小馄饨"] {
            let dish = app.buttons["dish." + name]
            XCTAssertTrue(dish.waitForExistence(timeout: 5))
            let before = dish.frame
            dish.tap()
            let close = app.buttons["dish.close"]
            XCTAssertTrue(close.waitForExistence(timeout: 5))
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
            let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                abs(dish.frame.midX - before.midX) < 2 && abs(dish.frame.midY - before.midY) < 2
                    && abs(dish.frame.width - before.width) < 2
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 3), .completed, name)
        }
    }

    @MainActor
    func testPinchKeepsCenteredDishInPlaceAfterRelease() {
        let app = XCUIApplication()
        app.launchArguments = ["-dish-tests"]
        app.launch()
        app.tabBars.buttons["餐桌"].tap()
        let dish = app.buttons["dish.宫保鸡丁"]
        XCTAssertTrue(dish.waitForExistence(timeout: 5))
        let before = dish.frame
        for scale: CGFloat in [1.4, 1.8, 0.7] {
            // 同上：在盘子上捏合，避免触点落到悬浮 tab bar 上误切 tab。
            dish.pinch(withScale: scale, velocity: scale > 1 ? 1 : -1)
            XCTAssertLessThan(abs(dish.frame.midX - before.midX), 3)
            XCTAssertLessThan(abs(dish.frame.midY - before.midY), 3)
        }
    }

    @MainActor private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
