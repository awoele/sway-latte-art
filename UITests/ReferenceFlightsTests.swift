import XCTest
import UIKit

final class ReferenceFlightsTests: XCTestCase {
    private func keepShot(_ name: String, screenshot: XCUIScreenshot = XCUIScreen.main.screenshot()) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func wait(_ description: String, timeout: TimeInterval = 8, until condition: @escaping () -> Bool) {
        let predicate = NSPredicate { _, _ in condition() }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed, description)
    }

    // Compare the cup itself, not clocks, toolbar text or the modal's background.
    private func cupPixels(_ image: UIImage) throws -> [UInt8] {
        let source = try XCTUnwrap(image.cgImage)
        let side = 96
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(
                data: bytes.baseAddress, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.interpolationQuality = .medium
            context.draw(source, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return pixels
    }

    func testReadingReferenceDoesNotReplaceCurrentCup() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        XCTAssertTrue(cup.waitForExistence(timeout: 12))

        // Leave a real, nonempty cup: an accidental reset must not pass on a blank baseline.
        let volume = app.staticTexts["volume"]
        let initialVolume = volume.label
        let start = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.52))
        let end = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.48))
        start.press(forDuration: 0.7, thenDragTo: end,
                    withVelocity: XCUIGestureVelocity(rawValue: 80), thenHoldForDuration: 0.3)
        wait("The baseline pour must change cup volume") { volume.label != initialVolume }
        Thread.sleep(forTimeInterval: 1.5) // Let the fluid settle before taking the baseline.
        let savedVolume = volume.label
        let savedMode = app.staticTexts["headerMode"].label
        let baselineShot = cup.screenshot()
        let baseline = try cupPixels(baselineShot.image)
        keepShot("ReferenceFlights-01-current-cup", screenshot: baselineShot)
        keepShot("ReferenceFlights-02-studio-before")

        app.buttons["tutorials"].tap()
        let own = app.buttons["work-wreath"]
        XCTAssertTrue(own.waitForExistence(timeout: 8)); own.tap()
        XCTAssertTrue(app.buttons["workHero"].firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap(); app.buttons["atlasPracticeTab"].tap(); app.buttons["motion-tulip"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["motionCanvas"].firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap();app.buttons["完成"].tap()
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["tutorials"].isHittable)
        XCTAssertFalse(app.staticTexts["tutorialInstruction"].exists, "Exploration must not start a lesson")
        XCTAssertEqual(volume.label, savedVolume, "Leaving playback must preserve cup volume")
        XCTAssertEqual(app.staticTexts["headerMode"].label, savedMode, "Exploration must preserve the current mode")
        Thread.sleep(forTimeInterval: 0.5)
        let returnedShot = cup.screenshot()
        let returned = try cupPixels(returnedShot.image)
        var difference = 0.0
        for index in baseline.indices where index % 4 != 3 {
            difference += abs(Double(baseline[index]) - Double(returned[index]))
        }
        let meanDifference = difference / Double(96 * 96 * 3 * 255)
        XCTAssertLessThan(meanDifference, 0.06, "Reference playback must not replace the actual cup texture")
        keepShot("ReferenceFlights-09-returned-cup", screenshot: returnedShot)
        keepShot("ReferenceFlights-10-studio-after")
    }
}
