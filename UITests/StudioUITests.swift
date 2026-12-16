import XCTest

final class StudioUITests: XCTestCase {
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    // 只在目标尚不可点时滚动，长详情页向上返回按钮时可反向查找。
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, upward: Bool = true) {
        _ = element.waitForExistence(timeout: 5)
        for _ in 0..<6 {
            if element.exists && element.isHittable { return }
            let scroll = app.scrollViews.firstMatch
            if upward { scroll.swipeUp() } else { scroll.swipeDown() }
        }
        XCTAssertTrue(element.exists && element.isHittable, "滚动后仍无法点击目标：\(element.identifier)")
    }

    func testAppleControlCenterAtlasAndWhiteStemPour() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait

        let app = XCUIApplication()
        app.launch()

        let surface = app.descendants(matching: .any).matching(identifier: "cupSurface").firstMatch
        XCTAssertTrue(surface.waitForExistence(timeout: 12))

        func ml() -> Int {
            Int(app.staticTexts["volume"].label.split(separator: " ").first ?? "") ?? -1
        }
        let frame = surface.frame
        let minDim = min(frame.width, frame.height) * 0.95
        func atStage(_ u: CGFloat, _ v: CGFloat) -> XCUICoordinate {
            let px = (u - 0.5) * minDim + frame.width * 0.5
            let py = (v - 0.5) * minDim + frame.height * 0.5
            return surface.coordinate(withNormalizedOffset: CGVector(dx: px / frame.width, dy: py / frame.height))
        }

        // 1. Test dragging Control Center height fader all the way to 0% bottom -> visually verify ZERO overflow!
        let fader = app.descendants(matching: .any).matching(identifier: "heightFader").firstMatch
        XCTAssertTrue(fader.waitForExistence(timeout: 5))
        fader.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 0.04, thenDragTo: fader.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.99)))
        Thread.sleep(forTimeInterval: 0.15)
        shot("01-苹果风主界面")

        // 2. 六项基础操作从独立手势实验进入，不作为真实教学。
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        let wingedCard = app.buttons["atlas-winged-tulip"]
        reveal(wingedCard, in: app)
        Thread.sleep(forTimeInterval: 0.25)
        shot("02-手势实验列表")
        wingedCard.tap()
        XCTAssertTrue(app.buttons["startPractice-winged-tulip"].waitForExistence(timeout: 5))
        let startBtn = app.buttons["startPractice-winged-tulip"]
        reveal(startBtn, in: app)
        startBtn.tap()
        XCTAssertTrue(app.staticTexts["tutorialInstruction"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["tutorialInstruction"].label.isEmpty)
        Thread.sleep(forTimeInterval: 0.30)
        shot("03-紧凑模拟操作指引")
        app.buttons["tutorialExit"].tap()

        // 3. Record live freehand Winged Tulip with crisp high white central stem!
        XCTContext.runActivity(named: "CAPTURE_POUR_START") { _ in Thread.sleep(forTimeInterval: 0.4) }
        atStage(0.45, 0.41).press(forDuration: 0.14, thenDragTo: atStage(0.47, 0.59), withVelocity: XCUIGestureVelocity(rawValue: 170), thenHoldForDuration: 0.04)
        atStage(0.48, 0.59).press(forDuration: 0.12, thenDragTo: atStage(0.50, 0.41), withVelocity: XCUIGestureVelocity(rawValue: 170), thenHoldForDuration: 0.04)
        atStage(0.51, 0.42).press(forDuration: 0.12, thenDragTo: atStage(0.53, 0.58), withVelocity: XCUIGestureVelocity(rawValue: 170), thenHoldForDuration: 0.04)
        atStage(0.53, 0.57).press(forDuration: 0.12, thenDragTo: atStage(0.55, 0.44), withVelocity: XCUIGestureVelocity(rawValue: 170), thenHoldForDuration: 0.04)

        atStage(0.59, 0.50).press(forDuration: 0.34, thenDragTo: atStage(0.53, 0.50), withVelocity: XCUIGestureVelocity(rawValue: 75), thenHoldForDuration: 0.08)
        atStage(0.66, 0.50).press(forDuration: 0.30, thenDragTo: atStage(0.60, 0.50), withVelocity: XCUIGestureVelocity(rawValue: 75), thenHoldForDuration: 0.08)
        atStage(0.71, 0.50).press(forDuration: 0.28, thenDragTo: atStage(0.66, 0.50), withVelocity: XCUIGestureVelocity(rawValue: 75), thenHoldForDuration: 0.08)

        // Slide unified fader up to high (~94%) and pull through from top heart edge -> leaves crisp white central stem!
        fader.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.90))
            .press(forDuration: 0.05, thenDragTo: fader.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)))
        atStage(0.78, 0.50).press(forDuration: 0.05, thenDragTo: atStage(0.22, 0.50), withVelocity: XCUIGestureVelocity(rawValue: 200), thenHoldForDuration: 0.02)
        fader.doubleTap()
        Thread.sleep(forTimeInterval: 0.55)
        shot("04-细白花茎成品")

        // Clean showcase + end video
        app.buttons["cleanMode"].tap()
        Thread.sleep(forTimeInterval: 0.40)
        XCTContext.runActivity(named: "CAPTURE_POUR_END") { _ in Thread.sleep(forTimeInterval: 0.25) }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["saveCup"].waitForExistence(timeout: 5))

        // Save upright card & verify gallery
        app.buttons["saveCup"].tap()
        XCTAssertTrue(app.staticTexts["saveNotice"].waitForExistence(timeout: 6))
        app.buttons["newCup"].tap()
        app.alerts.buttons["重新倒一杯"].tap()
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertEqual(ml(), 0)
    }

    func testHeartReferenceAndGuidedPourEntry() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        let teaching = app.buttons["baristaTeachingEntry"]
        reveal(teaching, in: app)
        teaching.tap()
        XCTAssertTrue(app.navigationBars["原作者教学"].waitForExistence(timeout: 6))
        let reference = app.descendants(matching: .any).matching(identifier: "baristaSource-AtlasHeart").firstMatch
        reveal(reference, in: app)
        XCTAssertFalse(app.staticTexts["tutorialInstruction"].exists)
        for asset in ["AtlasTulip3", "RefLeaf", "RefSwan"] {
            let source = app.descendants(matching: .any).matching(identifier: "baristaSource-\(asset)").firstMatch
            reveal(source, in: app)
        }
        shot("原作者教学-来源列表")
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["完成"].tap();app.buttons["tutorials"].tap();app.buttons["atlasPracticeTab"].tap()
        let heart = app.buttons["atlas-classic-heart"]
        reveal(heart, in: app)
        heart.tap()
        XCTAssertTrue(app.buttons["startPractice-classic-heart"].waitForExistence(timeout: 6))
        let fixed = app.descendants(matching: .any).matching(identifier: "baristaSource-AtlasHeart").firstMatch
        reveal(fixed, in: app)
        XCTAssertTrue(app.staticTexts["定点铺奶"].exists)
        let ripple = app.descendants(matching: .any).matching(identifier: "baristaSource-AtlasRippleHeart").firstMatch
        reveal(ripple, in: app)
        XCTAssertTrue(app.staticTexts["原地摆缸"].exists)
        XCTAssertFalse(app.staticTexts["单心：真实学习目标"].exists)
        shot("心形实验-两种手势来源对照")
        let start = app.buttons["startPractice-classic-heart"]
        reveal(start, in: app, upward: false)
        start.tap()
        XCTAssertTrue(app.staticTexts["tutorialInstruction"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["tutorialInstruction"].label.isEmpty)
        app.buttons["tutorialExit"].tap()
        XCTAssertTrue(app.buttons["dirMode"].waitForExistence(timeout: 5))
    }
}
