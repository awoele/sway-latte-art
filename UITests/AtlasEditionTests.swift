import XCTest

final class AtlasEditionTests: XCTestCase {
    func shot(_ name:String){let s=XCTAttachment(screenshot:XCUIScreen.main.screenshot());s.name=name;s.lifetime = .keepAlways;add(s)}
    func testTwoPurposesAndLiveLesson() throws {
        continueAfterFailure=false; XCUIDevice.shared.orientation = .portrait
        let app=XCUIApplication();app.launch()
        func el(_ id:String)->XCUIElement {app.descendants(matching:.any)[id].firstMatch}
        let cup = el("cupSurface"), height = el("heightFader"), flow = el("flowSlider")
        XCTAssertTrue(height.waitForExistence(timeout: 8))
        let homeFrames = [cup.frame, height.frame, flow.frame]
        shot("Home-cup")
        app.buttons["tutorials"].tap()
        func tap(_ x:XCUIElement){if !x.isHittable {app.swipeUp()}; x.tap()}
        let work=app.buttons["work-wreath"], motion=app.buttons["atlasPracticeTab"]
        XCTAssertTrue(work.waitForExistence(timeout:10));XCTAssertTrue(motion.isHittable)
        for id in ["wreath","stag","fir","cottage"]{XCTAssertTrue(app.buttons["work-\(id)"].exists)}
        XCTAssertFalse(el("studyTechniqueSource").exists); XCTAssertFalse(el("baristaTeachingEntry").exists);shot("21-01-works")
        work.tap();let hero=el("workHero");XCTAssertTrue(hero.waitForExistence(timeout:6));let first=hero.label;hero.swipeLeft();XCTAssertNotEqual(hero.label,first);XCTAssertFalse(el("motionStart").exists);shot("21-02-hero")
        app.navigationBars.buttons.firstMatch.tap();motion.tap();XCTAssertTrue(el("motion-heart").exists);shot("21-03-practice")
        tap(el("motion-tulip"));let canvas=el("motionCanvas"); XCTAssertTrue(canvas.waitForExistence(timeout:8));XCTAssertFalse(el("workHero").exists)
        let toggle=el("motionToggle");XCTContext.runActivity(named:"S21_REAL_PRACTICE_LOOP") { _ in Thread.sleep(forTimeInterval:7.5) }; if (toggle.value as? String) == "播放中"{toggle.tap()};let prior=canvas.value as? String;Thread.sleep(forTimeInterval:0.35);XCTAssertEqual(canvas.value as? String,prior)
        el("motionSpeed").tap();let phase=el("motionPhase-2");tap(phase);shot("21-04-motion");XCTAssertNotEqual(canvas.value as? String,prior)
        let start=el("motionStart");tap(start); if app.alerts.firstMatch.exists {app.alerts.firstMatch.buttons.allElementsBoundByIndex.last?.tap()}
        let hint = el("recordedPracticeHint")
        XCTAssertTrue(hint.waitForExistence(timeout:8))
        XCTAssertEqual([cup.frame, height.frame, flow.frame], homeFrames)
        XCTAssertTrue(height.isHittable && flow.isHittable)
        shot("Classic-cup")
        let progress = el("recordedPracticeProgress")
        let before = progress.label
        XCTAssertTrue(hint.label.contains("断流再推"))
        el("recordedGuideReplay").tap()
        XCTAssertTrue(el("workReplaySurface").waitForExistence(timeout: 5))
        app.buttons["返回跟练"].tap()
        XCTAssertEqual(progress.label, before)
        el("recordedGuideNext").tap()
        XCTAssertNotEqual(progress.label, before)
        XCTAssertEqual([cup.frame, height.frame, flow.frame], homeFrames)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(flow.waitForExistence(timeout: 4))
        XCUIDevice.shared.orientation = .portrait
        el("recordedGuideExit").tap()
        XCTAssertTrue(el("dirMode").exists)
    }
    func testHeartPracticeKeepsHomeControlsAndContinuousPour() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
        let cup = element("cupSurface"), height = element("heightFader"), flow = element("flowSlider")
        XCTAssertTrue(height.waitForExistence(timeout: 8))
        let frames = [cup.frame, height.frame, flow.frame]
        shot("Free-pour-home")
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        app.buttons["motion-heart"].tap()
        let phase = app.buttons["motionPhase-2"]
        for _ in 0..<4 where !phase.isHittable { app.swipeUp() }
        phase.tap()
        let start = app.buttons["motionStart"]
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        start.tap()
        let hint = element("recordedPracticeHint")
        XCTAssertTrue(hint.waitForExistence(timeout: 8))
        XCTAssertTrue(hint.label.contains("抬壶穿心"))
        XCTAssertEqual(frames, [cup.frame, height.frame, flow.frame])
        let progress = element("recordedPracticeProgress")
        XCTAssertEqual(progress.label, "第2笔 / 共2笔")
        let f = cup.frame
        func point(_ x: CGFloat) -> XCUICoordinate {
            let r = min(f.width, f.height)*0.95*0.388
            return cup.coordinate(withNormalizedOffset: .init(dx: 0.5+x*r/f.width, dy: 0.5))
        }
        // Practice edition: source frame 522 = (0.162581, 0). The atlas original remains at -0.060419.
        point(0.163).press(forDuration: 0.25, thenDragTo: point(-0.82),
                           withVelocity: XCUIGestureVelocity(rawValue: 85), thenHoldForDuration: 0)
        XCTAssertEqual(progress.label, "跟练完成")
        shot("Heart-continuous-cut")
        app.buttons["practiceReview"].tap()
        XCTAssertTrue(app.buttons["practiceReviewPath"].waitForExistence(timeout: 24))
        XCTAssertTrue(app.staticTexts["纯领航"].exists)
        XCTAssertTrue(app.staticTexts["分段复盘"].exists)
        shot("52-Guided-Review")
        app.buttons["practiceReviewClose"].tap()
        app.buttons["lookMenu"].tap()
        app.buttons["lookDrink-1"].tap()
        app.buttons["lookCup-2"].tap()
        XCTAssertTrue(app.buttons["lookRoast-1"].exists)
        XCTAssertFalse(app.buttons["lookRoast-1"].isEnabled, "非咖啡保留烘焙行但禁止切换")
        shot("52-Heart-Look")
        app.buttons["lookRestoreClassic"].tap()
        app.buttons["lookDone"].tap()
        element("undo").tap()
        XCTAssertEqual(progress.label, "第2笔 / 共2笔")
        XCTAssertTrue(hint.label.contains("抬壶穿心"))
        element("recordedGuideExit").tap()
        XCTAssertEqual(frames, [cup.frame, height.frame, flow.frame])
    }

    func testHandsOnRealHeartAndReview() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
        let cup = el("cupSurface"), height = el("heightFader"), flow = el("flowSlider")
        XCTAssertTrue(cup.waitForExistence(timeout: 10))
        let baseHeight = height.value as? String, baseFlow = flow.value as? String
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        shot("52-Course-Covers")
        app.buttons["motion-heart"].tap()
        let phase = app.buttons["motionPhase-2"]
        for _ in 0..<4 where !phase.isHittable { app.swipeUp() }
        phase.tap()
        let start = app.buttons["motionStart"]
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        start.tap()
        let guided = app.buttons["practiceGuided"], manual = app.buttons["practiceManual"]
        XCTAssertTrue(guided.waitForExistence(timeout: 10))
        XCTAssertTrue(guided.isSelected)
        XCTAssertFalse(app.buttons["practiceReview"].exists, "预铺的底图不能算作练习输入")
        let volume = el("volume")
        let before = volume.label
        shot("52-Guided-Start")
        manual.tap()
        XCTAssertTrue(manual.isSelected)
        // Deliberately keep the jug below the high reference and choose a smaller stream.
        height.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.8)).press(forDuration: 0.08, thenDragTo: height.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.40)))
        flow.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.79)).tap()
        let h = height.value as? String, q = flow.value as? String
        XCTAssertNotNil(h); XCTAssertNotNil(q)
        XCTAssertEqual(volume.label, before, "调节时不能让准备段自行出奶")
        shot("52-Manual-Start")
        let f = cup.frame
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            let r = min(f.width, f.height) * 0.95 * 0.388
            return cup.coordinate(withNormalizedOffset: .init(dx: 0.5 + x*r/f.width, dy: 0.5 + (y*r+38)/f.height))
        }
        // The selected phase starts late in stroke 2. A completely unrelated
        // contact must deposit real milk, but must not finish that prefilled stroke.
        point(0.48, -0.46).press(forDuration: 0.23)
        XCTAssertEqual(el("recordedPracticeProgress").label, "第2笔 / 共2笔")
        XCTAssertTrue(app.buttons["undo"].isEnabled)
        app.buttons["undo"].tap()
        XCTAssertTrue(manual.isSelected)
        XCTAssertEqual(volume.label, before)
        XCTAssertFalse(app.buttons["practiceReview"].exists)
        point(0.163, 0.008).press(forDuration: 0.25, thenDragTo: point(-0.86, 0.066),
                                  withVelocity: XCUIGestureVelocity(rawValue: 135), thenHoldForDuration: 0.08)
        let progress = el("recordedPracticeProgress")
        shot("52-Manual-Finish")
        XCTAssertEqual(progress.label, "跟练完成")
        XCTAssertEqual(h, height.value as? String); XCTAssertEqual(q, flow.value as? String)
        app.buttons["practiceReview"].tap()
        let path = app.buttons["practiceReviewPath"]
        XCTAssertTrue(path.waitForExistence(timeout: 24))
        XCTAssertTrue(app.staticTexts["纯实操"].exists)
        XCTAssertTrue(app.staticTexts["分段复盘"].exists)
        XCTAssertFalse(app.staticTexts["整杯复盘"].exists)
        XCTAssertTrue(app.staticTexts["贴面铺心 · 抬壶穿心"].exists)
        shot("52-Manual-Review")
        path.tap()
        let slider = app.sliders.firstMatch
        for _ in 0..<3 where !slider.isHittable {
            let top = app.coordinate(withNormalizedOffset: .init(dx: 0.84, dy: 0.82))
            top.press(forDuration: 0.04, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.84, dy: 0.42)),
                      withVelocity: XCUIGestureVelocity(rawValue: 640), thenHoldForDuration: 0.22)
        }
        XCTAssertTrue(slider.exists)
        slider.adjust(toNormalizedSliderPosition: 0.74)
        shot("52-Manual-Path")
        app.buttons["practiceReviewClose"].tap()
        let finishedVolume = volume.label
        app.buttons["newCup"].tap()
        app.alerts.firstMatch.buttons["取消"].tap()
        XCTAssertEqual(volume.label, finishedVolume)
        XCTAssertEqual(progress.label, "跟练完成")
        XCTAssertTrue(app.buttons["practiceReview"].exists)
        app.buttons["undo"].tap()
        XCTAssertTrue(manual.isSelected)
        XCTAssertFalse(app.buttons["practiceReview"].exists)
        XCTAssertEqual(volume.label, before)
        app.buttons["recordedGuidePrev"].tap()
        XCTAssertTrue(manual.isSelected)
        XCTAssertEqual(h, height.value as? String); XCTAssertEqual(q, flow.value as? String)
        app.buttons["recordedGuideNext"].tap()
        XCTAssertTrue(manual.isSelected)
        app.buttons["newCup"].tap()
        app.alerts.firstMatch.buttons["重新倒一杯"].tap()
        XCTAssertTrue(manual.isSelected)
        XCTAssertEqual(volume.label, before)
        XCTAssertFalse(app.buttons["practiceReview"].exists)
        XCTAssertEqual(h, height.value as? String); XCTAssertEqual(q, flow.value as? String)
        guided.tap()
        XCTAssertTrue(guided.isSelected)
        flow.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(manual.isSelected, "调流接管后不能自动切回领航")
        app.buttons["recordedGuideExit"].tap()
        XCTAssertEqual(baseHeight, height.value as? String); XCTAssertEqual(baseFlow, flow.value as? String)
    }

    func testPitcherLiveCapture() {
        continueAfterFailure=false;XCUIDevice.shared.orientation = .portrait
        let app=XCUIApplication();app.launch();let cup=app.descendants(matching:.any)["cupSurface"].firstMatch
        XCTAssertTrue(cup.waitForExistence(timeout:8));let direction=app.buttons["dirMode"]
        XCTAssertEqual(direction.value as? String,"跟手握姿，270度");XCTAssertEqual(cup.value as? String,"壶嘴朝向屏幕270度");shot("20-01-ready")
        direction.tap();XCTAssertEqual(direction.value as? String,"随杯，270度");direction.tap()
        func p(_ x:Double,_ y:Double)->XCUICoordinate {cup.coordinate(withNormalizedOffset:.init(dx:x,dy:y))}
        XCTContext.runActivity(named:"S20_LIVE_STATIONARY_AND_RETREAT") { _ in
            // Hold, move RIGHT against the LEFT-facing grip, and pause on that side without lifting.
            p(0.52,0.52).press(forDuration:2.1,thenDragTo:p(0.68,0.52),withVelocity:XCUIGestureVelocity(rawValue:27),thenHoldForDuration:1.7)
        }
        XCTAssertGreaterThan(Int(app.staticTexts["volume"].label.split(separator:" ").first ?? "0") ?? 0,0)
        shot("20-05-release");app.buttons["cleanMode"].tap();XCTAssertFalse(app.buttons["dirMode"].exists);shot("20-06-clean")
    }
}
