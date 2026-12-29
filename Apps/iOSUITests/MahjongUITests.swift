import UIKit
import XCTest

/// Drives the real app on a simulator or device: touch controls, the main screens, and both
/// orientations. Screenshots are attached to the test report.
///
/// The tests rely on the app's launch options (`--demo`, `--seed`, `--autoplay`, `--fast`), which
/// deal a known hand so the results are repeatable.
final class MahjongUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A test that turns the device and then fails stops where it failed, and would leave the
    /// device on its side for every test after it.
    @MainActor
    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Touch controls

    @MainActor
    func testTappingRaisesAndLowersATile() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let tile = tiles.element(boundBy: 0)
        tile.tap()
        XCTAssertTrue(tile.isSelected, "The first tap should raise the tile")
        XCTAssertTrue(app.buttons["Discard"].isEnabled)
        sleep(1)
        tile.tap()
        XCTAssertFalse(tile.isSelected, "A second tap should lower it again")
        XCTAssertFalse(app.buttons["Discard"].isEnabled)
        XCTAssertEqual(tiles.count, 14, "Tapping twice must not discard")
    }

    @MainActor
    func testDoubleTappingARaisedTileDiscardsIt() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let tile = tiles.element(boundBy: 0)
        // Double-tapping a tile that is down only raises it.
        tile.doubleTap()
        sleep(1)
        XCTAssertEqual(tiles.count, 14)
        XCTAssertTrue(tile.isSelected, "A double tap on a lowered tile should leave it raised")
        // Double-tapping it now that it is raised throws it.
        tile.doubleTap()
        waitForCount(tiles, 13)
    }

    @MainActor
    func testDiscardButtonDiscardsTheSelectedTile() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        XCTAssertFalse(app.buttons["Discard"].isEnabled, "Nothing is selected yet")
        tiles.element(boundBy: 4).tap()
        app.buttons["Discard"].tap()
        waitForCount(tiles, 13)
    }

    @MainActor
    func testDraggingATileOntoTheDiscardsDiscardsIt() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let tile = tiles.element(boundBy: 2)
        let name = tile.label
        let pile = discardArea(app)
        XCTAssertTrue(pile.waitForExistence(timeout: 5), "The discard area should be on the table")
        let from = tile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = pile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
        waitForCount(tiles, 13)
        let thrown = pile.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(thrown.waitForExistence(timeout: 5), "The \(name) should be lying in the discards")
        attach(app, "after-drag-to-pile")
    }

    @MainActor
    func testSwipingATileTowardsTheDiscardsDiscardsIt() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        // A quick flick that lets go well short of the middle of the pile.
        let start = tiles.element(boundBy: 3).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -110)), withVelocity: .fast, thenHoldForDuration: 0)
        waitForCount(tiles, 13)
    }

    @MainActor
    func testASmallNudgeDoesNotDiscard() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let start = tiles.element(boundBy: 3).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -30)), withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(1)
        XCTAssertEqual(tiles.count, 14, "Lifting a tile slightly and letting go must not throw it away")
    }

    @MainActor
    func testDraggingATileSidewaysMovesIt() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let before = labels(tiles)
        let first = tiles.element(boundBy: 0)
        let width = first.frame.width
        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: width * 2.05, dy: 0)))

        let moved = expectation(for: NSPredicate { _, _ in
            let now = self.labels(tiles)
            return now.count == 14 && now[0] == before[1] && now[1] == before[2] && now[2] == before[0]
        }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
        XCTAssertEqual(labels(tiles).sorted(), before.sorted(), "Rearranging must not change the tiles held")
    }

    @MainActor
    func testATileHeldOverTheHandLandsInTheGapThatOpened() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)

        let before = labels(tiles)
        let first = tiles.element(boundBy: 0)
        // The tiles are still arriving from the deal for a moment: wait until they are at rest.
        var last = CGRect.null
        for _ in 0..<20 where first.frame != last || last.width < 20 {
            last = first.frame
            usleep(400_000)
        }
        // From one tile to the next, measured between the tiles themselves.
        let pitch = tiles.element(boundBy: 1).frame.midX - first.frame.midX
        XCTAssertGreaterThan(pitch, 20, "The tiles should be side by side")
        // Carried three places along and held there: the three tiles passed over stand aside,
        // and letting go puts the tile in the gap they leave, not a place to either side.
        let start = first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: pitch * 3.1, dy: 4)), withVelocity: .slow, thenHoldForDuration: 3)

        let moved = expectation(for: NSPredicate { _, _ in
            let now = self.labels(tiles)
            return now.count == 14 && Array(now[0...3]) == [before[1], before[2], before[3], before[0]]
        }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
        XCTAssertEqual(Array(labels(tiles)[4...]), Array(before[4...]), "The tiles beyond the gap stay where they were")
        attach(app, "hand-after-carrying")
    }

    @MainActor
    func testHintPointsAtATile() {
        let app = launch("--demo", "chinese", "--seed", "7")
        waitForCount(handTiles(app), 14)
        app.buttons["Hint"].tap()
        let hint = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Discard'")).firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "The hint should suggest a discard")
        attach(app, "hint")
    }

    @MainActor
    func testOpeningTheMenuDoesNotBringUpTheKeyboard() {
        let app = launch("--demo", "chinese", "--seed", "7")
        waitForCount(handTiles(app), 14)
        XCTAssertEqual(app.keyboards.count, 0)
        app.buttons["Menu"].tap()
        XCTAssertTrue(app.buttons["Leave Table"].waitForExistence(timeout: 5), "The menu should open")
        sleep(1)
        attach(app, "menu-open")
        XCTAssertEqual(app.keyboards.count, 0, "Opening the menu must not show the keyboard")
        // Close the menu without choosing anything, and check again once it has gone.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        sleep(1)
        XCTAssertEqual(app.keyboards.count, 0, "Closing the menu must not show the keyboard")
        XCTAssertEqual(handTiles(app).count, 14)
    }

    @MainActor
    func testLetterShortcutsWorkFromAHardwareKeyboard() {
        let app = launch("--demo", "chinese", "--seed", "7")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)
        app.typeKey("h", modifierFlags: [])
        let hint = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Discard'")).firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "H should ask for a hint")
        XCTAssertEqual((0..<14).filter { tiles.element(boundBy: $0).isSelected }.count, 1, "The hint should raise one tile")
        XCTAssertEqual(app.keyboards.count, 0)
    }

    /// Settings has a voice for each of the four players, under a switch for spoken calls.
    /// (That the switch starts on, and who starts with which voice, is checked in `SoundTests`:
    /// here an earlier run may have left the simulator's settings changed.)
    @MainActor
    func testSettingsOfferAVoiceForEachPlayer() {
        let app = launch("--sheet", "settings")
        let spoken = app.switches["Spoken calls"]
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 10), "Settings should open")
        let voice = { (player: Int) in app.descendants(matching: .any).matching(identifier: "voice-\(player)").firstMatch }
        // Scroll a little at a time, without a flick: the section is near the end of Settings,
        // and a flick carries the switch up under the title bar, where a tap lands on Done.
        let nudge = {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        for _ in 0..<40 where !(spoken.exists && voice(3).exists && voice(3).isHittable) { nudge() }
        XCTAssertTrue(spoken.exists, "Settings should have a switch for spoken calls")
        XCTAssertGreaterThan(spoken.frame.minY, app.buttons["Done"].frame.maxY, "The switch should be clear of the title bar")
        // The switch itself is at the right-hand end of its row, which on an iPad is a long way
        // from the middle.
        let flip = { spoken.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap() }
        if (spoken.value as? String) != "1" { flip() }
        XCTAssertEqual(spoken.value as? String, "1")
        for _ in 0..<10 where !(voice(3).exists && voice(3).isHittable) { nudge() }
        attach(app, "settings-voices")
        for player in 0..<4 { XCTAssertTrue(voice(player).exists, "Player \(player) should have a voice to choose") }
        // Switched off, there is nothing to choose.
        flip()
        XCTAssertEqual(spoken.value as? String, "0")
        XCTAssertFalse(voice(0).waitForExistence(timeout: 2), "With spoken calls off the voices are put away")
        attach(app, "settings-voices-off")
        // And on again, as it was found.
        flip()
        XCTAssertEqual(spoken.value as? String, "1")
        XCTAssertTrue(voice(3).waitForExistence(timeout: 2))
    }

    @MainActor
    func testSettingsEndWithTheCopyrightNotice() {
        let app = launch("--sheet", "settings")
        XCTAssertTrue(app.staticTexts["Sound effects"].waitForExistence(timeout: 10) || app.switches.firstMatch.waitForExistence(timeout: 5))
        // The About section is the last thing in Settings: scroll until it has been built.
        let notice = app.staticTexts["copyright"]
        for _ in 0..<15 where !notice.exists { app.swipeUp() }
        XCTAssertTrue(notice.exists, "The About section at the end of Settings should carry the copyright")
        XCTAssertEqual(notice.label, "Copyright © 2026 Michael Sharpe")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Version 1'")).firstMatch.exists, "and the version")
        attach(app, "settings-about")
    }

    @MainActor
    func testAHongKongHandPlaysThroughToAResultInFaan() {
        // The coach plays the human's seat, quickly, so the hand runs to its end on its own.
        let app = launch("--demo", "hongKong", "--seed", "14", "--autoplay", "--fast")
        let next = app.buttons["Next Hand"]
        XCTAssertTrue(next.waitForExistence(timeout: 90), "The hand should finish and show its result")
        let wall = app.staticTexts["Wall game"].exists
        let faan = app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' faan '")).firstMatch.exists
        XCTAssertTrue(wall || faan, "A won hand is described in faan")
        attach(app, "hong-kong-result")
        // The match so far, hand by hand, and from there the breakdown of the hand.
        app.buttons["Hands"].tap()
        XCTAssertTrue(app.navigationBars["Hands"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'This match — Hong Kong'")).firstMatch.waitForExistence(timeout: 5))
        attach(app, "hong-kong-hands")
        app.buttons["hand-1"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5), "Choosing a hand should open its breakdown")
        attach(app, "hong-kong-breakdown")
    }

    // MARK: - Vietnamese

    @MainActor
    func testVietnameseJokersAreSetAsideBeforePlayAndOnATurn() {
        // This deal gives the player, as dealer, three jokers.
        let app = launch("--demo", "vietnamese", "--seed", "14")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)
        let prompt = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Before play'")).firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 5), "Before play the player is asked about the jokers dealt")
        let aside = app.buttons["set-aside"]
        XCTAssertEqual(aside.label, "Keep")
        let jokers = tiles.matching(NSPredicate(format: "label CONTAINS 'Joker'"))
        XCTAssertEqual(jokers.count, 3)
        attach(app, "vietnamese-before-play")
        // Only a joker can be raised here.
        let plain = tiles.matching(NSPredicate(format: "NOT (label CONTAINS 'Joker')")).firstMatch
        plain.tap()
        XCTAssertFalse(plain.isSelected, "An ordinary tile is not something to set aside")
        jokers.element(boundBy: 0).tap()
        jokers.element(boundBy: 1).tap()
        XCTAssertEqual(aside.label, "Set Aside 2")
        attach(app, "vietnamese-before-play-raised")
        aside.tap()
        // Two replacements came, and the player is asked again about the joker still held.
        waitForCount(tiles, 14)
        XCTAssertTrue(app.buttons["Keep"].waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(jokers.count, 2)
        attach(app, "vietnamese-two-aside")
        app.buttons["Keep"].tap()
        // Play begins with the dealer. A joker still held can be set aside now too.
        XCTAssertTrue(app.buttons["Discard"].waitForExistence(timeout: 5))
        XCTAssertEqual(aside.label, "Set Aside")
        XCTAssertFalse(aside.isEnabled, "Set Aside waits for a joker to be raised")
        let before = jokers.count
        XCTAssertGreaterThanOrEqual(before, 1)
        jokers.element(boundBy: 0).tap()
        XCTAssertTrue(aside.isEnabled)
        attach(app, "vietnamese-turn-raised")
        aside.tap()
        waitForCount(tiles, 14)
        attach(app, "vietnamese-turn-aside")
        XCTAssertTrue(app.buttons["Discard"].exists)
    }

    @MainActor
    func testNewGameOffersTheVietnameseChoices() {
        let app = launch("--sheet", "newGame", "--rules", "vietnamese", "--jokers", "3")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        attach(app, "vietnamese-new-game")
        // The sets of jokers, and with more than one the Honor Joker; then what the extras pay.
        for label in ["Jokers", "Honor Joker", "Each phán above a mủn", "Bonus for each mủn", "Bonus for each kong"] {
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            for _ in 0..<6 where !row.exists { app.swipeUp() }
            XCTAssertTrue(row.exists, "New Game should offer \(label)")
        }
        attach(app, "vietnamese-new-game-2")
        for _ in 0..<4 where !app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Robbing a bounce'")).firstMatch.exists { app.swipeUp() }
        attach(app, "vietnamese-new-game-3")
        XCTAssertTrue(app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Robbing a bounce'")).firstMatch.exists, "and the rules played by agreement")
    }

    @MainActor
    func testAVietnameseHandPlaysThroughToAResultInPhanAndMun() {
        let app = launch("--demo", "vietnamese", "--seed", "14", "--autoplay", "--fast")
        let next = app.buttons["Next Hand"]
        XCTAssertTrue(next.waitForExistence(timeout: 120), "The hand should finish and show its result")
        let wall = app.staticTexts["Wall game"].exists
        let value = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'mủn' OR label CONTAINS 'phán'")).firstMatch.exists
        XCTAssertTrue(wall || value, "A won hand is described in phán and mủn")
        attach(app, "vietnamese-result")
        app.buttons["Breakdown"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5), "Breakdown should open the hand just finished")
        attach(app, "vietnamese-breakdown")
        let paid = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'How it was paid'")).firstMatch
        for i in 0..<12 where !paid.exists {
            app.swipeUp()
            attach(app, "vietnamese-breakdown-\(i + 2)")
        }
        XCTAssertTrue(paid.exists, "The breakdown should end with how the hand was paid")
    }

    @MainActor
    func testTheBreakdownShowsEveryPlayersHandAndEveryPayment() {
        let app = launch("--demo", "british", "--seed", "4", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "breakdown-result-card")
        // On its side as well, every button on the card keeps its whole label and can be pressed.
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        attach(app, "breakdown-result-card-landscape")
        for name in ["View Table", "Breakdown", "Hands", "Next Hand"] {
            XCTAssertTrue(app.buttons[name].isHittable, "\(name) should be on the result card with the device on its side")
        }
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        app.buttons["Breakdown"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5), "Breakdown should open the hand just finished")
        attach(app, "breakdown-british-1")
        // Four players, each with their tiles, and then the payments at the end.
        let paid = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'How it was paid'")).firstMatch
        for i in 0..<12 where !paid.exists {
            app.swipeUp()
            attach(app, "breakdown-british-\(i + 2)")
        }
        XCTAssertTrue(paid.exists, "The breakdown should end with how the hand was paid")
        app.swipeUp()
        attach(app, "breakdown-british-paid")
    }

    @MainActor
    func testTheBreakdownCountsTheFinishedPartsOfAHandThatDidNotGoOut() {
        let app = launch("--demo", "chinese", "--seed", "3", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        app.buttons["Breakdown"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5), "Breakdown should open the hand just finished")
        attach(app, "held-chinese-1")
        // Somebody who did not go out held flowers or a finished set that counts: the count is
        // under their tiles, marked as not scored, with its total.
        let total = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Partial count'")).firstMatch
        let paid = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'How it was paid'")).firstMatch
        var found = total.exists
        for i in 0..<12 where !paid.exists {
            app.swipeUp()
            found = found || total.exists
            attach(app, "held-chinese-\(i + 2)")
        }
        XCTAssertTrue(found, "A hand that did not go out should show what its finished parts counted for")
        XCTAssertTrue(paid.exists, "The breakdown should still end with how the hand was paid")
    }

    @MainActor
    func testAFinishedHandCanBeReviewedStepByStep() {
        let app = launch("--demo", "chinese", "--seed", "3", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        app.buttons["Breakdown"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5), "Breakdown should open the hand just finished")
        let review = app.buttons["review-play"]
        XCTAssertTrue(review.waitForExistence(timeout: 5), "A hand played in this version can be reviewed")
        review.tap()
        XCTAssertTrue(app.navigationBars["Hand 1: the play"].waitForExistence(timeout: 5), "Review the play should open")

        // It opens on the deal, with all four players and what each is closest to.
        let step = app.staticTexts["review-step"]
        let text = app.staticTexts["review-text"]
        XCTAssertTrue(step.waitForExistence(timeout: 5))
        XCTAssertEqual(step.label, "The deal")
        XCTAssertFalse(app.buttons["review-back"].isEnabled, "There is nothing before the deal")
        attach(app, "review-1-deal")

        // One step on is the first discard.
        app.buttons["review-forward"].tap()
        XCTAssertTrue(step.label.hasPrefix("Step 1 of "), "Forward should move one step, not \(step.label)")
        XCTAssertTrue(text.label.contains("discarded"), "The first step is a discard: \(text.label)")
        attach(app, "review-2-first-step")

        // The last step is the end of the hand, and says who went out.
        app.buttons["review-last"].tap()
        XCTAssertTrue(text.label.contains("went out"), "The last step should say how the hand ended: \(text.label)")
        XCTAssertFalse(app.buttons["review-forward"].isEnabled, "There is nothing after the end")
        attach(app, "review-3-end")
        app.swipeUp()
        attach(app, "review-4-end-lower")
        for s in 0..<4 {
            XCTAssertTrue(app.descendants(matching: .any)["review-player-\(s)"].exists, "Player \(s) should be on the page")
        }

        // Back one, and back to the start.
        app.buttons["review-back"].tap()
        XCTAssertFalse(text.label.contains("went out"))
        app.buttons["review-first"].tap()
        XCTAssertEqual(step.label, "The deal")

        // The breakdown is still there behind it, and says how near the other hands were.
        // The closed iPhone Duo puts the back button in the column beside the screen, outside
        // the bar that carries the title.
        let inBar = app.navigationBars["Hand 1: the play"].buttons.firstMatch
        (inBar.exists ? inBar : app.buttons["BackButton"].firstMatch).tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5))
        let near = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'from a complete hand'")).firstMatch
        let paid = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'How it was paid'")).firstMatch
        var found = near.exists
        for _ in 0..<12 where !paid.exists && !found {
            app.swipeUp()
            found = near.exists
        }
        XCTAssertTrue(found, "A hand that did not go out should say how far it was from complete")
        attach(app, "review-5-near")
    }

    /// Going over a hand is easiest with all four players in sight at once. An iPad has the
    /// room, upright or on its side, and its sheet grows to show them. An iPhone on its side
    /// has not the height, but sets the players two by two to show as much as it can.
    @MainActor
    func testTheReviewShowsAllFourPlayersAtOnceWhereThereIsRoom() {
        let app = launch("--demo", "chinese", "--seed", "3", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        app.buttons["Breakdown"].tap()
        let review = app.buttons["review-play"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        review.tap()
        XCTAssertTrue(app.navigationBars["Hand 1: the play"].waitForExistence(timeout: 5))
        // The end of the hand has the most on the page: every discard and every called set.
        app.buttons["review-last"].tap()
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        for (orientation, name) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "landscape")] {
            XCUIDevice.shared.orientation = orientation
            sleep(2)
            attach(app, "review-fit-\(name)")
            let controls = app.buttons["review-forward"].frame
            let players = (0..<4).map { app.descendants(matching: .any)["review-player-\($0)"] }
            for (s, player) in players.enumerated() {
                XCTAssertTrue(player.exists, "Player \(s) should be on the page")
            }
            if pad {
                // A player's discards are the last thing in that player's part of the page.
                for s in 0..<4 {
                    let discards = app.descendants(matching: .any)["review-discards-\(s)"]
                    XCTAssertTrue(discards.exists, "Player \(s)'s discards should be on the page")
                    XCTAssertLessThanOrEqual(discards.frame.maxY, controls.minY + 1, "In \(name), player \(s)'s discards should be above the controls with no scrolling")
                }
            } else if name == "landscape", app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height {
                // (The closed iPhone Duo does not turn, and stays in one column.)
                // Two by two: the first two players start level with each other.
                let tops = players.map(\.frame.minY).sorted()
                XCTAssertEqual(tops[0], tops[1], accuracy: 2, "On its side an iPhone should set the players side by side")
            }
        }
        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor
    func testARiichiBreakdownCountsTheFu() {
        let app = launch("--demo", "riichi", "--seed", "3", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "breakdown-riichi-card")
        app.buttons["Breakdown"].tap()
        XCTAssertTrue(app.navigationBars["Hand 1"].waitForExistence(timeout: 5))
        attach(app, "breakdown-riichi-1")
        for i in 0..<4 {
            app.swipeUp()
            attach(app, "breakdown-riichi-\(i + 2)")
        }
    }

    @MainActor
    func testStatisticsAreOnTheHomeScreen() {
        let app = launch()
        button(app, "Statistics").tap()
        XCTAssertTrue(app.navigationBars["Statistics"].waitForExistence(timeout: 5), "Statistics should open from the home screen")
        attach(app, "statistics")
        // Where a hand has been won on this device, the best hands open from here.
        let best = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'best-'")).firstMatch
        guard best.waitForExistence(timeout: 2) else { return }
        best.tap()
        let first = app.buttons["best-hand-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "The best hands should be listed")
        attach(app, "statistics-best-hands")
        first.tap()
        XCTAssertTrue(app.navigationBars["Best Hand"].waitForExistence(timeout: 5), "A best hand should open with its tiles")
        attach(app, "statistics-best-hand")
    }

    @MainActor
    func testATaiwaneseHandShowsSeventeenTilesAndPlaysThrough() {
        var app = launch("--demo", "taiwanese", "--seed", "7")
        let tiles = handTiles(app)
        // Sixteen tiles, and a seventeenth on your own turn.
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<40 where tiles.count != 17 { usleep(500_000) }
        XCTAssertEqual(tiles.count, 17, "A Taiwanese hand is sixteen tiles plus the one drawn")
        assertHandIsOnScreen(app)
        attach(app, "taiwanese-table")
        app.terminate()
        // Then a whole hand, played by the coach.
        app = launch("--demo", "taiwanese", "--seed", "7", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 120), "The hand should finish and show its result")
        let wall = app.staticTexts["Wall game"].exists
        let tai = app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' tai '")).firstMatch.exists
        XCTAssertTrue(wall || tai, "A won hand is described in tai")
        attach(app, "taiwanese-result")
    }

    @MainActor
    func testARiichiTableShowsDoraAndPlaysThrough() {
        var app = launch("--demo", "riichi", "--seed", "23")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        // The dora indicator is on show, and everyone starts with 25,000.
        let dora = app.descendants(matching: .any).matching(identifier: "dora").firstMatch
        XCTAssertTrue(dora.waitForExistence(timeout: 5), "The dora indicator should be shown")
        XCTAssertTrue(dora.label.hasPrefix("Dora indicators: "))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", ".*25.?000 points.*")).firstMatch.exists,
                      "Every player starts with 25,000")
        attach(app, "riichi-table")
        app.terminate()
        app = launch("--demo", "riichi", "--seed", "23", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 120), "The hand should finish and show its result")
        attach(app, "riichi-result")
    }

    @MainActor
    func testASichuanHandStartsWithASuitChoiceAndPlaysThrough() {
        var app = launch("--demo", "sichuan", "--seed", "31")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        // Before any tile is played, you choose a suit to give up.
        let dots = app.buttons["Dots"]
        XCTAssertTrue(dots.waitForExistence(timeout: 5), "The three suits should be offered")
        XCTAssertTrue(app.buttons["Characters"].exists && app.buttons["Bamboo"].exists)
        attach(app, "sichuan-choose")
        dots.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'gave up Dots'")).firstMatch.waitForExistence(timeout: 5)
                      || !dots.exists, "The choice should be shown by your name")
        app.terminate()
        app = launch("--demo", "sichuan", "--seed", "31", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should run until three have won or the wall is gone")
        attach(app, "sichuan-result")
    }

    @MainActor
    func testASingaporeanHandPlaysThroughAndTheAnimalsAreInTheTileGuide() {
        var app = launch("--demo", "singaporean", "--seed", "12", "--sheet", "tiles")
        XCTAssertTrue(app.staticTexts["Animals"].waitForExistence(timeout: 10) || {
            app.swipeUp(); app.swipeUp(); app.swipeUp()
            return app.staticTexts["Animals"].waitForExistence(timeout: 5)
        }(), "The tile guide should list the animal tiles")
        attach(app, "singapore-tile-guide")
        app.terminate()
        app = launch("--demo", "singaporean", "--seed", "12", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "singapore-result")
    }

    @MainActor
    func testABritishHandPlaysThroughAndEveryHandIsScored() {
        let app = launch("--demo", "british", "--seed", "4", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "british-result")
        if !app.staticTexts["The wall ran out — no winner"].exists {
            let scores = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'What each hand scored'")).firstMatch
            XCTAssertTrue(scores.waitForExistence(timeout: 5), "A won hand should list what every player's hand scored")
        }
    }

    @MainActor
    func testAGoulashStartsWithAnExchangeAndPlaysThrough() {
        var app = launch("--demo", "british", "--goulash", "--seed", "6")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let hint = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Goulash: pass 3 across'")).firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "A goulash should start by asking for three tiles to pass across")
        attach(app, "goulash-exchange")
        app.terminate()
        app = launch("--demo", "british", "--goulash", "--seed", "6", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The goulash should play to a result")
        attach(app, "goulash-result")
    }

    @MainActor
    func testAFilipinoHandIsSixteenSuitTilesAndPlaysThrough() {
        var app = launch("--demo", "filipino", "--seed", "8")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let count = handTiles(app).count
        XCTAssertTrue(count == 16 || count == 17, "A Filipino hand is sixteen tiles, or seventeen on your turn; found \(count)")
        attach(app, "filipino-table")
        app.terminate()
        app = launch("--demo", "filipino", "--seed", "8", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "filipino-result")
    }

    @MainActor
    func testTheFilipinoJokerIsShownOnTheTable() {
        let app = launch("--demo", "filipino", "--rule", "filipinoJoker", "--seed", "8")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let joker = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'The joker this hand is the' OR label CONTAINS 'The joker is the'")).firstMatch
        XCTAssertTrue(joker.waitForExistence(timeout: 5), "The tile turned up as the joker should be shown by the wall count")
        attach(app, "filipino-joker")
    }

    @MainActor
    func testAHandInTheStripOpensLaidOutInOtherRuleSets() {
        // Not only the Australian sheet: a scoring pattern, and a line of the American card.
        for (rules, seed) in [("chinese", "7"), ("riichi", "23"), ("american", "5")] {
            let app = rules == "american" ? launch("--demo", rules, "--seed", seed, "--autoplay", "--fast", "--pause-at", "8")
                                          : launch("--demo", rules, "--seed", seed)
            XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
            let chip = app.buttons.matching(identifier: "sheet-hand-chip").firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 30), "\(rules): the strip should show the nearest hands")
            chip.tap()
            let away = app.staticTexts["sheet-hand-away"]
            XCTAssertTrue(away.waitForExistence(timeout: 5), "\(rules): pressing a hand should show it laid out")
            XCTAssertTrue(away.label.contains("away") || away.label == "complete", "\(rules): found \(away.label)")
            attach(app, "\(rules)-hand-laid-out")
            app.buttons["sheet-hand-close"].tap()
            XCTAssertTrue(away.waitForNonExistence(timeout: 5), "\(rules): Close should put it away")
            app.terminate()
        }
    }

    @MainActor
    func testAimingForAHandOrdersTheTilesAndFadesTheOnesItCannotUse() {
        for (rules, seed) in [("chinese", "7"), ("american", "5")] {
            let app = launch("--demo", rules, "--seed", seed, "--autoplay", "--fast", "--pause-at", "12")
            XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
            // The coach stops at the player's turn, with a tile to throw.
            XCTAssertTrue(app.buttons["Discard"].waitForExistence(timeout: 60), "\(rules): it should come to your turn")
            let chip = app.buttons.matching(identifier: "sheet-hand-chip").firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 30), "\(rules): the strip should show the nearest hands")
            let spare = handTiles(app).matching(NSPredicate(format: "value CONTAINS %@", "not needed"))
            XCTAssertEqual(spare.count, 0, "\(rules): nothing is faded until a hand is chosen")
            func extent() -> CGRect {
                handTiles(app).allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) }
            }
            let before = extent()
            let count = handTiles(app).count

            chip.tap()
            let box = app.buttons["aim-box"]
            XCTAssertTrue(box.waitForExistence(timeout: 5), "\(rules): the hand laid out should offer to aim for it")
            box.tap()
            attach(app, "\(rules)-aim-ticked")
            app.buttons["sheet-hand-close"].tap()
            let aimed = app.descendants(matching: .any).matching(identifier: "aim-chip").firstMatch
            XCTAssertTrue(aimed.waitForExistence(timeout: 5), "\(rules): the chosen hand should lead the strip")
            XCTAssertGreaterThan(spare.count, 0, "\(rules): the tiles the hand cannot use should be marked")
            // Only the order and the fading change: the hand takes up the room it did.
            XCTAssertEqual(handTiles(app).count, count)
            let after = extent()
            for (was, now) in [(before.minX, after.minX), (before.maxX, after.maxX), (before.minY, after.minY), (before.maxY, after.maxY)] {
                XCTAssertEqual(was, now, accuracy: 4, "\(rules): the hand should not move: \(before) then \(after)")
            }
            attach(app, "\(rules)-aiming")

            // The advice is for the chosen hand: a tile it has no use for.
            app.buttons["Hint"].tap()
            let raised = handTiles(app).allElementsBoundByIndex.first { $0.isSelected }
            XCTAssertEqual((raised?.value as? String)?.contains("not needed"), true, "\(rules): Hint should raise a faded tile")
            attach(app, "\(rules)-aim-hint")

            app.buttons["aim-clear"].tap()
            XCTAssertTrue(aimed.waitForNonExistence(timeout: 5), "\(rules): the cross should let the hand go")
            XCTAssertEqual(spare.count, 0, "\(rules): nothing stays faded")
            app.terminate()
        }
    }

    @MainActor
    func testAnAustralianHandIsPlayedFromTheSheet() {
        var app = launch("--demo", "australian", "--seed", "8")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let count = handTiles(app).count
        XCTAssertTrue(count == 13 || count == 14, "An Australian hand is thirteen tiles, or fourteen on your turn; found \(count)")
        attach(app, "australian-table")
        // Pressing a hand in the strip lays it out with the tiles in hand.
        let chip = app.buttons.matching(identifier: "sheet-hand-chip").firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "The strip should show the nearest hands on the sheet")
        chip.tap()
        let away = app.staticTexts["sheet-hand-away"]
        XCTAssertTrue(away.waitForExistence(timeout: 5), "Pressing a hand should show it laid out")
        XCTAssertTrue(away.label.contains("away") || away.label == "complete", "It says how far away the hand is; found \(away.label)")
        XCTAssertTrue(handTiles(app).firstMatch.exists, "The hand stays in view beside it")
        attach(app, "australian-hand-laid-out")
        app.buttons["sheet-hand-close"].tap()
        XCTAssertTrue(away.waitForNonExistence(timeout: 5), "Close should put it away")
        app.terminate()
        // The sheet: what scores, and then the hands, starting with the Basic Hand.
        app = launch("--demo", "australian", "--seed", "8", "--sheet", "reference")
        XCTAssertTrue(app.staticTexts["Picked from the wall"].waitForExistence(timeout: 10), "Winning Hands should open on the Australian sheet")
        attach(app, "australian-sheet")
        app.terminate()
        app = launch("--demo", "australian", "--seed", "8", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "australian-result")
    }

    @MainActor
    func testAnIndianHandKeepsItsFlowersAsJokersAndPlaysThrough() {
        var app = launch("--demo", "indian", "--seed", "8")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let count = handTiles(app).count
        let labels = handTiles(app).allElementsBoundByIndex.map { "\($0.label) [\($0.elementType.rawValue)]" }
        XCTAssertTrue(count == 13 || count == 14, "An Indian hand is thirteen tiles, or fourteen on your turn; found \(count): \(labels)")
        attach(app, "indian-table")
        app.terminate()
        app = launch("--demo", "indian", "--seed", "8", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 150), "The hand should play to a result")
        attach(app, "indian-result")
    }

    @MainActor
    func testTakingAJokerBackFromTheTableInIndianPlay() {
        let app = launch("--demo", "indian", "--joker-on-table")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)
        let take = app.buttons["take-joker"]
        XCTAssertTrue(take.waitForExistence(timeout: 5), "With a joker on the table and its tile in hand, Take Joker should be offered")
        attach(app, "indian-take-joker")
        take.tap()
        let choices = app.buttons.matching(identifier: "joker-choice")
        XCTAssertTrue(choices.firstMatch.waitForExistence(timeout: 5), "Pressing it should show the ways to do it")
        XCTAssertEqual(choices.count, 6, "Six pairs of tiles could go down with the joker")
        XCTAssertTrue(app.buttons["Cancel"].exists)
        attach(app, "indian-joker-choices")
        choices.firstMatch.tap()
        // The tile given and the two put down with the joker have left the hand.
        waitForCount(tiles, 11)
        XCTAssertFalse(choices.firstMatch.exists)
        attach(app, "indian-joker-taken")
    }

    @MainActor
    func testHelpSaysHowTheGameReadsRulesThatVary() {
        let app = launch("--sheet", "help")
        // The topic is some way down the list of topics; scroll to it.
        let topic = app.staticTexts["British"]
        XCTAssertTrue(app.staticTexts["Hong Kong"].waitForExistence(timeout: 10), "Help should list the rule sets")
        for _ in 0..<6 where !topic.isHittable { app.swipeUp() }
        XCTAssertTrue(topic.isHittable, "Help should list the British rules")
        topic.tap()
        let heading = app.staticTexts["How this game reads the rules"]
        XCTAssertTrue(app.staticTexts["How it differs"].waitForExistence(timeout: 5), "The topic should open")
        // The whole topic is built at once, so the heading exists before it is on screen.
        for _ in 0..<25 where !heading.isHittable { app.swipeUp() }
        XCTAssertTrue(heading.isHittable, "The topic should end by saying how the game reads the rules")
        app.swipeUp()
        attach(app, "help-readings")
    }

    @MainActor
    func testTheWallStandsRoundTheDiscardsOnAnIPad() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "A phone has no room for the wall")
        let app = launch("--demo", "chinese", "--seed", "33")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        let wall = app.descendants(matching: .any).matching(identifier: "wall").firstMatch
        XCTAssertTrue(wall.waitForExistence(timeout: 5), "The wall should stand round the discards")
        XCTAssertTrue(wall.label.hasPrefix("The wall, "), "and say how many tiles are left: \(wall.label)")
        attach(app, "wall")
    }

    // MARK: - Advanced play

    @MainActor
    func testAdvancedPlayOffersEveryCallAndRefusesWrongOnes() {
        var app = launch("--demo", "chinese", "--seed", "7", "--advanced")
        let tiles = handTiles(app)
        waitForCount(tiles, 14)
        let refused = app.descendants(matching: .any).matching(identifier: "call-refused").firstMatch

        // On your own turn Mahjong and Kong are always offered, and refused when not possible.
        XCTAssertTrue(app.buttons["Mahjong"].exists && app.buttons["Kong"].exists)
        app.buttons["Mahjong"].tap()
        XCTAssertTrue(refused.waitForExistence(timeout: 3), "A false mahjong should be refused")
        XCTAssertEqual(tiles.count, 14)
        attach(app, "advanced-turn-refused")

        // After an opponent discards, every call is offered whether or not it is possible.
        tiles.element(boundBy: 0).tap()
        app.buttons["Discard"].tap()
        XCTAssertTrue(app.buttons["Pung"].waitForExistence(timeout: 8), "The call buttons should appear after a discard")
        XCTAssertTrue(app.buttons["Chow"].exists && app.buttons["Kong"].exists && app.buttons["Pass"].exists)
        attach(app, "advanced-call-window")
        app.buttons["Pung"].tap()
        XCTAssertTrue(refused.waitForExistence(timeout: 3), "A pung that is not there should be refused")

        // Saying nothing lets each window run out, and play comes back round to you.
        waitForCount(tiles, 14, timeout: 45)

        // The coach can play a whole advanced hand, passing on tiles it cannot use.
        app = launch("--demo", "chinese", "--seed", "7", "--advanced", "--autoplay", "--fast")
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next Hand' OR label BEGINSWITH 'Finish'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 90), "An advanced hand should play through to its result")
    }

    // MARK: - Screens

    @MainActor
    func testStartingAGameAndOpeningEveryInfoScreen() {
        let app = launch()
        attach(app, "home")

        button(app, "New Game").tap()
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        attach(app, "new-game")
        app.buttons["Deal"].tap()
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10), "Dealing should show the table")

        for (item, title) in [("Winning Hands", "Winning Hands"), ("Tile Guide", "Tile Guide"), ("How to Play", "How to Play"), ("Hands", "Hands"), ("Settings", "Settings")] {
            app.buttons["Menu"].tap()
            let entry = app.buttons[item]
            XCTAssertTrue(entry.waitForExistence(timeout: 5), "\(item) is missing from the table menu")
            entry.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "\(item) did not open")
            attach(app, "sheet-" + item.lowercased().replacingOccurrences(of: " ", with: "-"))
            if item == "How to Play" {
                let topic = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Chinese Official: Scoring'")).firstMatch
                XCTAssertTrue(topic.waitForExistence(timeout: 5))
                topic.tap()
                XCTAssertTrue(app.staticTexts["Payment"].waitForExistence(timeout: 5))
                attach(app, "help-topic")
                app.navigationBars.buttons.element(boundBy: 0).tap()
            }
            app.buttons["Done"].tap()
            XCTAssertTrue(app.buttons["Menu"].waitForExistence(timeout: 5))
        }

        app.buttons["Menu"].tap()
        app.buttons["Leave Table"].tap()
        XCTAssertTrue(button(app, "Continue Match").waitForExistence(timeout: 5), "A match in progress should be resumable")
    }

    @MainActor
    func testAmericanGameStartsWithTheCharleston() {
        let app = launch("--demo", "american", "--seed", "7")
        let tiles = handTiles(app)
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 10))
        let pass = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Pass'")).firstMatch
        XCTAssertTrue(pass.waitForExistence(timeout: 5))
        XCTAssertFalse(pass.isEnabled, "Three tiles must be chosen before passing")
        XCTAssertTrue(app.buttons["sort-hand"].exists, "Sort is on offer even outside your own turn")
        for i in 0..<3 { tiles.element(boundBy: i).tap() }
        XCTAssertTrue(pass.isEnabled)
        attach(app, "charleston")
        pass.tap()
    }

    @MainActor
    func testTileGuideAndNumbersOnTiles() {
        var app = launch()
        button(app, "Tile Guide").tap()
        XCTAssertTrue(app.navigationBars["Tile Guide"].waitForExistence(timeout: 5))
        let entries = app.descendants(matching: .any).matching(identifier: "guide-tile")
        XCTAssertGreaterThanOrEqual(entries.count, 9, "The guide should list the tiles")
        XCTAssertTrue(entries.matching(NSPredicate(format: "label BEGINSWITH '1 Characters'")).firstMatch.exists)

        let numbers = app.switches.firstMatch
        XCTAssertTrue(numbers.exists)
        if (numbers.value as? String) != "1" { numbers.switches.firstMatch.exists ? numbers.switches.firstMatch.tap() : numbers.tap() }
        XCTAssertEqual(app.switches.firstMatch.value as? String, "1", "Numbers on tiles should now be on")
        attach(app, "tile-guide-numbers-on")

        // The numbers carry over to the table, and can be switched off again from its menu.
        app = launch("--demo", "chinese", "--seed", "7")
        waitForCount(handTiles(app), 14)
        attach(app, "table-numbers-on")
        app.buttons["Menu"].tap()
        let toggle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Numbers on Tiles'")).firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "The table menu should offer Numbers on Tiles")
        toggle.tap()
        sleep(1)

        app = launch()
        button(app, "Tile Guide").tap()
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches.firstMatch.value as? String, "0", "The table menu should have switched the numbers off")
        attach(app, "tile-guide-numbers-off")
    }

    // MARK: - Layout in both orientations

    @MainActor
    func testLayoutsInBothOrientations() {
        for (orientation, name) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "landscape")] {
            XCUIDevice.shared.orientation = orientation

            // A hand in progress, with discards on the table.
            var app = launch("--demo", "chinese", "--seed", "7", "--autoplay")
            XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
            sleep(14)
            attach(app, "table-chinese-\(name)")
            assertHandIsOnScreen(app)

            app = launch("--demo", "american", "--seed", "7", "--autoplay")
            XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
            sleep(22)
            attach(app, "table-american-\(name)")
            assertHandIsOnScreen(app)

            // Play a hand to the end as fast as possible to see the result card.
            app = launch("--demo", "chinese", "--seed", "7", "--autoplay", "--fast")
            let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next Hand' OR label BEGINSWITH 'Finish'")).firstMatch
            XCTAssertTrue(next.waitForExistence(timeout: 90), "The hand should finish and show its result")
            attach(app, "result-\(name)")
            XCTAssertTrue(next.isHittable)

            app = launch()
            XCTAssertTrue(button(app, "New Game").waitForExistence(timeout: 5))
            attach(app, "home-\(name)")
        }
        XCUIDevice.shared.orientation = .portrait
    }

    /// A table on its side. On a phone the names of the two players at the sides sit down the
    /// sides with their tiles, below the name of the player at the top. On an iPad the wall is
    /// wider than it is tall. (The shape of the chart of discards is checked in `TableLayoutTests`.)
    @MainActor
    func testATableOnItsSide() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch("--demo", "chinese", "--seed", "7", "--autoplay")
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10))
        sleep(10)
        attach(app, "table-on-its-side")
        let name = { (seat: Int) in app.descendants(matching: .any).matching(identifier: "player-\(seat)").firstMatch }
        let top = name(2), left = name(3), right = name(1)
        XCTAssertTrue(top.waitForExistence(timeout: 5) && left.exists && right.exists, "Every player has a name on the table")
        XCTAssertLessThan(left.frame.midX, top.frame.minX)
        XCTAssertGreaterThan(right.frame.midX, top.frame.maxX)
        let window = app.windows.firstMatch.frame
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertGreaterThanOrEqual(left.frame.minY, top.frame.maxY, "The name on the left should be below the one at the top")
            XCTAssertGreaterThanOrEqual(right.frame.minY, top.frame.maxY, "The name on the right should be below the one at the top")
            XCTAssertEqual(left.frame.minY, right.frame.minY, accuracy: 1, "The two side names should be level before anyone has called")
            // Part of the way down the side, not in the bottom half either.
            XCTAssertLessThan(left.frame.minY, window.midY)
        } else {
            let wall = app.descendants(matching: .any).matching(identifier: "wall").firstMatch
            XCTAssertTrue(wall.exists, "An iPad has room for the wall")
            XCTAssertGreaterThan(wall.frame.width, wall.frame.height * 1.3, "On its side the wall is a rectangle")
            // A tile on its way from the wall to a player's hand is part of the wall until it
            // lands, and can be at the very edge of the table: look again once it has.
            for _ in 0..<20 where !window.contains(wall.frame) { usleep(250_000) }
            XCTAssertTrue(window.contains(wall.frame), "The wall should be inside the window: \(wall.frame) in \(window)")
            // The player at the top has room above the wall.
            XCTAssertGreaterThan(wall.frame.minY - window.minY, 100)
        }
        assertHandIsOnScreen(app)
    }

    // MARK: - Helpers

    // MARK: - Hand lists

    /// Anything with this identifier, whatever kind of control it turned out to be.
    @MainActor
    private func item(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// How far down a screen the part sheet's own bars reach: the picture of the part is kept
    /// in view above its choices, and a control under it cannot be pressed.
    private static let underThePart: CGFloat = 270

    /// Scrolls down until the element is on screen, a few screens at most.
    @MainActor
    private func reveal(_ app: XCUIApplication, _ element: XCUIElement, top: CGFloat = 110) {
        // Clear of the bars at the head and foot of the screen as well as on it: an element
        // behind the Deal button counts as on screen but cannot be pressed. Short drags, so
        // that on a small screen the element is not carried straight past.
        let window = app.windows.firstMatch
        let frame = window.frame
        func drag(up: Bool) {
            // In the upper half, which a keyboard never covers.
            let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.46 : 0.24))
            let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.24 : 0.46))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        for attempt in 0..<44 {
            // An element not there yet is looked for further down first, and then back up:
            // a long form lets go of rows that have been scrolled past.
            guard element.exists, !element.frame.isEmpty else {
                if attempt < 14 {
                    drag(up: true)
                } else {
                    // Back up the form, by a drag in the middle of it: clear of the bar at its
                    // head, which on a sheet does not scroll what is under it.
                    let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
                    let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
                    from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
                }
                continue
            }
            if element.frame.maxY > frame.maxY - 170 { drag(up: true) }
            else if element.frame.minY < frame.minY + top { drag(up: false) }
            else { return }
        }
    }

    /// Scrolls on until the element can be pressed where it is. On an iPad a form is a panel
    /// that ends some way up the screen, and what is below its edge is there but out of reach.
    @MainActor
    private func bringIntoReach(_ app: XCUIApplication, _ element: XCUIElement) {
        reveal(app, element)
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
    }

    /// Presses the back button of the screen on top. On a narrow screen it is not in a
    /// navigation bar, so it is found by what it is called.
    @MainActor
    private func back(_ app: XCUIApplication) {
        let buttons = app.buttons.matching(identifier: "BackButton").allElementsBoundByIndex
        guard let button = buttons.last(where: { $0.exists && $0.isHittable }) else {
            XCTFail("No back button to press")
            return
        }
        button.tap()
    }

    @MainActor
    func testHandListsShowTheListTheGameComesWithAndCopyIt() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        let set = app.staticTexts["Thompson & Maloney"]
        XCTAssertTrue(set.waitForExistence(timeout: 10), "Hand Lists should show the list the game comes with")
        XCTAssertTrue(app.staticTexts["U3A Social House Rules"].exists, "and the club's house rules that go on top of it")
        XCTAssertTrue(app.staticTexts["Australian Sheet"].exists && app.staticTexts["American Card"].exists, "and the hands two of the games are played from")
        reveal(app, app.buttons["paste-set"])
        XCTAssertTrue(app.buttons["new-set"].exists && app.buttons["paste-set"].exists)
        attach(app, "hand-lists")
        reveal(app, set)
        set.tap()
        XCTAssertTrue(app.staticTexts["Unique Wonder"].waitForExistence(timeout: 10), "Opening the list should show its hands")
        XCTAssertTrue(item(app, "hand-example").exists, "each with an example in tiles")
        XCTAssertFalse(app.buttons["add-hand"].exists, "A list the game comes with cannot be changed")
        attach(app, "hand-lists-built-in")
        // A copy of it is the player's own, and can be.
        let copy = app.buttons["copy-set"]
        for _ in 0..<40 where !(copy.exists && copy.isHittable) { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(copy.exists, "A built-in list can be copied")
        copy.tap()
        XCTAssertTrue(app.textFields["set-name"].waitForExistence(timeout: 10), "The copy opens, with a name that can be changed")
        XCTAssertEqual(app.textFields["set-name"].value as? String, "Thompson & Maloney copy")
        attach(app, "hand-lists-copy")
    }

    @MainActor
    func testAListOfYourOwnSaysSoAndItsHandsSwitchOffAndOn() {
        let app = launch("--sheet", "handSets", "--fresh-sets", "--open-set", "thompson-maloney")
        XCTAssertTrue(item(app, "list-is-the-games").waitForExistence(timeout: 10), "A list the game comes with says it cannot be changed")
        XCTAssertFalse(app.buttons["all-hands-off"].exists, "and its hands cannot be switched off")
        sleep(1)
        attach(app, "list-of-the-games")
        app.buttons["copy-set"].tap()
        XCTAssertTrue(item(app, "list-is-mine").waitForExistence(timeout: 10), "The copy says that it can be changed")
        sleep(1)
        attach(app, "list-of-your-own")
        // Its name is a field to type in.
        let name = app.textFields["set-name"]
        name.tap()
        name.typeText("X")
        XCTAssertTrue((name.value as? String ?? "").contains("X"), "Found \(name.value as? String ?? "")")
        // A hand switched off is counted out, and stays where it is.
        let said = item(app, "hands-said")
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'list-hand-'")).firstMatch
        bringIntoReach(app, first)
        let hand = app.buttons[first.identifier]
        XCTAssertFalse(hand.label.contains("Off"), "Found \(hand.label)")
        hand.swipeRight()
        let quick = app.buttons["switch-hand"]
        if quick.waitForExistence(timeout: 2) { quick.tap() }
        XCTAssertTrue(hand.waitForExistence(timeout: 5), "The hand stays in the list")
        expectation(for: NSPredicate(format: "label CONTAINS 'Off'"), evaluatedWith: hand)
        waitForExpectations(timeout: 5)
        attach(app, "list-with-a-hand-off")
        XCTAssertTrue(said.label.lowercased().contains("83 of 84"), "Found \(said.label)")
        // Pressed and held, it can be switched on again.
        hand.press(forDuration: 1.2)
        let menu = app.buttons["Switch On"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Pressing and holding a hand offers its switch")
        attach(app, "list-hand-menu")
        menu.tap()
        expectation(for: NSPredicate(format: "NOT label CONTAINS 'Off'"), evaluatedWith: hand)
        waitForExpectations(timeout: 5)
        // Every hand at once.
        let on = app.buttons["all-hands-on"], off = app.buttons["all-hands-off"]
        reveal(app, off)
        off.tap()
        XCTAssertTrue(item(app, "no-hands-on").waitForExistence(timeout: 5), "With every hand off the list says so")
        on.tap()
        XCTAssertFalse(on.isEnabled, "With every hand on there is nothing left to switch on")
        XCTAssertTrue(said.label.lowercased().hasPrefix("84 hands"), "Found \(said.label)")
        // The hand's own screen has the switch, and boxes for its name and worth.
        bringIntoReach(app, hand)
        hand.tap()
        XCTAssertTrue(app.textFields["hand-name"].waitForExistence(timeout: 10), "Pressing the hand opens it")
        let own = app.switches["hand-on"]
        XCTAssertEqual(own.value as? String, "1")
        own.switches.firstMatch.exists ? own.switches.firstMatch.tap() : own.tap()
        XCTAssertEqual(own.value as? String, "0", "The switch goes off")
        attach(app, "hand-of-your-own")
        let worth = item(app, "value-australian")
        reveal(app, worth)
        attach(app, "hand-of-your-own-worth")
        back(app)
        XCTAssertTrue(hand.waitForExistence(timeout: 10))
        XCTAssertTrue(hand.label.contains("Off"), "Back in the list the hand is marked: \(hand.label)")
    }

    @MainActor
    func testTheGamesOwnHandsAreListsToReadAndCopy() {
        var app = launch("--sheet", "handSets", "--fresh-sets", "--open-set", "australian-sheet")
        XCTAssertTrue(app.staticTexts["Basic Hand"].waitForExistence(timeout: 10), "The Australian sheet opens as a list of its hands")
        XCTAssertTrue(app.staticTexts["Wriggly Snake"].exists)
        XCTAssertTrue(item(app, "hand-example").exists, "Each hand is shown with an example in tiles")
        XCTAssertFalse(app.buttons["add-hand"].exists || app.textFields["set-name"].exists, "The sheet itself cannot be changed")
        attach(app, "australian-sheet-as-a-list")
        // A hand of it opens to be read, with another example to ask for.
        sleep(1)
        let snake = item(app, "list-hand-Wriggly Snake")
        reveal(app, snake)
        snake.tap()
        let another = app.buttons["another-example-0"]
        XCTAssertTrue(another.waitForExistence(timeout: 10), "A hand of a built-in list opens with its examples")
        XCTAssertFalse(app.textFields["hand-name"].exists, "and cannot be changed")
        XCTAssertTrue(item(app, "tiles-read-0").exists, "It is shown as text too")
        let first = item(app, "hand-example").label
        another.tap()
        XCTAssertNotEqual(item(app, "hand-example").label, first, "Another shows a different hand of tiles")
        attach(app, "australian-sheet-hand")
        app.terminate()
        // The American card, and a copy of it that can be changed.
        app = launch("--sheet", "handSets", "--fresh-sets", "--open-set", "american-card")
        XCTAssertTrue(app.staticTexts["2027 1"].waitForExistence(timeout: 10), "The American card opens as a list of its lines")
        XCTAssertTrue(item(app, "hand-example").exists)
        attach(app, "american-card-as-a-list")
        let copy = app.buttons["copy-set"]
        for _ in 0..<60 where !(copy.exists && copy.isHittable) { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(copy.exists, "It can be copied")
        copy.tap()
        XCTAssertTrue(app.textFields["set-name"].waitForExistence(timeout: 10), "The copy is the player's own")
        XCTAssertEqual(app.textFields["set-name"].value as? String, "American Card copy")
    }

    @MainActor
    func testAHandIsWrittenShownAsTilesAndGivenAWorth() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Thompson & Maloney"].waitForExistence(timeout: 10), "Hand Lists should open")
        // Let the sheet finish coming up: a press while it is still moving can be lost.
        sleep(1)
        reveal(app, app.buttons["new-set"])
        app.buttons["new-set"].tap()
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10), "A new list opens ready for hands")
        app.buttons["add-hand"].tap()
        var name = app.textFields["hand-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "Adding a hand opens it")
        XCTAssertTrue(item(app, "hand-problem").exists, "A hand with nothing in it says what it lacks")
        name.tap()
        name.typeText("Windy Ones")
        // Back in the list, the hand is a row that opens it again.
        sleep(1)
        back(app)
        let row = item(app, "list-hand-Windy Ones")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The new hand is in the list")
        sleep(1)
        row.tap()
        name = app.textFields["hand-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "Pressing a hand in a list that was just made opens it")
        // The hand can be typed: its text is kept folded away under the parts.
        let asText = item(app, "as-text-0")
        reveal(app, asText)
        asText.tap()
        let tiles = item(app, "tiles-text-0")
        if !tiles.waitForExistence(timeout: 2) { bringIntoReach(app, tiles) }
        XCTAssertTrue(tiles.waitForExistence(timeout: 5), "As text opens the hand's line of text")
        tiles.tap()
        tiles.typeText("pung 1 A, pung 1 B, pung 1 C, E S W N, single wind")
        let count = item(app, "tile-count-0")
        for _ in 0..<3 where !(count.exists && count.label.contains("14 tiles")) { sleep(1) }
        XCTAssertTrue(count.exists && count.label.contains("14 tiles"), "Fourteen tiles that can be made is a whole hand")
        // Back at the head of the hand, with the keyboard away.
        for _ in 0..<4 where !item(app, "hand-ready").exists { app.swipeDown() }
        XCTAssertTrue(item(app, "hand-ready").waitForExistence(timeout: 5), "and a hand that can be played")
        XCTAssertTrue(item(app, "part-0-0").exists && item(app, "part-0-4").exists, "The text is shown as its five parts")
        let example = item(app, "hand-example")
        for _ in 0..<4 where !example.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(example.exists, "and as an example in tiles")
        attach(app, "hand-editor")
        // Give it a worth in the Australian game.
        let worth = app.switches["worth-australian"]
        reveal(app, worth)
        attach(app, "hand-editor-games")
        XCTAssertTrue(worth.exists, "Each game has a switch for whether the hand is played in it")
        worth.switches.firstMatch.exists ? worth.switches.firstMatch.tap() : worth.tap()
        let value = item(app, "value-australian")
        XCTAssertTrue(value.waitForExistence(timeout: 5), "Switching a game on asks what the hand is worth there")
        attach(app, "hand-editor-worth")
    }

    @MainActor
    func testAPartIsAddedThroughTheForm() {
        let app = launch("--sheet", "handSets", "--fresh-sets", "--sample-set", "--open-set", "sample", "--open-hand", "0")
        XCTAssertTrue(app.textFields["hand-name"].waitForExistence(timeout: 10), "The sample list's first hand should open")
        XCTAssertTrue(item(app, "hand-ready").exists)
        XCTAssertTrue(item(app, "part-0-0").exists && item(app, "part-0-4").exists, "The hand is drawn as its five parts")
        attach(app, "hand-as-blocks")
        // Add a pung: it starts as any numbered tile, and is narrowed by pressing.
        let add = item(app, "add-0-pung")
        reveal(app, add)
        add.tap()
        let words = item(app, "part-words")
        XCTAssertTrue(words.waitForExistence(timeout: 10), "Pressing a kind of part opens it")
        XCTAssertTrue(words.label.lowercased().contains("any numbered tile"), "A new part starts open; found \(words.label)")
        attach(app, "part-form")
        let suit = item(app, "suit-a")
        reveal(app, suit, top: Self.underThePart)
        suit.tap()
        let nine = item(app, "number-9")
        reveal(app, nine, top: Self.underThePart)
        nine.tap()
        XCTAssertTrue(words.label.lowercased().contains("pung or kong of 9"), "The part is said in words; found \(words.label)")
        attach(app, "part-form-filled")
        let save = app.buttons["part-save"]
        save.tap()
        // Seventeen tiles now: the hand says so, and is for the games played with sixteen.
        let problem = item(app, "hand-ready")
        for _ in 0..<4 where !problem.exists { app.swipeDown() }
        XCTAssertTrue(problem.waitForExistence(timeout: 5))
        XCTAssertTrue(problem.label.contains("17 tiles"), "Found \(problem.label)")
        let added = item(app, "part-0-5")
        XCTAssertTrue(added.exists, "The new part joins the others")
        attach(app, "hand-editor-seventeen")
        // Pressing a part opens it again, to change it or take it out.
        reveal(app, added)
        added.tap()
        XCTAssertTrue(words.waitForExistence(timeout: 10), "Pressing a part opens it")
        let dragon = item(app, "pick-dragon")
        reveal(app, dragon, top: Self.underThePart)
        dragon.tap()
        XCTAssertTrue(words.label.lowercased().contains("any dragon"), "One press makes it any dragon; found \(words.label)")
        save.tap()
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        XCTAssertTrue(added.label.lowercased().contains("dragon"), "The part in the hand has changed; found \(added.label)")
    }

    @MainActor
    func testAHandIsKeptToSomeTilesAndDuplicatedByPressing() {
        let app = launch("--sheet", "handSets", "--fresh-sets", "--sample-set", "--open-set", "sample", "--open-hand", "1")
        let name = app.textFields["hand-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "The sample list's second hand should open")
        XCTAssertEqual(name.value as? String, "Dragon's Tail")
        // Keep the hand to the even Bamboos: chosen from a menu, then pressed.
        let limits = item(app, "limits-0")
        reveal(app, limits)
        XCTAssertTrue(limits.exists, "A hand offers to be kept to some tiles")
        limits.tap()
        let bamboo = item(app, "limit-0-add-bamboo")
        reveal(app, bamboo)
        XCTAssertTrue(bamboo.waitForExistence(timeout: 5), "with a suit to choose")
        bamboo.tap()
        let even = item(app, "limit-0-bamboo-even")
        reveal(app, even)
        XCTAssertTrue(even.waitForExistence(timeout: 5), "The nine numbers of the suit are there to press")
        even.tap()
        attach(app, "hand-limit")
        // It is written into the hand's text, and the hand can still be played.
        let asText = item(app, "as-text-0")
        reveal(app, asText)
        asText.tap()
        let text = item(app, "tiles-text-0")
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertTrue((text.value as? String ?? "").contains("bamboo 2 4 6 8"), "Found \(text.value as? String ?? "")")
        // Taking a number away is one press.
        let eight = item(app, "limit-0-bamboo-8")
        reveal(app, eight)
        eight.tap()
        reveal(app, text)
        XCTAssertTrue((text.value as? String ?? "").contains("bamboo 2 4 6"), "Found \(text.value as? String ?? "")")
        XCTAssertFalse((text.value as? String ?? "").contains("bamboo 2 4 6 8"))
        // The suit the run is in is of the player's choosing, and can be kept to some suits.
        let noDots = item(app, "limit-0-suit-0-1")
        reveal(app, noDots)
        XCTAssertTrue(noDots.exists, "A hand that uses Suit A says which suits it may be")
        // A copy, opened ready to change.
        let duplicate = item(app, "duplicate-hand")
        reveal(app, duplicate)
        duplicate.tap()
        for _ in 0..<6 where !name.exists || !name.isHittable { app.swipeDown() }
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Dragon's Tail copy", "The copy opens under a name of its own")
        attach(app, "hand-duplicated")
        back(app)
        let copied = item(app, "list-hand-Dragon's Tail copy")
        for _ in 0..<4 where !copied.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(copied.waitForExistence(timeout: 10), "The copy is in the list")
        XCTAssertTrue(item(app, "list-hand-Dragon's Tail").exists, "Beside the hand it was made from")
    }

    @MainActor
    func testAHandIsBuiltByPressingParts() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Thompson & Maloney"].waitForExistence(timeout: 10), "Hand Lists should open")
        sleep(1)
        reveal(app, app.buttons["new-set"])
        app.buttons["new-set"].tap()
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10))
        app.buttons["add-hand"].tap()
        XCTAssertTrue(app.textFields["hand-name"].waitForExistence(timeout: 10))
        let save = app.buttons["part-save"]
        let words = item(app, "part-words")
        /// Adds a part of one kind, pressing the things named before keeping it.
        func add(_ kind: String, _ presses: String...) {
            let button = item(app, "add-0-\(kind)")
            reveal(app, button)
            button.tap()
            XCTAssertTrue(save.waitForExistence(timeout: 10), "\(kind) should open")
            for id in presses {
                let control = item(app, id)
                reveal(app, control, top: Self.underThePart)
                control.tap()
            }
            XCTAssertTrue(save.isEnabled, "\(kind) should be ready to add")
            save.tap()
            XCTAssertTrue(item(app, "tile-count-0").waitForExistence(timeout: 10))
        }
        // A run from 1 to 9 in one suit, a pung of winds and a pair of dragons: Dragon's Tail.
        add("nine")
        add("pung", "pick-wind")
        XCTAssertTrue(item(app, "tile-count-0").label.contains("12 of 14"), "Found \(item(app, "tile-count-0").label)")
        attach(app, "built-twelve")
        add("pair", "pick-dragon")
        XCTAssertTrue(item(app, "tile-count-0").label.contains("14 tiles"), "Found \(item(app, "tile-count-0").label)")
        XCTAssertTrue(item(app, "part-0-0").exists && item(app, "part-0-2").exists, "The three parts are drawn in the hand")
        let example = item(app, "hand-example")
        reveal(app, example)
        XCTAssertTrue(example.exists, "and an example of the whole hand in tiles")
        attach(app, "built-fourteen")
        // A chow of three chosen tiles, and tiles picked one by one.
        add("chow", "suit-dots", "chow-3")
        XCTAssertTrue(item(app, "part-0-3").label.lowercased().contains("chow"), "Found \(item(app, "part-0-3").label)")
        let listed = item(app, "add-0-listed")
        reveal(app, listed)
        listed.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertFalse(save.isEnabled, "With no tiles picked there is nothing to add")
        for id in ["add-honour-0", "add-honour-4", "add-number-5"] {
            let control = item(app, id)
            reveal(app, control, top: Self.underThePart)
            control.tap()
        }
        // The row is at the head of the sheet, above the tiles there are to add.
        let last = item(app, "listed-2")
        for _ in 0..<3 where !last.exists { app.swipeDown() }
        XCTAssertTrue(last.waitForExistence(timeout: 5), "Three tiles are in the row")
        attach(app, "picking-tiles")
        // Pressing a tile in the row takes it away.
        reveal(app, last, top: Self.underThePart)
        last.tap()
        XCTAssertFalse(item(app, "listed-2").exists, "Pressing a tile in the row takes it away")
        save.tap()
        XCTAssertTrue(item(app, "part-0-4").waitForExistence(timeout: 10), "The picked tiles join the hand")
        XCTAssertTrue(words.exists == false)
    }

    @MainActor
    func testAHandCanBeTakenOutOfAList() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Thompson & Maloney"].waitForExistence(timeout: 10), "Hand Lists should open")
        sleep(1)
        reveal(app, app.buttons["new-set"])
        app.buttons["new-set"].tap()
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10))
        // A hand added and left with nothing in it is not kept.
        app.buttons["add-hand"].tap()
        XCTAssertTrue(app.textFields["hand-name"].waitForExistence(timeout: 10))
        sleep(1)
        back(app)
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertFalse(item(app, "list-hand-").exists, "A hand left empty should not be kept")
        // One with a name is kept, and can be deleted from its own screen.
        app.buttons["add-hand"].tap()
        let name = app.textFields["hand-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Mistake")
        sleep(1)
        back(app)
        let row = item(app, "list-hand-Mistake")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "A named hand is kept")
        sleep(1)
        row.tap()
        let delete = item(app, "delete-hand")
        for _ in 0..<12 where !(delete.exists && delete.isHittable) { app.swipeUp() }
        XCTAssertTrue(delete.exists, "A hand's screen ends with a way to delete it")
        attach(app, "delete-hand")
        delete.tap()
        let confirm = app.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Deleting asks first")
        confirm.tap()
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10), "Deleting returns to the list")
        sleep(1)
        XCTAssertFalse(row.exists, "The hand is gone from the list")
        // From the list itself, a swipe the other way from the one that switches it off.
        app.buttons["add-hand"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Slip")
        sleep(1)
        back(app)
        let slip = item(app, "list-hand-Slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 10))
        sleep(1)
        slip.swipeLeft()
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(slip.waitForNonExistence(timeout: 5), "Swiping a hand to the left deletes it")
    }

    @MainActor
    func testAHandThatCannotBeMadeSaysWhy() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Thompson & Maloney"].waitForExistence(timeout: 10), "Hand Lists should open")
        sleep(1)
        reveal(app, app.buttons["new-set"])
        app.buttons["new-set"].tap()
        XCTAssertTrue(app.buttons["add-hand"].waitForExistence(timeout: 10))
        app.buttons["add-hand"].tap()
        let name = app.textFields["hand-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Dragons")
        // Four pungs of dragons, when there are three dragons, and any pair.
        let pung = item(app, "add-0-pung")
        reveal(app, pung)
        pung.tap()
        let save = app.buttons["part-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        for id in ["pick-dragon", "part-count"] {
            let control = item(app, id)
            reveal(app, control, top: Self.underThePart)
            if id == "part-count" {
                let more = app.buttons.matching(NSPredicate(format: "label == 'Increment' OR identifier ENDSWITH 'Increment'")).firstMatch
                XCTAssertTrue(more.waitForExistence(timeout: 5), "How many of them has a button to count up")
                for _ in 0..<3 { more.tap() }
            } else {
                control.tap()
            }
        }
        save.tap()
        let pair = item(app, "add-0-pair")
        reveal(app, pair)
        pair.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        let any = item(app, "pick-any")
        reveal(app, any, top: Self.underThePart)
        any.tap()
        save.tap()
        // Fourteen tiles, but no hand can hold them: the screen says so, and why.
        let count = item(app, "tile-count-0")
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertTrue(count.label.contains("no hand can hold"), "Found \(count.label)")
        let why = item(app, "hand-impossible")
        reveal(app, why)
        XCTAssertTrue(why.exists, "Where the example would be, the hand says it cannot be made")
        XCTAssertTrue(why.label.contains("3 different tiles"), "and names the part that asks too much; found \(why.label)")
        attach(app, "hand-impossible")
        for _ in 0..<4 where !item(app, "hand-problem").exists { app.swipeDown() }
        XCTAssertTrue(item(app, "hand-problem").exists, "The hand is not one that can be played")
        XCTAssertFalse(item(app, "hand-ready").exists)
    }

    @MainActor
    func testAListPastedAsTextJoinsTheLibrary() {
        let app = launch("--sheet", "handSets", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Thompson & Maloney"].waitForExistence(timeout: 10), "Hand Lists should open")
        sleep(1)
        // The button is at the foot of the screen, below the lists the game comes with: on a
        // short sheet it is not there until it is scrolled to.
        reveal(app, app.buttons["paste-set"])
        app.buttons["paste-set"].tap()
        let text = item(app, "paste-text")
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        text.tap()
        text.typeText("Hand: Odd\nTiles: pung wibble\n")
        app.buttons["paste-add"].tap()
        let problem = item(app, "paste-problem")
        XCTAssertTrue(problem.waitForExistence(timeout: 5), "Text that cannot be read says what is wrong")
        XCTAssertTrue(problem.label.contains("Line 2") && problem.label.contains("wibble"), "and on which line; found \(problem.label)")
        attach(app, "paste-problem")
        // Put right, it is added and opens.
        text.tap()
        text.typeText("\nMahjong Atlas hand list\nName: Club\nHand: Knitting\nTiles: 7 knitted pairs A B\nScore hongkong: 6\n")
        XCTAssertTrue(problem.exists)
        // The bad lines are still there: clear and type the good ones alone.
        text.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 3) { app.menuItems["Select All"].tap() }
        text.typeText("Mahjong Atlas hand list\nName: Club\nHand: Knitting\nTiles: 7 knitted pairs A B\nScore hongkong: 6\n")
        app.buttons["paste-add"].tap()
        XCTAssertTrue(app.textFields["set-name"].waitForExistence(timeout: 10), "A list that reads is added and opened")
        XCTAssertEqual(app.textFields["set-name"].value as? String, "Club")
        XCTAssertTrue(app.staticTexts["Knitting"].exists)
        attach(app, "paste-added")
    }

    @MainActor
    func testNewGameOffersHandListsForTheRulesChosen() {
        let app = launch("--sheet", "newGame", "--rules", "australian", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        let scoring = item(app, "australian-scoring")
        reveal(app, scoring)
        XCTAssertTrue(scoring.exists, "The Australian game offers a choice of scoring")
        let set = app.switches["hand-set-thompson-maloney"]
        reveal(app, set)
        XCTAssertTrue(set.exists, "New Game shows the lists with hands for these rules")
        XCTAssertFalse(app.switches["hand-set-own"].exists, "The sheet's own hands are a row only once a list is added")
        XCTAssertFalse(app.switches["hand-set-australian-sheet"].exists, "The sheet as a list is not offered: the game plays it already")
        XCTAssertTrue(app.switches["hand-set-u3a-social"].exists, "The club's house rules are offered beside it")
        XCTAssertTrue(app.switches["hand-set-scoring-games"].exists, "And the long Australian list")
        attach(app, "new-game-hand-lists")
        set.switches.firstMatch.exists ? set.switches.firstMatch.tap() : set.tap()
        XCTAssertTrue(app.switches["hand-set-own"].waitForExistence(timeout: 5), "With a list on, the sheet's own hands can be ordered against it or left out")
        XCTAssertTrue(app.buttons["Move Thompson & Maloney down"].exists)
        attach(app, "new-game-hand-lists-on")
        // Dealing plays from the sheet with the list's hands on it.
        app.buttons["Deal"].tap()
        XCTAssertTrue(handTiles(app).firstMatch.waitForExistence(timeout: 10), "Deal should start the game")
        attach(app, "australian-with-set-table")
    }

    @MainActor
    func testHandListsOpenFromNewGameDownToAHand() {
        let app = launch("--sheet", "newGame", "--rules", "australian", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        let manage = item(app, "manage-hand-sets")
        reveal(app, manage)
        manage.tap()
        let list = app.staticTexts["Thompson & Maloney"]
        XCTAssertTrue(list.waitForExistence(timeout: 10), "New Game leads to Hand Lists")
        sleep(1)
        list.tap()
        let hand = item(app, "list-hand-Unique Wonder")
        XCTAssertTrue(hand.waitForExistence(timeout: 10), "A list opens from there")
        sleep(1)
        hand.tap()
        XCTAssertTrue(app.buttons["another-example-0"].waitForExistence(timeout: 10), "and a hand of it opens on top")
        // And back out, a screen at a time, to New Game.
        for _ in 0..<3 {
            sleep(1)
            back(app)
        }
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 10), "Going back three times returns to New Game")
    }

    @MainActor
    func testAnAustralianGameWithTheListAddedShowsItsHandsAndPlaysThrough() {
        var app = launch("--demo", "australian", "--seed", "8", "--sets", "thompson-maloney,own", "--values", "250", "--sheet", "reference")
        let values = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'With sets claimed'")).firstMatch
        XCTAssertTrue(app.staticTexts["Winning Hands"].waitForExistence(timeout: 10))
        // On a taller sheet the row is a little way down.
        for _ in 0..<3 where !values.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(values.exists, "Winning Hands should open on the sheet with its values")
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Unique Wonder'")).firstMatch
        for _ in 0..<4 where !first.exists { app.swipeUp() }
        XCTAssertTrue(first.exists, "The list's hands lead the sheet")
        attach(app, "australian-sheet-with-set")
        app.terminate()
        app = launch("--demo", "australian", "--seed", "8", "--sets", "thompson-maloney,own", "--values", "250", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 240), "The hand should play to a result")
        attach(app, "australian-with-set-result")
    }

    /// Chooses an option of a New Game picker, which opens as a menu.
    @MainActor
    private func choose(_ app: XCUIApplication, _ picker: String, _ option: String) {
        let control = item(app, picker)
        // Given a moment to arrive before going to look for it: the form fills in as it opens,
        // and scrolling at once would carry a control near the top out of reach.
        if !control.waitForExistence(timeout: 3) { reveal(app, control) }
        reveal(app, control)
        XCTAssertTrue(control.waitForExistence(timeout: 5), "\(picker) should be offered")
        control.tap()
        // An option may say more after its amount: what it is for fishing, or that a list suggests it.
        let choice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", option)).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "\(picker) should offer \(option)")
        choice.tap()
    }

    /// Waits for the note under the minimum to say something.
    @MainActor
    private func minimumNote(_ app: XCUIApplication, says words: String) -> Bool {
        let note = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'table-minimum-note' AND label CONTAINS %@", words)).firstMatch
        return note.waitForExistence(timeout: 10)
    }

    @MainActor
    func testNewGameSetsWhatAHandMustBeWorthToGoOut() {
        var app = launch("--sheet", "newGame", "--rules", "australian", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        XCTAssertTrue(item(app, "australian-scoring").waitForExistence(timeout: 5))
        // Whatever was last played, start from the flat count.
        choose(app, "australian-scoring", "Flat: every hand the same")
        XCTAssertFalse(item(app, "table-minimum").exists, "In the flat count every hand is worth the same, so there is no minimum to set")
        choose(app, "australian-scoring", "By value: each hand its own")
        // The sheet as it comes: every hand is worth the same, so there is no amount to offer.
        reveal(app, item(app, "table-minimum"))
        XCTAssertTrue(minimumNote(app, says: "worth the same"), "With nothing to tell hands apart there is no minimum to set")
        XCTAssertFalse(item(app, "table-minimum").isEnabled)
        attach(app, "new-game-minimum-nothing")
        // With the book's list and the club's above it, the amounts are the hands' values,
        // and the club's own is marked.
        for list in ["hand-set-thompson-maloney", "hand-set-u3a-social"] {
            let row = app.switches[list]
            reveal(app, row)
            row.switches.firstMatch.exists ? row.switches.firstMatch.tap() : row.tap()
        }
        // The picker is back up the form, above the lists.
        let picker = item(app, "table-minimum")
        let window = app.windows.firstMatch
        // Clear of the bar at the head of the sheet, which on an iPad is some way down the screen.
        let bar = app.buttons["Cancel"].exists ? app.buttons["Cancel"].frame.maxY + 24 : 120
        for _ in 0..<16 where !picker.exists || picker.frame.minY < bar {
            let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
            let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        // An amount left from an earlier game comes back with the lists; start from none.
        choose(app, "table-minimum", "No minimum")
        XCTAssertTrue(minimumNote(app, says: "suggests 1,000"), "A list's suggestion is said before anything is chosen")
        choose(app, "table-minimum", "1,000 points · fishing 400 · suggested")
        XCTAssertTrue(minimumNote(app, says: "left out of the game"), "The hands worth less are said to be left out")
        XCTAssertTrue(minimumNote(app, says: "played concealed"))
        XCTAssertTrue(minimumNote(app, says: "400 for fishing"), "The amount is given as clubs word it too")
        XCTAssertTrue(minimumNote(app, says: "Suggested by the U3A Social House Rules list"))
        XCTAssertTrue(app.buttons["Deal"].isEnabled)
        attach(app, "new-game-minimum")
        app.terminate()

        // The list that suggests it says so where the list is read.
        app = launch("--sheet", "handSets", "--open-set", "u3a-social", "--fresh-sets")
        let suggested = item(app, "set-minimum-australian")
        XCTAssertTrue(suggested.waitForExistence(timeout: 10), "The club's list shows the minimum it suggests")
        attach(app, "hand-list-suggested-minimum")
        app.terminate()

        // The British game and the American card have one too, in their own amounts.
        app = launch("--sheet", "newGame", "--rules", "british", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        choose(app, "table-minimum", "500 points")
        XCTAssertTrue(minimumNote(app, says: "whole score"))
        attach(app, "new-game-minimum-british")
        app.terminate()
        app = launch("--sheet", "newGame", "--rules", "american", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        choose(app, "table-minimum", "35 points")
        XCTAssertTrue(minimumNote(app, says: "lines in play"))
        attach(app, "new-game-minimum-american")
        app.terminate()
        // The rules with a minimum of their own keep their switch, and have no amount to choose.
        app = launch("--sheet", "newGame", "--rules", "hongKong", "--fresh-sets")
        XCTAssertTrue(app.buttons["Deal"].waitForExistence(timeout: 5))
        let relaxed = app.switches["Relaxed scoring"]
        reveal(app, relaxed)
        XCTAssertTrue(relaxed.exists)
        XCTAssertFalse(item(app, "table-minimum").exists)
    }

    @MainActor
    func testAGameWithAMinimumShowsTheSheetAsItIsPlayed() {
        var app = launch("--demo", "australian", "--seed", "8", "--sets", "thompson-maloney", "--values", "250", "--minimum", "1000",
                         "--sheet", "reference")
        XCTAssertTrue(app.staticTexts["Winning Hands"].waitForExistence(timeout: 10))
        let needs = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'To go out'")).firstMatch
        for _ in 0..<3 where !needs.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(needs.exists, "Winning Hands should say what a hand needs to go out")
        attach(app, "australian-sheet-with-minimum")
        app.terminate()
        // The computer players keep to it, and the hand plays through.
        app = launch("--demo", "australian", "--seed", "8", "--sets", "thompson-maloney", "--values", "250", "--minimum", "1000",
                     "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 240), "The hand should play to a result")
        attach(app, "australian-with-minimum-result")
        app.terminate()
        app = launch("--demo", "american", "--seed", "4", "--minimum", "35", "--sheet", "reference")
        let note = item(app, "card-minimum-note")
        XCTAssertTrue(note.waitForExistence(timeout: 10), "The card should say which lines are left off")
        attach(app, "american-card-with-minimum")
    }

    @MainActor
    func testTheLongAustralianListOpensAndPlays() {
        // The list opens with its hands drawn in tiles.
        var app = launch("--sheet", "handSets", "--open-set", "scoring-games", "--fresh-sets")
        XCTAssertTrue(app.staticTexts["Chicken Hand"].waitForExistence(timeout: 15), "The list should open on its first hand")
        XCTAssertTrue(app.staticTexts["245 hands"].exists || app.staticTexts["245 HANDS"].exists, "It says how many hands it holds")
        attach(app, "scoring-games-list")
        app.terminate()
        // Played by itself, without the sheet's own hands, the sheet is the list's.
        app = launch("--demo", "australian", "--seed", "8", "--sets", "scoring-games", "--values", "250", "--sheet", "reference")
        XCTAssertTrue(app.staticTexts["Winning Hands"].waitForExistence(timeout: 15))
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Chicken Hand'")).firstMatch
        for _ in 0..<6 where !first.exists { app.swipeUp() }
        XCTAssertTrue(first.exists, "Winning Hands should list the hands of the list")
        attach(app, "scoring-games-sheet")
        app.terminate()
        // The computer players play a hand from it to a result.
        app = launch("--demo", "australian", "--seed", "8", "--sets", "scoring-games", "--values", "250", "--autoplay", "--fast")
        XCTAssertTrue(app.buttons["Next Hand"].waitForExistence(timeout: 240), "The hand should play to a result")
        attach(app, "scoring-games-result")
    }

    @MainActor
    func testAnAddedHandIsListedInAGameWithNoSheetOfItsOwn() {
        let app = launch("--demo", "hongKong", "--seed", "3", "--sample-set", "--sets", "sample-set", "--sheet", "reference")
        let row = app.staticTexts["Windy Ones"]
        for _ in 0..<30 where !row.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(row.exists, "Winning Hands should list the hands added to the game")
        attach(app, "hong-kong-added-hands")
    }

    @MainActor
    private func launch(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        // Muted, so a test run does not play through the Mac's speakers.
        app.launchArguments = arguments + ["--mute"]
        app.launch()
        return app
    }

    @MainActor
    private func handTiles(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "hand-tile")
    }

    @MainActor
    private func discardArea(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "discard-area").firstMatch
    }

    @MainActor
    private func button(_ app: XCUIApplication, _ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    @MainActor
    private func labels(_ query: XCUIElementQuery) -> [String] {
        query.allElementsBoundByIndex.map(\.label)
    }

    @MainActor
    private func waitForCount(_ query: XCUIElementQuery, _ count: Int, timeout: TimeInterval = 10) {
        let reached = expectation(for: NSPredicate(format: "count == %d", count), evaluatedWith: query)
        wait(for: [reached], timeout: timeout)
    }

    /// Every tile in the hand must be fully inside the window, in whatever orientation.
    /// The hand may change while it is being measured (the coach is playing), so a tile that has
    /// just left the hand is skipped rather than treated as a failure.
    @MainActor
    private func assertHandIsOnScreen(_ app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        var checked = 0
        for tile in handTiles(app).allElementsBoundByIndex where tile.exists {
            let frame = tile.frame
            guard !frame.isEmpty else { continue }
            XCTAssertTrue(window.contains(frame), "A hand tile is off screen: \(frame) in \(window)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 0, "No hand tiles were found")
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
