import XCTest
import UIKit

final class FreePourDynamicsTests: XCTestCase {
    func testFreehandChangesSurfaceAndUndoRestoresCup() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication(); app.launch()
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        XCTAssertTrue(cup.waitForExistence(timeout: 12))
        let volume = app.staticTexts["volume"]
        let empty = volume.label
        func point(_ x: Double, _ y: Double) -> XCUICoordinate { cup.coordinate(withNormalizedOffset: .init(dx: x, dy: y)) }
        func save(_ name: String) { let a = XCTAttachment(screenshot: cup.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
        save("自由杯-空杯")
        point(0.46,0.51).press(forDuration:0.35, thenDragTo: point(0.54,0.47), withVelocity: XCUIGestureVelocity(rawValue:120), thenHoldForDuration:0.40)
        let changed = NSPredicate(format: "label != %@", empty)
        expectation(for:changed,evaluatedWith:volume);waitForExpectations(timeout:5)
        let first = volume.label; save("自由杯-首段输运")
        point(0.52,0.50).press(forDuration:0.55,thenDragTo:point(0.42,0.51),withVelocity:XCUIGestureVelocity(rawValue:90),thenHoldForDuration:0.22)
        expectation(for: NSPredicate(format:"label != %@",first),evaluatedWith:volume);waitForExpectations(timeout:5);save("自由杯-第二段")
        let undo=app.buttons["undo"];XCTAssertTrue(undo.isHittable);undo.tap()
        expectation(for:NSPredicate(format:"label == %@",first),evaluatedWith:volume);waitForExpectations(timeout:5)
        undo.tap();expectation(for:NSPredicate(format:"label == %@",empty),evaluatedWith:volume);waitForExpectations(timeout:5);XCTAssertFalse(undo.isEnabled)
    }
}
