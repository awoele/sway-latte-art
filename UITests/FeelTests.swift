import XCTest
import UIKit

final class FeelTests: XCTestCase {
    private func shot(_ tag: String) {
        Thread.sleep(forTimeInterval: 0.35)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot());a.name=tag;a.lifetime = .keepAlways;add(a)
    }
    func testPanelAndPages() {
        continueAfterFailure=false;XCUIDevice.shared.orientation = .portrait
        let app=XCUIApplication(); app.launch()
        func el(_ id:String)->XCUIElement {app.descendants(matching:.any)[id].firstMatch}
        let menu=app.buttons["lookMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout:10));menu.tap();app.buttons["lookRestoreClassic"].tap()
        app.buttons["lookRoast-2"].tap()
        let ids=["lookPanel","lookCupPreview","lookDone","lookDrink-0","lookCup-4","lookTheme-1"]
        func rects()->[CGRect] {ids.map{el($0).frame}}
        let ref=rects(), roast = app.buttons["lookRoast-0"].frame
        XCTAssertLessThanOrEqual(ref[1].maxY,ref[0].minY+1);XCTAssertTrue(ref[0].contains(ref[5]))
        shot("A-Coffee")
        for i in [1,2,3,4,5,0] {
            app.buttons["lookDrink-\(i)"].tap()
            XCTAssertEqual(rects(),ref,"基底 \(i) 不允许改变杯面、抽屉和选项的布局")
            XCTAssertEqual(app.buttons["lookRoast-0"].frame,roast)
            XCTAssertEqual(app.buttons["lookRoast-0"].isEnabled,i==0)
            if i==1 {
                shot("B-Matcha");XCTAssertTrue(app.buttons["lookRoast-0"].exists)
                XCTAssertFalse(app.buttons["lookRoast-0"].isEnabled, "非咖啡保留烘焙行但禁止切换")
                app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:roast.midX,dy:roast.midY)).tap()
            }
        }
        XCTAssertEqual(app.buttons["lookRoast-2"].value as? String,"已选")
        app.buttons["lookRoast-1"].tap();app.buttons["lookCup-4"].tap();shot("C-Glass")
        app.buttons["lookTheme-1"].tap();shot("D-GlassLight")
        app.buttons["lookDrink-1"].tap();app.buttons["lookDone"].tap();app.buttons["controls"].tap()
        XCTAssertTrue(el("roastLevelPicker").waitForExistence(timeout:5));XCTAssertFalse(el("roastLevelPicker").isEnabled)
        shot("E-SettingsLight");app.buttons["完成"].tap();menu.tap();app.buttons["lookRestoreClassic"].tap();app.buttons["lookDone"].tap()
        app.buttons["controls"].tap();let jug=app.buttons["奶壶嘴"]
        for _ in 0..<2 where !jug.isHittable {app.swipeUp()};jug.tap();XCTAssertTrue(jug.isSelected)
        app.buttons["完成"].tap();shot("F-Jug");app.buttons["controls"].tap()
        let ptr=app.buttons["极简准星"];for _ in 0..<2 where !ptr.isHittable {app.swipeUp()};ptr.tap();XCTAssertTrue(ptr.isSelected)
        app.buttons["完成"].tap();shot("G-Pointer")
        let cup=el("cupSurface");cup.coordinate(withNormalizedOffset:.init(dx:0.50,dy:0.50)).press(forDuration:0.5)
        XCTAssertTrue(app.buttons["undo"].isEnabled);app.buttons["saveCup"].tap()
        XCTAssertTrue(app.staticTexts["saveNotice"].waitForExistence(timeout:5));app.buttons["shelf"].tap()
        let item=app.buttons["查看拉花作品"].firstMatch;XCTAssertTrue(item.waitForExistence(timeout:6));shot("H-Shelf");item.tap()
        XCTAssertTrue(app.navigationBars["我的拉花"].waitForExistence(timeout:5));shot("I-Detail")
    }
    func testManualEdgeAndArc() {
        continueAfterFailure=false;XCUIDevice.shared.orientation = .portrait
        let app=XCUIApplication();app.launch()
        func el(_ s:String)->XCUIElement {app.descendants(matching:.any)[s].firstMatch}
        let cup=el("cupSurface");XCTAssertTrue(cup.waitForExistence(timeout:10))
        app.buttons["tutorials"].tap();app.buttons["atlasPracticeTab"].tap();app.buttons["motion-heart"].tap()
        let phase=app.buttons["motionPhase-0"]
        for _ in 0..<3 where !phase.isHittable {app.swipeUp()};phase.tap()
        let start=app.buttons["motionStart"]
        for _ in 0..<3 where !start.isHittable {app.swipeUp()};start.tap()
        let manual=app.buttons["practiceManual"]
        XCTAssertTrue(manual.waitForExistence(timeout:8));manual.tap()
        XCTAssertTrue(el("recordedPracticeHint").label.contains("下方空圈"));shot("K-Curved")
        let f=cup.frame, r = min(f.width, f.height)*0.95*0.388
        let volume=el("volume"),before=volume.label
        let undo=app.buttons["undo"]
        for (x,y):(CGFloat,CGFloat) in [(0,0.92),(0,-0.92),(-0.92,0),(0.92,0)] {
            let c=cup.coordinate(withNormalizedOffset:.init(dx:0.5+x*r/f.width,dy:0.5+(y*r+38)/f.height))
            c.press(forDuration:0.41); XCTAssertTrue(undo.isEnabled);XCTAssertNotEqual(before,volume.label)
            undo.tap();XCTAssertEqual(volume.label,before);XCTAssertTrue(manual.isSelected)
        }
        app.buttons["recordedGuideExit"].tap();XCTAssertTrue(app.buttons["dirMode"].exists)
    }

    private func enterManualHeart(fromWrist: Bool = false, phase: Int = 0) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.buttons["tutorials"].waitForExistence(timeout: 12))
        if fromWrist {
            app.buttons["wristControls"].tap()
            let wrist = app.buttons["腕控"]
            for _ in 0..<3 where !wrist.isHittable { app.swipeUp() }
            XCTAssertTrue(wrist.isHittable); wrist.tap(); app.buttons["完成"].tap()
            XCTAssertEqual(app.buttons["wristControls"].value as? String, "当前腕控")
        }
        app.buttons["tutorials"].tap(); app.buttons["atlasPracticeTab"].tap(); app.buttons["motion-heart"].tap()
        for id in ["motionPhase-\(phase)", "motionStart"] {
            let button = app.buttons[id]
            for _ in 0..<4 where !button.isHittable { app.swipeUp() }
            button.tap()
        }
        let manual = app.buttons["practiceManual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 10)); manual.tap()
        XCTAssertTrue(manual.isSelected)
        return app
    }

    private func contactRing(_ app: XCUIApplication) -> XCUICoordinate {
        // First fusion stroke: the visible open ring in the empty cup, not the centre of the cup.
        let f = app.frame
        let radius = min(f.width, f.height) * 0.95 * 0.388 * (1 - 0.5 * pow(0.75, 1.6))
        return app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            .withOffset(.init(dx: -0.121 * radius, dy: 38))
    }

    func testHoldActualRing() {
        let app = enterManualHeart()
        let volume = app.staticTexts["volume"], undo = app.buttons["undo"]
        app.buttons["lookMenu"].tap(); app.buttons["lookDone"].tap()
        XCTAssertTrue(app.staticTexts["recordedPracticeHint"].label.contains("下方空圈"))
        let start = contactRing(app), before = volume.label
        shot("Hold-01-ready")
        start.press(forDuration: 1.70)
        shot("Hold-02-released")
        let after = volume.label
        print("HOLD-RING", start.screenPoint, before, after)
        XCTAssertNotEqual(after, before); XCTAssertTrue(undo.isEnabled)
        XCTAssertFalse(app.staticTexts["recordedPracticeHint"].label.contains("出奶中"))
        Thread.sleep(forTimeInterval: 0.55); XCTAssertEqual(volume.label, after)
        XCTAssertEqual(app.staticTexts["recordedPracticeProgress"].label, "第1笔 / 共2笔")
        undo.tap(); XCTAssertEqual(volume.label, before)
        start.press(forDuration: 0.16, thenDragTo: start.withOffset(.init(dx: 24, dy: 20)),
                    withVelocity: .init(rawValue: 70), thenHoldForDuration: 0.2)
        XCTAssertNotEqual(volume.label, before); XCTAssertTrue(undo.isEnabled)
        undo.tap(); XCTAssertEqual(volume.label, before)
        let flow = app.descendants(matching: .any)["flowSlider"].firstMatch
        flow.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.985)).tap()
        XCTAssertEqual(flow.value as? String, "0%")
        start.press(forDuration: 0.65); shot("Hold-03-off")
        XCTAssertEqual(volume.label, before)
        XCTAssertFalse(undo.isEnabled, "零流量不能产生空的撤销记录")
        XCTAssertFalse(app.buttons["practiceReview"].exists)
        XCTAssertTrue(app.staticTexts["recordedPracticeHint"].label.contains("流量"))
        flow.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.34)).tap()
        start.press(forDuration: 0.65)
        XCTAssertNotEqual(volume.label, before); XCTAssertTrue(undo.isEnabled)
    }

    func testManualRingAfterWristSelection() {
        let app = enterManualHeart(fromWrist: true)
        let volume = app.staticTexts["volume"], before = volume.label
        shot("Wrist-01-ready")
        let start = contactRing(app)
        start.press(forDuration: 0.80)
        shot("Wrist-02-released")
        print("WRIST-RING", start.screenPoint, before, volume.label, app.buttons["wristControls"].value ?? "-")
        XCTAssertNotEqual(volume.label, before)
        XCTAssertTrue(app.buttons["undo"].isEnabled)
        XCTAssertEqual(app.buttons["wristControls"].value as? String, "当前触屏")
        app.buttons["recordedGuideExit"].tap()
        XCTAssertEqual(app.buttons["wristControls"].value as? String, "当前腕控")
    }

    func testManualFullCupAndUndo() {
        let app = enterManualHeart(phase: 2)
        let volume = app.staticTexts["volume"], hint = app.staticTexts["recordedPracticeHint"]
        let before = volume.label
        let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            .withOffset(.init(dx: app.frame.width * 0.06, dy: 38))
        start.press(forDuration: 1.4)
        XCTAssertEqual(volume.label, "90 / 90 mL"); XCTAssertTrue(hint.label.contains("杯已满"))
        shot("Hold-04-full")
        start.press(forDuration: 0.45); app.buttons["undo"].tap()
        XCTAssertEqual(volume.label, before); XCTAssertTrue(hint.label.contains("下方空圈"))
        XCTAssertFalse(app.buttons["undo"].isEnabled)
        start.press(forDuration: 0.23)
        XCTAssertNotEqual(volume.label, before); XCTAssertTrue(app.buttons["undo"].isEnabled)
    }
}
