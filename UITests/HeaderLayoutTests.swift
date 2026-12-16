import XCTest
import UIKit

/// Run the same test on a compact iPhone (e.g. SE 3rd generation) and
/// iPhone 15 Pro Max. No injected milk amount or test-only app state is used.
final class HeaderLayoutTests: XCTestCase {
    private let topButtonIDs = ["tutorials", "lookMenu", "shelf", "cleanMode", "wristControls", "controls"]
    private let craftButtonIDs = ["dirMode", "spreadMode", "craftTool"]
    private let dockButtonIDs = ["undo", "newCup", "replayCup", "saveCup"]

    func testHeaderStaysFixedFromEmptyToNearFullWithRealCupLongPress() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }

        let surface = app.descendants(matching: .any).matching(identifier: "cupSurface").firstMatch
        let title = app.staticTexts["swayTitle"]
        let mode = app.staticTexts["headerMode"]
        let volume = app.staticTexts["volume"]
        XCTAssertTrue(surface.waitForExistence(timeout: 12))
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(volume.waitForExistence(timeout: 5))
        XCTAssertTrue(mode.exists)
        XCTAssertEqual(mode.label, "自由拉花")
        XCTAssertEqual(try milkAmount(volume), 0, "The test must start with a genuinely empty cup")

        let buttonIDs = topButtonIDs
        let fixedIDs = ["swayTitle", "headerMode"] + topButtonIDs
        var baseline: [String: CGRect] = [:]
        for id in fixedIDs {
            let element = id == "swayTitle" || id == "headerMode" ? app.staticTexts[id] : app.buttons[id]
            XCTAssertTrue(element.exists, "Missing \(id)")
            baseline[id] = element.frame
        }
        let initialVolumeOrigin = volume.frame.origin
        let initialMode = mode.label
        let baseFont = UIFont.systemFont(ofSize: 24, weight: .semibold)
        let roundedDescriptor = baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
        let titleFont = UIFont(descriptor: roundedDescriptor, size: 24)
        let fullTitleWidth = ("Sway" as NSString).size(withAttributes: [.font: titleFont]).width

        func checkLayout(_ stage: String) {
            XCTAssertEqual(title.label, "Sway", stage)
            XCTAssertGreaterThanOrEqual(title.frame.width, fullTitleWidth - 1, "Title must not truncate: \(stage)")
            XCTAssertLessThanOrEqual(title.frame.height, titleFont.lineHeight + 2, "Title must stay on one line: \(stage)")
            XCTAssertEqual(mode.label, initialMode, "Pouring must preserve the current mode")
            XCTAssertEqual(volume.frame.minX, initialVolumeOrigin.x, accuracy: 0.5, "Volume origin: \(stage)")
            XCTAssertEqual(volume.frame.minY, initialVolumeOrigin.y, accuracy: 0.5, "Volume origin: \(stage)")
            XCTAssertGreaterThanOrEqual(volume.frame.minY, title.frame.maxY - 0.5, "Milk belongs below Sway")

            var visibleFrames: [(String, CGRect)] = []
            for id in fixedIDs {
                let element = id == "swayTitle" || id == "headerMode" ? app.staticTexts[id] : app.buttons[id]
                let frame = element.frame
                guard let original = baseline[id] else {
                    XCTFail("Missing baseline for \(id)")
                    return
                }
                XCTAssertEqual(frame.minX, original.minX, accuracy: 0.5, "\(id) x moved: \(stage)")
                XCTAssertEqual(frame.minY, original.minY, accuracy: 0.5, "\(id) y moved: \(stage)")
                XCTAssertEqual(frame.width, original.width, accuracy: 0.5, "\(id) width changed: \(stage)")
                XCTAssertEqual(frame.height, original.height, accuracy: 0.5, "\(id) height changed: \(stage)")
                XCTAssertGreaterThan(frame.width, 0, "\(id) has no visible width")
                XCTAssertGreaterThan(frame.height, 0, "\(id) has no visible height")
                XCTAssertTrue(app.frame.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(id) is off-screen: \(stage)")
                visibleFrames.append((id, frame))
            }
            visibleFrames.append(("volume", volume.frame))
            for i in visibleFrames.indices {
                for j in visibleFrames.indices where j > i {
                    let (leftID, leftFrame) = visibleFrames[i]
                    let (rightID, rightFrame) = visibleFrames[j]
                    let intersection = leftFrame.intersection(rightFrame)
                    XCTAssertTrue(intersection.isNull || intersection.width <= 0.5 || intersection.height <= 0.5,
                                  "\(leftID) overlaps \(rightID): \(stage)")
                }
            }
            for index in 1..<topButtonIDs.count {
                let previous = app.buttons[topButtonIDs[index - 1]].frame
                let next = app.buttons[topButtonIDs[index]].frame
                XCTAssertEqual(next.minX - previous.maxX, 7, accuracy: 0.5, "Header order / spacing: \(stage)")
                XCTAssertEqual(next.minY, previous.minY, accuracy: 0.5)
            }
            for id in buttonIDs {
                let button = app.buttons[id]
                XCTAssertEqual(button.frame.width, 36, accuracy: 0.5, "\(id) must be a uniform circle")
                XCTAssertEqual(button.frame.height, 36, accuracy: 0.5, "\(id) must be a uniform circle")
                // Undo, replay and save intentionally start disabled on an empty cup.
                if !["undo", "replayCup", "saveCup"].contains(id) || stage != "empty-0mL" {
                    XCTAssertTrue(button.isEnabled, "\(id) must be enabled: \(stage)")
                    XCTAssertTrue(button.isHittable, "\(id) must remain usable: \(stage)")
                }
            }
        }

        checkLayout("empty-0mL")
        shot("Header-01-empty-0mL")

        // The cup's actual Metal view receives touchesBegan/touchesEnded.
        // Its centre is always within the pouring zone, not the handle or chrome.
        let cupCentre = surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        cupCentre.press(forDuration: 0.30)
        XCTAssertTrue(waitForMilk(volume, atLeast: 1), "A real long press must deposit milk")
        let singleDigit = try milkAmount(volume)
        XCTAssertTrue((1...9).contains(singleDigit), "Exercise the single-digit width before crossing 10 mL")
        checkLayout("single-digit-\(singleDigit)mL")
        shot("Header-02-single-digit-\(singleDigit)mL")

        for _ in 0..<6 {
            if try milkAmount(volume) >= 10 { break }
            cupCentre.press(forDuration: 0.50)
        }
        XCTAssertTrue(waitForMilk(volume, atLeast: 10))
        let twoDigit = try milkAmount(volume)
        XCTAssertLessThan(twoDigit, 85, "Capture the digit-width transition separately from the full cup")
        checkLayout("two-digit-\(twoDigit)mL")
        shot("Header-03-two-digit-\(twoDigit)mL")

        // Bounded real gestures: at the default 82% flow, filling needs roughly
        // ten seconds of contact. Check geometry after every subsequent hold.
        for _ in 0..<12 {
            if try milkAmount(volume) >= 85 { break }
            cupCentre.press(forDuration: 2.0)
            let current = try milkAmount(volume)
            XCTAssertGreaterThanOrEqual(current, twoDigit)
            XCTAssertLessThanOrEqual(current, 90)
        }
        XCTAssertTrue(waitForMilk(volume, atLeast: 85), "Real pouring must reach a nearly full cup")
        let nearFull = try milkAmount(volume)
        checkLayout("near-full-\(nearFull)mL")
        shot("Header-04-near-full-\(nearFull)mL")

        // Also cover the exact reserved string, 90 / 90 mL.
        for _ in 0..<6 {
            if try milkAmount(volume) == 90 { break }
            cupCentre.press(forDuration: 0.50)
        }
        XCTAssertTrue(waitForMilk(volume, atLeast: 90))
        XCTAssertEqual(try milkAmount(volume), 90)
        checkLayout("full-90mL")
        shot("Header-05-full-90mL")
    }

    func testLookPanelPreviewsThemesAndRestoresWithoutDiscardingRealCup() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }
        let surface = app.descendants(matching: .any).matching(identifier: "cupSurface").firstMatch
        let volume = app.staticTexts["volume"]
        XCTAssertTrue(surface.waitForExistence(timeout: 12))
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.5)
        XCTAssertTrue(waitForMilk(volume, atLeast: 1))
        app.buttons["lookMenu"].tap()
        let panel = app.descendants(matching: .any).matching(identifier: "lookPanel").firstMatch
        let preview = app.descendants(matching: .any).matching(identifier: "lookCupPreview").firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        let keptAmount = try milkAmount(volume)
        XCTAssertEqual(app.buttons["lookMenu"].value as? String, "已展开")
        XCTAssertFalse(app.buttons["newCup"].exists, "The panel must replace, not cover, the dock")
        XCTAssertFalse(app.buttons["craftTool"].exists, "Compact preview clears the craft strip")
        XCTAssertTrue(preview.exists)
        XCTAssertLessThanOrEqual(preview.frame.maxY, panel.frame.minY + 1, "The full preview belongs above the panel")
        XCTAssertGreaterThanOrEqual(panel.frame.height, 269)
        XCTAssertLessThanOrEqual(panel.frame.height, 291)
        XCTAssertGreaterThan(preview.frame.minY, app.buttons["lookMenu"].frame.maxY)
        app.buttons["lookRestoreClassic"].tap()
        let roast = app.buttons["lookRoast-1"].frame.insetBy(dx: 0, dy: -2) // include capsule padding
        let minimumGap: CGFloat = panel.frame.height < 280 ? 9 : 14
        XCTAssertGreaterThanOrEqual(roast.minY - app.buttons["lookDrink-0"].frame.maxY, minimumGap)
        XCTAssertGreaterThanOrEqual(app.staticTexts["杯具材质"].frame.minY - roast.maxY, minimumGap)
        for id in ["lookDrink-0", "lookRoast-1", "lookCup-0", "lookTheme-0"] {
            XCTAssertEqual(app.buttons[id].value as? String, "已选", id)
        }
        for index in 0..<6 {
            XCTAssertTrue(app.buttons["lookDrink-\(index)"].exists)
            XCTAssertTrue(app.buttons["lookCup-\(index)"].exists)
        }
        shot("Look-01-classic-panel-and-real-cup")
        app.buttons["lookDrink-1"].tap()
        XCTAssertEqual(app.buttons["lookDrink-1"].value as? String, "已选")
        XCTAssertTrue(app.buttons["lookRoast-0"].exists)
        XCTAssertFalse(app.buttons["lookRoast-0"].isEnabled, "非咖啡保留烘焙行但禁止切换")
        app.buttons["lookCup-1"].tap()
        XCTAssertEqual(app.buttons["lookCup-1"].value as? String, "已选")
        for theme in [1, 0, 2] {
            app.buttons["lookTheme-\(theme)"].tap()
            XCTAssertEqual(app.buttons["lookTheme-\(theme)"].value as? String, "已选")
            shot("Look-02-matcha-black-cup-theme-\(theme)")
        }
        // A genuine press on the visible preview must never deposit milk.
        preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1)
        XCTAssertEqual(try milkAmount(volume), keptAmount)
        app.buttons["lookDone"].tap()
        XCTAssertFalse(panel.exists)
        XCTAssertTrue(app.buttons["craftTool"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["saveCup"].isEnabled)
        XCTAssertEqual(try milkAmount(volume), keptAmount)
        shot("Look-03-main-screen-selected-appearance")
        app.buttons["lookMenu"].tap()
        XCTAssertTrue(panel.waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["lookDrink-1"].value as? String, "已选")
        app.buttons["lookRestoreClassic"].tap()
        XCTAssertEqual(app.buttons["lookDrink-0"].value as? String, "已选")
        XCTAssertEqual(app.buttons["lookRoast-1"].value as? String, "已选")
        XCTAssertEqual(app.buttons["lookCup-0"].value as? String, "已选")
        XCTAssertEqual(app.buttons["lookTheme-0"].value as? String, "已选")
        XCTAssertEqual(try milkAmount(volume), keptAmount)
        shot("Look-04-restored-panel")
        app.buttons["lookMenu"].tap()
        XCTAssertFalse(panel.exists)
        XCTAssertEqual(app.buttons["lookMenu"].value as? String, "已收起")
        shot("Look-05-restored-main-screen")
    }

    private func milkAmount(_ volume: XCUIElement) throws -> Int {
        guard let first = volume.label.split(separator: " ").first, let amount = Int(first) else {
            XCTFail("Unreadable milk amount: \(volume.label)")
            throw NSError(domain: "HeaderLayoutTests", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Unreadable milk amount"])
        }
        return amount
    }

    private func waitForMilk(_ volume: XCUIElement, atLeast minimum: Int) -> Bool {
        let predicate = NSPredicate { object, _ in
            guard let element = object as? XCUIElement,
                  let first = element.label.split(separator: " ").first,
                  let amount = Int(first) else { return false }
            return amount >= minimum
        }
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: volume)], timeout: 3) == .completed
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
