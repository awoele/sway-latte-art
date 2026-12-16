import XCTest

final class WristEntryTests: XCTestCase {
    func testWristModeAndBackKeepsCup() {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.buttons["wristControls"].waitForExistence(timeout:12))
        let surface = app.descendants(matching:.any).matching(identifier:"cupSurface").firstMatch
        surface.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).press(forDuration:0.5)
        let volume = app.staticTexts["volume"].label
        XCTAssertGreaterThan(Int(volume.split(separator:" ").first ?? "") ?? 0, 0)
        app.buttons["wristControls"].tap(); app.buttons["腕控"].tap(); app.buttons["完成"].tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"wristPreparation").firstMatch.waitForExistence(timeout:5))
        let wristHeight = app.staticTexts["wristHeightReadout"]
        XCTAssertTrue(wristHeight.waitForExistence(timeout:5))
        XCTAssertEqual(wristHeight.label,"腕控壶高，只读")
        let heightValue = wristHeight.value as? String ?? ""
        XCTAssertTrue(heightValue.hasSuffix("%"))
        let heightPercent = Int(heightValue.dropLast()) ?? -1
        XCTAssertTrue((0...100).contains(heightPercent))
        XCTAssertFalse(app.buttons["wristHeightReadout"].exists)
        XCTAssertFalse(app.sliders["wristHeightReadout"].exists)
        XCTAssertFalse(app.staticTexts["heightReadout"].exists)
        XCTAssertFalse(app.descendants(matching:.any).matching(identifier:"flowSlider").firstMatch.exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", "表冠")).firstMatch.exists)
        XCTAssertEqual(app.staticTexts["volume"].label,volume)
        app.buttons["wristControls"].tap(); app.buttons["触屏"].tap(); app.buttons["完成"].tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"flowSlider").firstMatch.waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["heightReadout"].waitForExistence(timeout:5))
        XCTAssertFalse(app.descendants(matching:.any).matching(identifier:"wristPreparation").firstMatch.exists)
        XCTAssertFalse(wristHeight.exists)
        XCTAssertEqual(app.staticTexts["volume"].label,volume)
    }
}
