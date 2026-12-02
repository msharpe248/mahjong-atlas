import UIKit
import XCTest

/// Takes the screenshots for the App Store product page.
///
/// Skipped in ordinary test runs. `tools/store-screenshots.sh` runs it on an iPhone and an iPad
/// simulator of the sizes Apple asks for, with `STORE_SCREENSHOTS=1`, and collects the pictures.
/// An iPad is photographed on its side, a phone upright.
final class StoreScreenshots: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SCREENSHOTS"] == "1",
                          "Store screenshots are taken only by tools/store-screenshots.sh")
        continueAfterFailure = true
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
    }

    @MainActor
    func testTakeStoreScreenshots() {
        // 1. The start screen.
        var app = launch()
        XCTAssertTrue(app.staticTexts["Mahjong Atlas"].waitForExistence(timeout: 15))
        shoot("01-home")
        app.terminate()

        // 2, 3 and 4. A game under way, one of the closest hands laid out with the player's
        // tiles, and the hint.
        app = play("chinese", seed: 33, until: 44)
        shoot("02-table")
        let chip = app.buttons.matching(identifier: "sheet-hand-chip").firstMatch
        if chip.waitForExistence(timeout: 5) {
            chip.tap()
            if app.staticTexts["sheet-hand-away"].waitForExistence(timeout: 5) {
                sleep(1)
                shoot("03-closest-hand")
                app.buttons["sheet-hand-close"].tap()
                sleep(1)
            }
        }
        if app.buttons["Hint"].firstMatch.isHittable {
            app.buttons["Hint"].firstMatch.tap()
            sleep(1)
            shoot("04-hint")
        }
        app.terminate()

        // 5. A hand won, with every point listed.
        app = finish("hongKong", seed: 7)
        shoot("05-result")
        app.terminate()

        // 6. Riichi: discards in front of each player, and the dora.
        app = play("riichi", seed: 5, until: 32)
        shoot("06-riichi")
        app.terminate()

        // 7. British: every hand scored.
        app = finish("british", seed: 4)
        shoot("07-british-result")
        app.terminate()

        // 8. The scoring tables.
        app = launch("--sheet", "reference")
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 15))
        sleep(1)
        shoot("08-winning-hands")
        app.terminate()

        // 9. Choosing the rules.
        app = launch("--sheet", "newGame")
        sleep(3)
        shoot("09-new-game")
        app.terminate()

        // 10. The tile guide.
        app = launch("--sheet", "tiles")
        sleep(3)
        shoot("10-tile-guide")
        app.terminate()
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["--mute"]
        app.launch()
        return app
    }

    /// Lets the coach play until `until` tiles have been thrown and it is the player's turn.
    @MainActor
    private func play(_ rules: String, seed: Int, until: Int) -> XCUIApplication {
        let app = launch("--demo", rules, "--seed", "\(seed)", "--autoplay", "--fast", "--pause-at", "\(until)")
        let tiles = app.descendants(matching: .any).matching(identifier: "hand-tile")
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 15))
        // Play stops by itself; wait until the table has been still for a moment.
        let turn = app.staticTexts["Your turn"]
        var still = 0
        for _ in 0..<90 where still < 3 {
            sleep(1)
            still = turn.exists && !app.buttons["Next Hand"].exists ? still + 1 : 0
        }
        XCTAssertFalse(app.buttons["Next Hand"].exists, "\(rules) seed \(seed) ended before \(until) discards; choose another seed")
        return app
    }

    /// Lets the coach play a whole hand, and waits for the result.
    @MainActor
    private func finish(_ rules: String, seed: Int) -> XCUIApplication {
        let app = launch("--demo", rules, "--seed", "\(seed)", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150))
        sleep(1)
        return app
    }

    @MainActor
    private func shoot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
