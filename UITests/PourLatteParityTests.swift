import XCTest

final class PourLatteParityTests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func capture(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testFullPourLatteParityFeaturesAndThemes() {
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }

        let cup = app.otherElements["cupSurface"]
        XCTAssertTrue(cup.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["dirMode"].exists)
        XCTAssertTrue(app.buttons["spreadMode"].exists)
        XCTAssertTrue(app.buttons["craftTool"].exists)
        XCTAssertTrue(app.buttons["lookMenu"].exists)
        let headerIDs = ["tutorials", "lookMenu", "shelf", "cleanMode", "wristControls", "controls"]
        for index in headerIDs.indices {
            let button = app.buttons[headerIDs[index]]
            XCTAssertTrue(button.isHittable)
            XCTAssertEqual(button.frame.width, 36, accuracy: 0.5)
            XCTAssertEqual(button.frame.height, 36, accuracy: 0.5)
            if index > 0 {
                XCTAssertEqual(button.frame.minX - app.buttons[headerIDs[index - 1]].frame.maxX, 7, accuracy: 0.5)
            }
        }
        capture("01-home-dark-clean")

        // 1. Pour a quick heart base on default dark porcelain coffee cup
        let center = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.54, dy: 0.50))
        let cut = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.34, dy: 0.50))
        center.press(forDuration: 0.9, thenDragTo: cut)

        // 2. Open 9-tool craft menu -> select Chocolate Sauce -> draw & feather with Etch
        app.buttons["craftTool"].tap()
        XCTAssertTrue(app.buttons["巧克力酱"].waitForExistence(timeout: 4))
        capture("02-craft-tool-menu")
        app.buttons["巧克力酱"].tap()
        XCTAssertTrue(app.staticTexts["headerMode"].label.contains("巧克力酱"))
        let sA = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.44))
        let sB = cup.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.56))
        sA.press(forDuration: 0.15, thenDragTo: sB)

        // 3. Test interactive replay + Show Take's Path trajectory overlay
        let replay = app.buttons["replayCup"]
        XCTAssertTrue(replay.isEnabled)
        replay.tap()
        let pathBtn = app.buttons["replayPathToggle"]
        XCTAssertTrue(pathBtn.waitForExistence(timeout: 4))
        pathBtn.tap()
        sleep(1)
        capture("03-replay-with-path")
        app.buttons["replayCup"].tap() // stop replay

        // 4. Open Settings -> inspect all PourLatte parity controls -> switch to Light theme + Matcha + Matte Black + Jug marker
        app.buttons["controls"].tap()
        XCTAssertTrue(app.navigationBars["设置与说明"].waitForExistence(timeout: 5))
        capture("04-settings-look-pouring")

        // Switch Theme to Light (浅色), Jug marker (奶壶嘴), Jug side left (左侧)
        if app.buttons["浅色"].exists { app.buttons["浅色"].tap() }
        if app.buttons["奶壶嘴"].exists { app.buttons["奶壶嘴"].tap() }
        if app.buttons["jugSide-0"].exists { app.buttons["jugSide-0"].tap() }

        // Switch Drink to Matcha via Look Menu on canvas after closing settings (and verify cup style & infinite fill)
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["lookMenu"].waitForExistence(timeout: 4))
        app.buttons["lookMenu"].tap()
        XCTAssertTrue(app.buttons["lookDone"].waitForExistence(timeout: 4))
        let keptVolume = app.staticTexts["volume"].label
        app.buttons["lookDrink-1"].tap()
        XCTAssertEqual(app.buttons["lookDrink-1"].value as? String, "已选")
        XCTAssertTrue(app.buttons["lookRoast-0"].exists)
        XCTAssertFalse(app.buttons["lookRoast-0"].isEnabled, "非咖啡保留烘焙行但禁止切换")
        app.buttons["lookCup-1"].tap()
        XCTAssertEqual(app.buttons["lookCup-1"].value as? String, "已选")
        app.buttons["lookTheme-1"].tap()
        XCTAssertEqual(app.buttons["lookTheme-1"].value as? String, "已选")
        XCTAssertEqual(app.staticTexts["volume"].label, keptVolume)
        capture("04b-light-matcha-black-cup-panel")
        app.buttons["lookDone"].tap()
        // Switch back to Pour tool so the brushed-steel Jug Spout marker renders cleanly in Light Mode!
        app.buttons["craftTool"].tap()
        if app.buttons["倒奶"].waitForExistence(timeout: 3) { app.buttons["倒奶"].tap() }
        sleep(1)
        capture("05-light-theme-matcha-jug")

        // 5. Save cup & inspect Shelf MP4 export + Backup menu
        app.buttons["saveCup"].tap()
        XCTAssertTrue(app.staticTexts["saveNotice"].waitForExistence(timeout: 6))
        app.buttons["shelf"].tap()
        XCTAssertTrue(app.navigationBars["作品架"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["shelfBackupMenu"].exists)
        let firstCup = app.buttons["查看拉花作品"].firstMatch
        XCTAssertTrue(firstCup.waitForExistence(timeout: 5))
        firstCup.tap()
        XCTAssertTrue(app.buttons["导出高清视频 (MP4)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["导出拉花动图 (GIF)"].exists)
        capture("06-shelf-mp4-detail")

        // Restore clean defaults (Dark theme + Coffee + Porcelain + Pointer + Right side) so subsequent tests start fresh
        app.navigationBars["我的拉花"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["作品架"].waitForExistence(timeout: 4))
        app.buttons["完成"].tap()
        app.buttons["controls"].tap()
        if app.buttons["深色"].waitForExistence(timeout: 4) { app.buttons["深色"].tap() }
        if app.buttons["极简准星"].exists { app.buttons["极简准星"].tap() }
        if app.buttons["jugSide-2"].exists { app.buttons["jugSide-2"].tap() }
        app.buttons["完成"].tap()
        app.buttons["lookMenu"].tap()
        XCTAssertTrue(app.buttons["lookRestoreClassic"].waitForExistence(timeout: 4))
        app.buttons["lookTheme-2"].tap()
        XCTAssertEqual(app.buttons["lookTheme-2"].value as? String, "已选")
        capture("07-system-theme-panel")
        app.buttons["lookRestoreClassic"].tap()
        for id in ["lookDrink-0", "lookRoast-1", "lookCup-0", "lookTheme-0"] {
            XCTAssertEqual(app.buttons[id].value as? String, "已选")
        }
        capture("08-classic-restored-panel")
        app.buttons["lookDone"].tap()
        XCTAssertTrue(app.buttons["craftTool"].waitForExistence(timeout: 3))
        capture("09-classic-restored-home")
    }
}
