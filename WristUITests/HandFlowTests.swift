import XCTest

@MainActor
final class HandFlowTests: XCTestCase {
    private let bundleID = "studio.pourlab.freepour.watchkitapp"
    private let leftGuidance = "左手拿空杯"
    private let rightGuidance = "右手拿空杯"

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, in app: XCUIApplication) throws {
        let e = element(id, in: app)
        XCTAssertTrue(e.waitForExistence(timeout: 10), "Missing identifier: \(id)")
        guard e.exists else { throw FlowError.missingElement }
        if !e.isHittable { app.swipeUp() }
        XCTAssertTrue(e.isHittable, "Not hittable: \(id)")
        guard e.isHittable else { throw FlowError.missingElement }
        e.tap()
    }

    private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testLeftRightAndPersistence() throws {
        continueAfterFailure = false
        XCTAssertNotEqual(leftGuidance, rightGuidance)
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launch()
        if !element("hand.left", in: app).exists { try tap("hand.change", in: app) }
        capture("00-initial", app: app)
        for (side, guidance) in [("left", leftGuidance), ("right", rightGuidance)] {
            if !element("hand.\(side)", in: app).exists {
                try tap("hand.change", in: app)
            }
            try tap("hand.\(side)", in: app)
            XCTAssertTrue(app.staticTexts[guidance].waitForExistence(timeout: 10),
                          "Expected \(side) guidance not visible")
            let warnings = app.staticTexts.matching(NSPredicate(format:"label BEGINSWITH %@", "系统设置为"))
            if warnings.count > 0 {
                let text = warnings.firstMatch.label
                XCTAssertTrue(text.contains("左腕") && text.contains("右腕")); XCTAssertFalse(text.contains("left") || text.contains("right"))
            }
            capture("\(side)-01-guidance", app: app)
            try tap("wrist.confirm", in: app)
            XCTAssertTrue(app.staticTexts["先把空杯扶正"].waitForExistence(timeout: 8))
            XCTAssertFalse(app.buttons["wrist.begin"].exists)
            capture("\(side)-02-confirmed", app: app)
            app.terminate()
            app.launch() // No test reset/hand override arguments: persistence must be real.
            let change = element("hand.change", in: app)
            XCTAssertTrue(change.waitForExistence(timeout: 10))
            // Screenshot difference or re-selecting a hand does not prove persistence.
            XCTAssertTrue(app.staticTexts[guidance].exists,
                           "Hand-specific preparation must persist across a cold app launch")
            capture("\(side)-03-relaunched", app: app)
        }
    }

    private enum FlowError: Error { case missingElement }
}
