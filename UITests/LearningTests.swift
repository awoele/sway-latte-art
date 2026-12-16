import XCTest

final class LearningTests: XCTestCase {
    private func keep(_ shot: XCUIScreenshot, _ name: String) {
        let a = XCTAttachment(data: shot.pngRepresentation, uniformTypeIdentifier: "public.png")
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private let christmas = ["wreath", "stag", "fir", "cottage", "sleigh", "crystal", "snowman", "bells", "candle", "bauble"]

    func testCategoryToStrokeLessonAndWholePractice() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        app.buttons["workCategory-sky"].tap()
        XCTAssertFalse(app.buttons["work-wreath"].exists)
        app.buttons["work-saturn"].tap()
        app.buttons["workTechnique"].tap()
        XCTAssertTrue(app.navigationBars["前后环遮挡"].waitForExistence(timeout: 6))
        keep(app.screenshot(), "学习扩充-动作分解")
        let replay = app.buttons["drillReplay"]
        if !replay.isHittable { app.swipeUp() }
        replay.tap()
        XCTAssertTrue(app.buttons["半速"].isSelected)
        let play = app.buttons["workReplayPlay"]
        play.tap()
        expectation(for: NSPredicate(format: "value == %@", "已倒完"), evaluatedWith: play)
        waitForExpectations(timeout: 25)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["startDrillLesson"].tap()
        let progress = app.staticTexts["recordedPracticeProgress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        XCTAssertEqual(progress.label, "第1笔 / 共3笔")
        keep(app.screenshot(), "学习扩充-星环细线")
        app.buttons["recordedGuideExit"].tap()
        app.buttons["tutorials"].tap()
        app.buttons["workCategory-plants"].tap()
        keep(app.screenshot(), "学习扩充-花草分类")
        app.buttons["work-ginkgo"].tap()
        app.buttons["workFullPractice"].tap()
        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["recordedPracticeTitle"].label, "双扇银杏")
        XCTAssertEqual(progress.label, "第1笔 / 共16笔")
    }

    private let galleryGroups = [
        ("classic", ["heart", "tulip", "leaf", "wing", "duotulip", "quadtulip", "twinheart"]),
        ("animals", ["swallowtail", "swan", "peacock", "koi", "medusa", "moonhare", "dragonfly", "nautilus", "papercrane"]),
        ("scenes", ["breaker", "sail", "beacon", "alpine", "parasol"]),
        ("plants", ["camellia", "ginkgo", "iris", "lilybell", "wheat"]),
        ("sky", ["saturn", "balloon", "starfall"])
    ]

    func testClassicHeartAndTulipReplays() throws {
        try captureWorks([("classic", ["heart", "tulip", "wing"])])
    }

    func testPairedHeartPlateAndClassicPhase() throws {
        try captureWorks([("classic", ["twinheart"])])
        let app = XCUIApplication()
        app.buttons["atlasPracticeTab"].tap()
        let course = app.buttons["motion-quadtulip"]
        for _ in 0..<6 where !course.isHittable { app.swipeUp() }
        course.tap()
        let phase = app.buttons["motionPhase-3"]
        for _ in 0..<3 where !phase.isHittable { app.swipeUp() }
        phase.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "第三瓣在中轴上")).firstMatch.exists)
        let start = app.buttons["motionStart"]
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        start.tap()
        let header = app.staticTexts["recordedPracticeHint"]
        XCTAssertTrue(header.waitForExistence(timeout: 8))
        XCTAssertTrue(header.label.contains("第三层短推"))
        XCTAssertEqual(app.staticTexts["recordedPracticeProgress"].label, "第4笔 / 共5笔")
    }

    func testCaptureChristmasWorks() throws {
        try captureWorks([("christmas", christmas)])
    }

    func testCaptureActualRecordedWorks() throws {
        try captureWorks([("christmas", christmas)] + galleryGroups)
    }

    private func captureWorks(_ groups: [(String, [String])]) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        XCTAssertTrue(app.navigationBars["学习"].waitForExistence(timeout: 8))
        for (category, ids) in groups {
            let filter = app.buttons["workCategory-" + category]
            for _ in 0..<8 where !filter.isHittable { app.swipeDown() }
            filter.tap()
            for id in ids {
                let tile = app.buttons["work-" + id]
                for _ in 0..<4 where !tile.isHittable { app.swipeUp() }
                tile.tap()
                let recording = app.buttons["workRecording"]
                if !recording.isHittable { app.swipeUp() }
                recording.tap()
                let button = app.buttons["workReplayPlay"]
                XCTAssertTrue(button.waitForExistence(timeout: 8))
                button.tap()
                let finished = NSPredicate(format: "value == %@", "已倒完")
                expectation(for: finished, evaluatedWith: button)
                waitForExpectations(timeout: 100)
                let surface = app.descendants(matching: .any)["workReplaySurface"].firstMatch
                XCTAssertTrue(surface.exists)
                XCTAssertEqual(surface.frame.width, surface.frame.height, accuracy: 2)
                keep(surface.screenshot(), "Sway-work-" + id)
                app.navigationBars.buttons.firstMatch.tap()
                app.navigationBars.buttons.firstMatch.tap()
            }
        }
    }

    func testWreathStudyControls() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        app.buttons["work-wreath"].tap()
        let replay = app.buttons["workRecording"]
        if !replay.isHittable { app.swipeUp() }
        replay.tap()
        let toggle = app.switches["workReplayGuide"]
        let play = app.buttons["workReplayPlay"]
        XCTAssertTrue(play.waitForExistence(timeout: 8))
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.buttons["¼ 速"].tap()
        XCTAssertTrue(app.buttons["¼ 速"].isSelected)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        app.buttons["原速"].tap()
        play.tap()
        let cue = app.descendants(matching: .any)["workReplayCue"].firstMatch
        let halfway = NSPredicate(format: "label MATCHES %@", ".*第(1[6-9]|2[0-4])笔.*")
        expectation(for: halfway, evaluatedWith: cue)
        waitForExpectations(timeout: 35)
        play.tap()
        XCTAssertEqual(play.value as? String, "暂停")
        let paused = cue.label
        app.buttons["半速"].tap()
        XCTAssertEqual(cue.label, paused)
        XCTContext.runActivity(named: "WREATH_HALF_SPEED_CLIP") { _ in
            play.tap()
            Thread.sleep(forTimeInterval: 9)
            keep(app.screenshot(), "花环半速示范")
        }
        play.tap()
        XCTAssertNotEqual(paused, cue.label)
        app.buttons["原速"].tap()
        play.tap()
        expectation(for: NSPredicate(format: "value == %@", "已倒完"), evaluatedWith: play)
        waitForExpectations(timeout: 40)
        let surface = app.descendants(matching: .any)["workReplaySurface"].firstMatch
        keep(surface.screenshot(), "花环回放成品")
        play.tap()
        XCTAssertEqual(play.value as? String, "播放中")
    }

    func testFullWorkAndBerryDrill() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        app.buttons["work-wreath"].tap()
        let whole = app.buttons["workFullPractice"]
        XCTAssertTrue(whole.waitForExistence(timeout: 5))
        whole.tap()
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["学习"].exists, "跟练必须关闭学习页回到主界面")
        XCTAssertTrue(app.otherElements["heightFader"].isHittable)
        XCTAssertTrue(app.otherElements["flowSlider"].isHittable)
        let progress = app.staticTexts["recordedPracticeProgress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        XCTAssertEqual(progress.label, "第1笔 / 共43笔")
        keep(app.screenshot(), "主界面整杯跟练-冬青花环")
        app.buttons["recordedGuideReplay"].tap()
        XCTAssertTrue(app.buttons["workReplayPlay"].waitForExistence(timeout: 6))
        app.buttons["返回跟练"].tap()
        XCTAssertTrue(cup.waitForExistence(timeout: 6))
        XCTAssertEqual(progress.label, "第1笔 / 共43笔")
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "单项动作")).firstMatch.tap()
        keep(app.screenshot(), "手法练习-单项动作")
        let drill = app.buttons["drill-berries"]
        for _ in 0..<6 where !drill.isHittable { app.swipeUp() }
        drill.tap()
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["学习"].exists)
        XCTAssertTrue(progress.waitForExistence(timeout: 6))
        XCTAssertEqual(progress.label, "第1笔 / 共2笔")
        let volume = app.staticTexts["volume"]
        XCTAssertNotEqual(volume.label, "0 / 90 mL", "单项动作从原作前一笔的杯面开始")
        let f = cup.frame
        func berry(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            let radius = min(f.width, f.height) * 0.95 * 0.385
            return cup.coordinate(withNormalizedOffset: .init(dx: 0.5+x*radius/f.width, dy: 0.5+y*radius/f.height))
        }
        berry(0.494, -0.501).tap()
        expectation(for: NSPredicate(format: "label == %@", "第2笔 / 共2笔"), evaluatedWith: progress)
        waitForExpectations(timeout: 5)
        XCTAssertNotEqual(volume.label, "0 / 90 mL", "主界面杯面必须真实倒入牛奶")
        berry(0.497, -0.413).tap()
        expectation(for: NSPredicate(format: "label == %@", "跟练完成"), evaluatedWith: progress)
        waitForExpectations(timeout: 5)
        let notice = app.staticTexts["saveNotice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        let cupHandleBottom = cup.frame.midY + min(cup.frame.width, cup.frame.height) * 0.95 * 0.56
        XCTAssertGreaterThan(notice.frame.minY, cupHandleBottom, "跟练完成提示必须在杯柄下方，不能压在杯子上")
        keep(app.screenshot(), "主界面单项跟练-定点落珠完成")
        app.buttons["undo"].tap()
        XCTAssertEqual(progress.label, "第2笔 / 共2笔")
        app.buttons["practiceManual"].tap()
        berry(0.497, -0.413).press(forDuration: 0.55)
        XCTAssertTrue(app.buttons["practiceReview"].waitForExistence(timeout: 4))
        app.buttons["practiceReview"].tap()
        XCTAssertTrue(app.staticTexts["混合跟练"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["practiceReviewPath"].waitForExistence(timeout: 28))
        XCTAssertFalse(app.staticTexts["下一杯，先改这一点"].exists)
        keep(app.screenshot(), "52-Mixed-Drill")
        app.buttons["practiceReviewClose"].tap()
    }

    private func cupCoord(_ surface: XCUIElement, diskX: CGFloat, diskY: CGFloat, liftY: CGFloat = 0) -> XCUICoordinate {
        let f = surface.frame
        let scale: CGFloat = f.height >= f.width ? 0.95 : 0.92
        let r = min(f.width, f.height) * scale * 0.25866
        return surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + diskX * r / f.width,
                                                               dy: 0.5 + (diskY * r + liftY) / f.height))
    }

    func testFirReferenceCapture() throws {
        try captureWorks([("christmas", ["fir"])])
    }

    func testFirFirstSnowDot() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        let fir = app.buttons["work-fir"]
        for _ in 0..<4 where !fir.isHittable { app.swipeUp() }
        fir.tap()
        app.buttons["workFullPractice"].tap()
        let next = app.buttons["recordedGuideNext"]
        for _ in 1..<27 { next.tap() }
        let progress = app.staticTexts["recordedPracticeProgress"]
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        let f = cup.frame
        let radius = min(f.width, f.height) * 0.95 * 0.388 * (1 - 0.5 * pow(0.75, 1.6))
        func starPoint(_ x: CGFloat) -> XCUICoordinate {
            cup.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + x*radius/f.width, dy: 0.5))
        }
        let starTip = starPoint(0.78132)
        starTip.tap()
        starTip.tap()
        XCTAssertEqual(progress.label, "第27笔 / 共43笔", "在闭合星形的起终点连点不能完成一圈")
        starTip.press(forDuration: 0.1, thenDragTo: starPoint(0.46),
                      withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertEqual(progress.label, "第27笔 / 共43笔", "划过星形中间不能完成整圈")
        next.tap()
        keep(app.screenshot(), "star-shortcut-line")
        let snow = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + 0.3468*radius/f.width,
                                                                dy: 0.5 - 0.561*radius/f.height))
        keep(app.screenshot(), "snow-guide")
        snow.tap()
        XCTAssertEqual(progress.label, "第29笔 / 共43笔")
        keep(app.screenshot(), "snow-milk")
        let secondSnow = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + 0.204*radius/f.width,
                                                                       dy: 0.5 + 0.5508*radius/f.height))
        secondSnow.tap()
        XCTAssertEqual(progress.label, "第30笔 / 共43笔")
        for _ in 30..<43 { next.tap() }
        let ornament = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.5 - 0.3723*radius/f.width,
                                                                    dy: 0.5 + 0.37434*radius/f.height))
        ornament.press(forDuration: 0.35)
        XCTAssertEqual(progress.label, "跟练完成")
        // The handle on a served cup is at three o'clock, outside the circular bowl.
        let shot = app.screenshot()
        let center = CGPoint(x: f.midX + min(f.width, f.height)*0.95*0.49, y: f.midY)
        let scale = shot.image.scale
        let patch = CGRect(x: center.x*scale, y: center.y*scale, width: 3, height: 3)
        let handle = shot.image.cgImage!.cropping(to: patch)!
        var gray = UInt8(0)
        let ctx = CGContext(data: &gray, width: 1, height: 1, bitsPerComponent: 8,
                            bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        ctx.draw(handle, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertGreaterThan(gray, 150)
        app.buttons["undo"].tap()
        XCTAssertEqual(progress.label, "第43笔 / 共43笔")
    }

    func testFirTrunkTouchTrace() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        let fir = app.buttons["work-fir"]
        for _ in 0..<4 where !fir.isHittable { app.swipeUp() }
        fir.tap()
        app.buttons["workFullPractice"].tap()
        let replace = app.buttons["直接换新杯"]
        if replace.waitForExistence(timeout: 1) { replace.tap() }
        app.buttons["recordedGuideNext"].tap()
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        let f = cup.frame
        let r = min(f.width, f.height) * 0.95 * 0.388 * (1 - 0.5 * pow(0.75, 1.6))
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            cup.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + x*r/f.width, dy: 0.5 + y*r/f.height))
        }
        let route = app.screenshot()
        keep(route, "route")
        // Release during the taper while swiping away from the line, without a terminal hold.
        point(-0.724, 0.032).press(forDuration: 0.085, thenDragTo: point(0.31, 0.055),
                               withVelocity: XCUIGestureVelocity(rawValue: 280), thenHoldForDuration: 0)
        let landed = app.screenshot()
        keep(landed, "landed")
        // Measure only the body of the trunk, away from both guide rings and the tapered tip.
        let strip = CGRect(x: f.midX - 0.41*r, y: f.midY - 0.10*r, width: 0.49*r, height: 0.20*r)
        func profiles(_ shot: XCUIScreenshot, guide: Bool) -> [(width: CGFloat, center: CGFloat)?] {
            let scale = shot.image.size.width * shot.image.scale / f.width
            guard let cg = shot.image.cgImage?.cropping(to: strip.applying(.init(scaleX: scale, y: scale)).integral) else { return [] }
            let w = cg.width, h = cg.height
            var pixels = [UInt8](repeating: 0, count: w*h*4)
            guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return (0..<w).map { x in
                let rows = (0..<h).filter { y in
                    let i = 4*(y*w+x)
                    let r = pixels[i], g = pixels[i+1], b = pixels[i+2]
                    return guide ? r > 172 && g > 127 && b < 145 : r > 210 && g > 175 && b > 135
                }
                guard !rows.isEmpty else { return nil }
                return (CGFloat(rows.count)/scale, CGFloat(rows.reduce(0,+))/CGFloat(rows.count)/scale)
            }
        }
        let pairs = zip(profiles(route, guide: true), profiles(landed, guide: false)).compactMap { a,b -> (CGFloat, CGFloat)? in
            guard let a, let b, a.width < 1.8 else { return nil }
            return (b.width, abs(a.center - b.center))
        }
        XCTAssertGreaterThan(pairs.count, Int(strip.width))
        guard !pairs.isEmpty else { return }
        let count = CGFloat(pairs.count)
        XCTAssertGreaterThan(pairs.reduce(0) { $0 + $1.0 } / count, r * 0.027)
        // With a deliberately offset finger, the deposited trunk still follows the guide.
        XCTAssertLessThan(pairs.reduce(0) { $0 + $1.1 } / count, 1.5)
        let progress = app.staticTexts["recordedPracticeProgress"]
        XCTAssertEqual(progress.label, "第3笔 / 共43笔")
        point(0.495, -0.014).press(forDuration: 0.085, thenDragTo: point(0.346, -0.143),
                                    withVelocity: XCUIGestureVelocity(rawValue: 160), thenHoldForDuration: 0.04)
        app.buttons["recordedGuideExit"].tap()
        keep(app.screenshot(), "milk")
    }

    func testPinnedWholePracticeForCurrentWork() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        app.buttons["work-wreath"].tap()
        let cta = app.buttons["workFullPractice"]
        let progress = app.staticTexts["recordedPracticeProgress"]
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        let volume = app.staticTexts["volume"]
        XCTAssertTrue(cta.waitForExistence(timeout: 5))
        XCTAssertTrue(cta.isHittable, "不滚动详情也应能开始")
        let y = cta.frame.midY
        app.swipeUp()
        XCTAssertEqual(cta.frame.midY, y, accuracy: 3, "跟练按钮不随详情滚走")
        cta.coordinate(withNormalizedOffset: .init(dx: 0.08, dy: 0.50)).tap()
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["学习"].exists, "点整杯跟练应关闭学习页回到主界面")
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        XCTAssertEqual(progress.label, "第1笔 / 共43笔")
        XCTAssertEqual(app.staticTexts["recordedPracticeTitle"].label, "冬青丝带花环")
        XCTAssertTrue(app.otherElements["heightFader"].isHittable)
        XCTAssertTrue(app.otherElements["flowSlider"].isHittable)
        XCTAssertTrue(app.buttons["newCup"].isHittable)
        let banner = app.descendants(matching: .any)["recordedGuideBanner"].firstMatch
        XCTAssertTrue(banner.exists)
        let cupLiquidTop = cup.frame.midY - min(cup.frame.width, cup.frame.height) * 0.95 * 0.388
        XCTAssertLessThan(banner.frame.maxY, cupLiquidTop, "顶部提示栏不能遮挡杯口")

        // Pour on the real main-screen cup along stroke 1 and verify real milk enters the engine.
        let p0 = cupCoord(cup, diskX: -0, diskY: 0.3)
        let p1 = cupCoord(cup, diskX: -0.3, diskY: 0.02)
        p0.press(forDuration: 0.25, thenDragTo: p1, withVelocity: .slow, thenHoldForDuration: 0.20)
        expectation(for: NSPredicate(format: "label != %@", "0 / 90 mL"), evaluatedWith: volume)
        waitForExpectations(timeout: 6)
        let pouredVolume = volume.label
        app.buttons["recordedGuideExit"].tap()
        XCTAssertFalse(progress.exists)
        XCTAssertEqual(volume.label, pouredVolume, "退出跟练应保留当前杯面")

        // Open gallery again, swipe horizontally to 星夜驯鹿, confirm fresh cup, and land on main screen.
        app.buttons["tutorials"].tap()
        app.buttons["work-wreath"].tap()
        app.buttons["workHero"].swipeLeft()
        XCTAssertTrue(app.navigationBars["星夜驯鹿"].waitForExistence(timeout: 5))
        let hero = app.buttons["workHero"]
        let dots = app.descendants(matching: .any)["workPageDots"].firstMatch
        XCTAssertTrue(dots.exists)
        XCTAssertGreaterThanOrEqual(hero.frame.width, app.windows.firstMatch.frame.width - 2, "杯图容器应铺满屏幕左右宽度")
        XCTAssertGreaterThanOrEqual(dots.frame.minY, hero.frame.maxY + 8, "分页圆点应明显位于杯图下方，留足呼吸感")
        XCTAssertTrue(app.buttons["workRecording"].isHittable)
        XCTAssertTrue(app.buttons["workTechnique"].isHittable)
        keep(app.screenshot(), "星夜驯鹿-点击前")
        hero.tap()
        let closeZoom = app.buttons["完成"].firstMatch
        XCTAssertTrue(closeZoom.waitForExistence(timeout: 5))
        keep(app.screenshot(), "星夜驯鹿-点图放大")
        closeZoom.tap()
        cta.coordinate(withNormalizedOffset: .init(dx: 0.92, dy: 0.50)).tap()
        let replaceCup = app.buttons["直接换新杯"]
        XCTAssertTrue(replaceCup.waitForExistence(timeout: 5))
        replaceCup.tap()
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        XCTAssertEqual(progress.label, "第1笔 / 共34笔")
        XCTAssertEqual(app.staticTexts["recordedPracticeTitle"].label, "星夜驯鹿")
        XCTAssertEqual(volume.label, "0 / 90 mL")
        keep(app.screenshot(), "星夜驯鹿-主界面跟练")
        let s0 = cupCoord(cup, diskX: -0, diskY: 0.3)
        let s1 = cupCoord(cup, diskX: -0.16, diskY: -0.25)
        s0.press(forDuration: 0.25, thenDragTo: s1, withVelocity: .slow, thenHoldForDuration: 0.20)
        expectation(for: NSPredicate(format: "label != %@", "0 / 90 mL"), evaluatedWith: volume)
        waitForExpectations(timeout: 6)
        keep(app.screenshot(), "星夜驯鹿-主界面实倒后")
        app.buttons["recordedGuideNext"].tap()
        XCTAssertEqual(progress.label, "第2笔 / 共34笔")
        // Minimalist guided mode hides the tappable craftStrip, removes extra pill clutter, and keeps Left=Height / Right=Flow fixed.
        XCTAssertFalse(app.buttons["spreadMode"].exists, "跟练时应隐藏顶部模式条，避免误改扩散模式")
        XCTAssertFalse(app.buttons["recordedGuideLeftRole"].exists, "不应堆砌多余的左手切换胶囊")
        XCTAssertFalse(app.buttons["recordedGuideStylusLift"].exists, "不应堆砌多余的落点开关胶囊")
        XCTAssertFalse(app.buttons["recordedGuideAutoMode"].exists, "不应堆砌多余的控壶模式胶囊")
        let flowFader = app.otherElements["flowSlider"]
        let heightFader = app.otherElements["heightFader"]
        XCTAssertLessThan(heightFader.frame.midX, flowFader.frame.midX, "主界面应保持左壶高、右流量固定不变")
        keep(app.screenshot(), "极简跟练-第2笔待起笔")
        // Pour Stroke 2 along its authentic onset-skipped height/flow curve (1:1 zero-offset direct touch).
        let faceStart = cupCoord(cup, diskX: 0.027, diskY: -0.141)
        let faceMid = cupCoord(cup, diskX: 0.18, diskY: -0.34)
        let faceEnd = cupCoord(cup, diskX: 0.356, diskY: -0.523)
        faceStart.press(forDuration: 0.15, thenDragTo: faceMid, withVelocity: .slow, thenHoldForDuration: 0.15)
        let shotMid = app.screenshot()
        keep(shotMid, "极简跟练-第2笔中段消尾与浓淡")
        faceMid.press(forDuration: 0.12, thenDragTo: faceEnd, withVelocity: .slow, thenHoldForDuration: 0.15)
        // Advance to Stroke 3 (antler fork starting directly over Stroke 2's white foam) to verify dark-outlined guide legibility on white milk.
        if progress.label == "第2笔 / 共34笔" {
            app.buttons["recordedGuideNext"].tap()
        }
        XCTAssertEqual(progress.label, "第3笔 / 共34笔")
        let shotWhite = app.screenshot()
        keep(shotWhite, "极简跟练-白奶泡重叠提示清晰度")
        XCTAssertGreaterThan(brightFoamPixels(in: shotWhite.image), 120, "还原原录屏曲线后应拉出清晰且有浓淡过渡的奶泡")
        app.buttons["recordedGuidePrev"].tap()
        XCTAssertEqual(progress.label, "第2笔 / 共34笔")
        app.buttons["recordedGuideExit"].tap()
        XCTAssertFalse(progress.exists)
        XCTAssertTrue(app.buttons["spreadMode"].waitForExistence(timeout: 5), "退出跟练后应恢复顶部模式条")

        // Regression check for 松枝圣诞树 (Pour_fir): Stroke 1 fusion -> Stroke 2 upward vertical trunk MUST show clear creamy foam.
        app.buttons["tutorials"].tap()
        let firTile = app.buttons["work-fir"]
        for _ in 0..<4 where !firTile.isHittable { app.swipeUp() }
        firTile.tap()
        XCTAssertTrue(cta.waitForExistence(timeout: 5))
        cta.tap()
        let replace2 = app.buttons["直接换新杯"]
        if replace2.waitForExistence(timeout: 3) { replace2.tap() }
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertTrue(progress.waitForExistence(timeout: 8))
        XCTAssertEqual(progress.label, "第1笔 / 共43笔")
        XCTAssertTrue(app.staticTexts["recordedPracticeHint"].label.contains("顺时针"), "融合圆圈应明确提示旋转方向")
        keep(app.screenshot(), "圣诞树-第1笔开放方向指引")
        // This case checks the trunk. Holding still during fusion must leave its guide in place.
        cupCoord(cup, diskX: 0, diskY: 0.3).press(forDuration: 0.6)
        XCTAssertEqual(progress.label, "第1笔 / 共43笔")
        app.buttons["recordedGuideNext"].tap()
        keep(app.screenshot(), "圣诞树-第2笔竖杠待起笔")
        // Pull upward SLOWLY along the Christmas tree trunk to prove position-driven tracking never starves before the endpoint.
        let trunkBot = cupCoord(cup, diskX: -0.71, diskY: 0)
        let trunkTop = cupCoord(cup, diskX: 0.48, diskY: 0)
        trunkBot.press(forDuration: 0.12, thenDragTo: trunkTop, withVelocity: .slow, thenHoldForDuration: 0.12)
        expectation(for: NSPredicate(format: "label == %@", "第3笔 / 共43笔"), evaluatedWith: progress)
        waitForExpectations(timeout: 6)
        let firShot = app.screenshot()
        keep(firShot, "圣诞树-第2笔往上竖杠实倒显白")
        XCTAssertGreaterThan(brightFoamPixels(in: firShot.image), 450, "圣诞树第2笔往上竖杠必须立刻拉出清晰且自然收尖的奶泡")
        app.buttons["recordedGuideExit"].tap()

        // Verify classic course phase selection: tapping 横摆退壶 inside 横摆退壶 enters Phase 2 directly (not 高位融合).
        app.buttons["tutorials"].tap()
        app.buttons["atlasPracticeTab"].tap()
        let leafCourse = app.buttons["motion-leaf"]
        XCTAssertTrue(leafCourse.waitForExistence(timeout: 5))
        leafCourse.tap()
        let phase1 = app.buttons["motionPhase-1"]
        for _ in 0..<4 where !phase1.isHittable { app.swipeUp() }
        XCTAssertTrue(phase1.waitForExistence(timeout: 5))
        phase1.tap()
        let startMotion = app.buttons["motionStart"]
        for _ in 0..<4 where !startMotion.isHittable { app.swipeUp() }
        XCTAssertTrue(startMotion.label.contains("横摆退壶"), "选中横摆退壶后按钮应明确提示直接练该阶段")
        startMotion.tap()
        let replace3 = app.buttons["直接换新杯"]
        if replace3.waitForExistence(timeout: 3) { replace3.tap() }
        let hint = app.staticTexts["recordedPracticeHint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 8))
        XCTAssertTrue(hint.label.contains("横摆退壶"))
        XCTAssertEqual(progress.label, "第2笔 / 共2笔")
        keep(app.screenshot(), "经典课程-直跳横摆退壶")
        app.buttons["recordedGuideExit"].tap()
    }

    private func brightFoamPixels(in image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let cx = Double(w) * 0.5, cy = Double(h) * 0.5
        let maxR = Double(min(w, h)) * 0.22 // Strictly inside the espresso liquid disk, excluding porcelain rim.
        let maxR2 = maxR * maxR
        var count = 0
        for y in Int(cy - maxR)..<Int(cy + maxR) {
            let dy = Double(y) - cy
            for x in Int(cx - maxR)..<Int(cx + maxR) {
                let dx = Double(x) - cx
                if dx * dx + dy * dy > maxR2 { continue }
                let i = (y * w + x) * 4
                let r = Int(buf[i]), g = Int(buf[i+1]), b = Int(buf[i+2])
                if r > 215 && g > 205 && b > 185 { count += 1 }
            }
        }
        return count
    }

    func testWholePracticeForOffscreenWork() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        let tile = app.buttons["work-camellia"]
        for _ in 0..<9 where !tile.isHittable { app.swipeUp() }
        tile.tap()
        let cta = app.buttons["workFullPractice"]
        XCTAssertTrue(cta.isHittable)
        cta.tap()
        let cup = app.descendants(matching: .any)["cupSurface"].firstMatch
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["学习"].exists)
        let progress = app.staticTexts["recordedPracticeProgress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        XCTAssertEqual(progress.label, "第1笔 / 共67笔")
        XCTAssertEqual(app.staticTexts["recordedPracticeTitle"].label, "重瓣山茶")
        XCTAssertTrue(app.otherElements["heightFader"].isHittable)
        XCTAssertTrue(app.otherElements["flowSlider"].isHittable)
    }

    func testLookStudyRehearse() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["tutorials"].tap()
        XCTAssertTrue(app.buttons["work-wreath"].waitForExistence(timeout: 8))
        keep(app.screenshot(), "Learning-home")
        app.buttons["atlasPracticeTab"].tap()
        XCTAssertTrue(app.buttons["motion-heart"].waitForExistence(timeout: 8))
        keep(app.screenshot(), "手法练习-经典课程列表")
        app.buttons["atlasReferenceTab"].tap()
        let tulip = app.buttons["work-wreath"]
        for _ in 0..<4 where !tulip.isHittable { app.swipeUp() }
        tulip.tap()
        let photo = app.buttons["workHero"]
        photo.tap()
        XCTAssertTrue(app.buttons["完成"].waitForExistence(timeout: 5))
        app.buttons["完成"].firstMatch.tap()
        let technique = app.buttons["workTechnique"]
        if !technique.isHittable { app.swipeUp() }
        technique.tap()
        let phase = app.buttons["motionPhase-2"]
        for _ in 0..<4 where !phase.isHittable { app.swipeUp() }
        phase.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "白桥")).firstMatch.exists)
        XCTAssertEqual(app.buttons["motionToggle"].value as? String, "已暂停")
        keep(app.screenshot(), "Learning-phase")
        let start = app.buttons["motionStart"]
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["recordedPracticeHint"].firstMatch.waitForExistence(timeout: 8))
        keep(app.screenshot(), "Learning-practice")
    }
}
