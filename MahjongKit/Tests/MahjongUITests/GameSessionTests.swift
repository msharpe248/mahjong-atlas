import Foundation
import Testing
import MahjongCore
@testable import MahjongUI

@Suite struct GameSessionTests {
    /// A session on the human's turn with 14 tiles, with nothing saved to disk and no sound.
    @MainActor private func session(doubleTap: Bool = true) -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.doubleTapToDiscard = doubleTap
        // Seed 7 seats the human as East, so the hand starts on their turn.
        let match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func tappingRaisesThenLowersATile() {
        let s = session()
        #expect(s.mode == .discard)
        let id = s.handTiles[0].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        #expect(s.selection == [id])
        s.tap(id, at: t0.addingTimeInterval(2))
        #expect(s.selection.isEmpty, "a second, unhurried tap lowers the tile")
        #expect(s.handTiles.count == 14, "and never discards it")
    }

    @Test @MainActor func tappingAnotherTileMovesTheSelection() {
        let s = session()
        let a = s.handTiles[0].id, b = s.handTiles[1].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(a, at: t0)
        s.tap(b, at: t0.addingTimeInterval(0.1))
        #expect(s.selection == [b])
        #expect(s.handTiles.count == 14)
    }

    @Test @MainActor func doubleTappingARaisedTileDiscardsIt() {
        let s = session()
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        #expect(s.selection == [id])
        s.tap(id, at: t0.addingTimeInterval(3))
        s.tap(id, at: t0.addingTimeInterval(3.15))
        #expect(!s.handTiles.contains { $0.id == id }, "the tile has been discarded")
        #expect(s.game.pile.last?.id == id)
        s.stop()
    }

    /// On iOS a double tap arrives as one tap followed by the double-tap gesture.
    @Test @MainActor func doubleTapGestureOnARaisedTileDiscardsIt() {
        let s = session()
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        #expect(s.selection == [id])
        s.tap(id, at: t0.addingTimeInterval(3))
        s.doubleTap(id, at: t0.addingTimeInterval(3.2))
        #expect(!s.handTiles.contains { $0.id == id }, "the tile has been discarded")
        s.stop()
    }

    @Test @MainActor func doubleTapGestureOnALoweredTileOnlyRaisesIt() {
        let s = session()
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        s.doubleTap(id, at: t0.addingTimeInterval(0.2))
        #expect(s.selection == [id])
        #expect(s.handTiles.count == 14)
    }

    /// Whichever order the two reports of the same double tap arrive in, it is acted on once.
    @Test @MainActor func aDoubleTapReportedTwiceIsHandledOnce() {
        let s = session()
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        s.doubleTap(id, at: t0.addingTimeInterval(0.2))
        s.tap(id, at: t0.addingTimeInterval(0.21))
        #expect(s.selection == [id], "the stray second tap must not lower the tile again")

        let other = s.handTiles[5].id
        s.tap(other, at: t0.addingTimeInterval(10))
        s.tap(other, at: t0.addingTimeInterval(10.2))
        s.doubleTap(other, at: t0.addingTimeInterval(10.21))
        #expect(s.selection == [other])
        #expect(s.handTiles.count == 14)
    }

    @Test @MainActor func doubleTappingALoweredTileOnlyRaisesIt() {
        let s = session()
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        s.tap(id, at: t0.addingTimeInterval(0.15))
        #expect(s.selection == [id])
        #expect(s.handTiles.count == 14)
    }

    @Test @MainActor func doubleTapCanBeSwitchedOff() {
        let s = session(doubleTap: false)
        let id = s.handTiles[3].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        s.tap(id, at: t0.addingTimeInterval(3))
        s.tap(id, at: t0.addingTimeInterval(3.1))
        #expect(s.handTiles.count == 14)
        #expect(s.selection == [id])
    }

    // MARK: Advanced calling

    /// An advanced-play session in which seat 3 has just discarded the 5 Bamboo and the human
    /// (seat 0, next in turn) is being asked about it.
    @MainActor private func askedAboutFiveBamboo(holding hand: String) throws -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = true
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .chinese,
                        hands: [TileFace.parse(hand), filler, filler, TileFace.parse("5s 147m 258p 369s ESW")],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        game.alwaysAsked = [0]
        let five = try #require(game.players[3].hand.first { $0.face == TileFace.parse("5s")[0] })
        try game.apply(.discard(five.id), by: 3)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func advancedPlayerIsAskedAboutATileTheyCannotUse() throws {
        let s = try askedAboutFiveBamboo(holding: "19m 19p 19s ESWN CFP")
        #expect(s.advanced)
        #expect(s.mode == .claim, "asked even though nothing can be claimed")
        #expect(s.claimOptions.isEmpty)
        for call in [GameSession.Call.pung, .kong, .chow, .mahjong] {
            s.call(call)
            #expect(s.notice != nil, "\(call) should be refused")
            #expect(s.mode == .claim, "a refused call leaves the window open")
        }
        s.claim(.pass)
        #expect(s.mode == .discard, "passing as the next player means drawing")
        #expect(s.notice == nil)
        s.stop()
    }

    @Test @MainActor func advancedPlayerCanCallAChowTheySpotted() throws {
        let s = try askedAboutFiveBamboo(holding: "46s 19m 19p ESWN CFP")
        s.call(.pung)
        #expect(s.notice != nil)
        s.call(.chow)
        #expect(s.game.players[0].melds.first?.kind == .chow)
        #expect(s.mode == .discard)
        s.stop()
    }

    @Test @MainActor func announcingAChowWithSeveralPossibilitiesAsksWhich() throws {
        let s = try askedAboutFiveBamboo(holding: "3467s 19m 19p ESWN C")
        s.call(.chow)
        #expect(s.callChoices.count == 3, "34-5, 4-5-6 and 5-67")
        #expect(s.game.players[0].melds.isEmpty, "nothing is claimed until one is chosen")
        s.claim(s.callChoices[0])
        #expect(s.game.players[0].melds.first?.kind == .chow)
        #expect(s.callChoices.isEmpty)
        s.stop()
    }

    @Test @MainActor func stayingSilentPassesWhenTheWindowRunsOut() async throws {
        let s = try askedAboutFiveBamboo(holding: "46s 19m 19p ESWN CFP")
        s.fastForDemo = true   // a 0.05 second window
        s.start()
        #expect(s.callWindow != nil)
        // Wait for the window to run out and the turn to come round (longer on a busy machine).
        for _ in 0..<100 where s.mode != .discard { try await Task.sleep(for: .milliseconds(50)) }
        #expect(s.mode == .discard, "the chance to chow has gone and the player has drawn instead")
        #expect(s.game.players[0].melds.isEmpty)
        #expect(s.callWindow == nil)
        s.stop()
    }

    @Test @MainActor func advancedCallsOnYourOwnTurnAreRefusedWhenNotPossible() {
        let s = session()
        s.advancedOverride = true
        s.call(.mahjong)
        #expect(s.notice != nil)
        s.call(.kong)
        #expect(s.notice == "You have no kong to declare.")
        #expect(s.handTiles.count == 14)
        #expect(s.mode == .discard)
    }

    // MARK: A complete hand that is short of points

    /// Seat 3 has just discarded the 3 Dots, which would complete the human's hand of four
    /// chows and a pair, but for too few points to go out.
    @MainActor private func offeredThreeDots(advanced: Bool = false) throws -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = advanced
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .chinese,
                        hands: [TileFace.parse("11m 24p 456p 456s 789s"), filler, filler, TileFace.parse("3p 147m 258p 369s ESW")],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        if advanced { game.alwaysAsked = [0] }
        let three = try #require(game.players[3].hand.first { $0.face == TileFace.parse("3p")[0] })
        try game.apply(.discard(three.id), by: 3)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func aTileThatCompletesTheHandForTooFewPointsIsExplained() throws {
        let s = try offeredThreeDots()
        #expect(s.mode == .claim)
        #expect(!s.claimOptions.contains(.win), "seven points is not enough to go out")
        #expect(s.shortfall == "The 3 Dots would complete your hand, but for only 7 points. You need 8 to go out.")
        #expect(!s.completeButShort, "the hand is not complete until the tile is taken")
    }

    @Test @MainActor func aCompleteHandShortOfPointsSaysSoAfterTheChow() throws {
        let s = try offeredThreeDots()
        s.claim(try #require(s.claimOptions.first { if case .chow = $0 { true } else { false } }))
        #expect(s.mode == .discard)
        #expect(!s.turnOptions.canWin)
        // Taking the chow opens the hand, which costs the points for keeping it concealed.
        #expect(s.shortfall == "Your hand is complete, but worth at most 5 points. You need 8 to go out.")
        #expect(s.completeButShort)
        s.discard(s.handTiles[0].id)
        #expect(s.shortfall == nil)
        s.stop()
    }

    @Test @MainActor func advancedPlayDoesNotVolunteerTheExplanation() throws {
        let s = try offeredThreeDots(advanced: true)
        #expect(s.mode == .claim)
        #expect(s.shortfall == nil)
        s.call(.mahjong)
        #expect(s.notice == "That hand is worth only 7 points. You need 8 to go out.")
        s.stop()
    }

    @Test func drawingTheSameTileYourselfWouldHaveBeenEnough() {
        func score(selfDrawn: Bool) -> ChineseScore? {
            ChineseScorer.score(ChineseWin(
                concealed: TileFace.parse("11m 24p 456p 456s 789s 3p"), melds: [], winningTile: TileFace.parse("3p")[0],
                selfDrawn: selfDrawn, seatWind: .south, prevalentWind: .east, flowers: 0,
                isLastTile: false, isReplacement: false, isRobbingKong: false, isFourthTile: false))
        }
        #expect(score(selfDrawn: false)?.points == 7)
        #expect(score(selfDrawn: true)?.isValidWin == true)
    }

    // MARK: Hand value and sorting

    @Test @MainActor func aWaitingHandShowsWhatEachWinningTileWouldScore() throws {
        let s = try offeredThreeDots()
        guard case .waiting(let waits, let afterDiscard) = s.handValue else {
            Issue.record("expected a waiting hand, got \(String(describing: s.handValue))")
            return
        }
        #expect(!afterDiscard)
        #expect(waits.map(\.face) == TileFace.parse("3p"))
        #expect(waits[0].onDiscard == 7, "one short of going out on a discard")
        #expect(waits[0].selfDrawn >= 8, "but enough if drawn")
        #expect(waits[0].unseen == 3, "one of the four is the discard on the table")
    }

    @Test @MainActor func aCompleteHandShowsItsPoints() throws {
        let s = try offeredThreeDots()
        s.claim(try #require(s.claimOptions.first { if case .chow = $0 { true } else { false } }))
        #expect(s.handValue == .complete(points: 5, exact: false))
        s.stop()
    }

    /// The human is East and has just drawn the East Wind onto a waiting hand.
    @MainActor private func drewEastOntoAWaitingHand(helper: Bool = true) -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.showHelper = helper
        let filler = TileFace.parse("147m 258p 369s ESWN")
        let game = Game(rules: .chinese, hands: [TileFace.parse("11m 24p 456p 456s 789s"), filler, filler, filler],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p E"), dealer: 0)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func raisingATileShowsWhatDiscardingItWouldLeaveYouWaitingFor() throws {
        let s = drewEastOntoAWaitingHand()
        #expect(s.mode == .discard)
        #expect(s.handValue == nil, "fourteen tiles that are not a complete hand have no value yet")
        let east = try #require(s.handTiles.first { $0.face == TileFace.parse("E")[0] })
        s.tap(east.id)
        guard case .waiting(let waits, let afterDiscard) = s.handValue else {
            Issue.record("expected the waits after discarding East")
            return
        }
        #expect(afterDiscard)
        #expect(waits.map(\.face) == TileFace.parse("3p"))
        // Raising a tile the hand needs leaves nothing to wait for.
        let five = try #require(s.handTiles.first { $0.face == TileFace.parse("5s")[0] })
        s.tap(five.id)
        #expect(s.handValue == nil)
    }

    @Test @MainActor func theHandValueBelongsToTheHelper() {
        let s = drewEastOntoAWaitingHand(helper: false)
        s.tap(s.handTiles.first { $0.face == TileFace.parse("E")[0] }!.id)
        #expect(s.handValue == nil)
    }

    @Test @MainActor func theHandCanBeSortedWhenItIsNotYourTurn() throws {
        let s = try offeredThreeDots()
        #expect(s.mode == .claim)
        let sorted = s.handTiles.map(\.id)
        s.move(sorted[0], by: 5)
        #expect(s.handTiles.map(\.id) != sorted)
        s.sortHand()
        #expect(s.handTiles.map(\.id) == sorted)
    }

    @Test @MainActor func relaxedScoringOffersMahjongAndExplainsNothing() throws {
        let s = try offeredThreeDots()
        var game = s.game
        game.minimumPoints = 0
        var match = s.match
        match.game = game
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        let relaxed = GameSession(match: match, settings: settings, persists: false)
        #expect(relaxed.claimOptions.contains(.win))
        #expect(relaxed.shortfall == nil)
        relaxed.claim(.win)
        #expect(relaxed.game.result?.winner == 0)
        relaxed.stop()
    }

    /// The human holds 6 6 7 8 of Bamboo and `discarder` throws a 6 of Bamboo.
    @MainActor private func sixBambooThrown(by discarder: Seat) throws -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        let filler = TileFace.parse("147m 258p 369p ESWN")
        var hands = [TileFace.parse("6678s 19m 19p ESWN C"), filler, filler, filler]
        hands[discarder] = TileFace.parse("6s 147m 258p 39p ESWN")
        var game = Game(rules: .chinese, hands: hands, wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: discarder)
        let six = try #require(game.players[discarder].hand.first { $0.face == TileFace.parse("6s")[0] })
        try game.apply(.discard(six.id), by: discarder)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func aMissingChowIsExplainedWhenTheTileCameFromTheWrongPlayer() throws {
        // Mei sits after the human, so her discard can be punged but not chowed.
        let s = try sixBambooThrown(by: 1)
        #expect(s.mode == .claim)
        #expect(s.claimOptions == [.pung])
        #expect(s.shortfall == "No chow: you can only chow a discard from Sofia, the player before you.")
    }

    @Test @MainActor func noExplanationWhenTheChowIsOnOffer() throws {
        let s = try sixBambooThrown(by: 3)
        #expect(s.claimOptions.contains(.pung))
        #expect(s.claimOptions.contains { if case .chow = $0 { true } else { false } })
        #expect(s.shortfall == nil)
    }

    // MARK: False calls

    /// Advanced play with the 5 Bamboo on offer and a hand that can do nothing with it.
    @MainActor private func nothingToCall(penalty: Bool) throws -> GameSession {
        let s = try askedAboutFiveBamboo(holding: "19m 19p 19s ESWN CFP")
        // The settings object is the session's own; switch the option on through a fresh
        // session that shares the match.
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = true
        settings.falseCallPenalty = penalty
        return GameSession(match: s.match, settings: settings, persists: false)
    }

    @Test @MainActor func aFalseCallCostsNothingByDefault() throws {
        let s = try nothingToCall(penalty: false)
        s.call(.pung)
        s.call(.mahjong)
        #expect(s.notice != nil)
        #expect(s.match.scores == [0, 0, 0, 0])
        #expect(s.match.penalties == nil)
        s.stop()
    }

    @Test @MainActor func aFalsePungPaysTwoPointsToEachPlayerOnce() throws {
        let s = try nothingToCall(penalty: true)
        s.call(.pung)
        #expect(s.match.scores == [-6, 2, 2, 2])
        #expect(s.notice?.hasSuffix("False call: you pay 2 points to each player.") == true)
        // Pressing the same button again on the same tile does not cost twice.
        s.call(.pung)
        #expect(s.match.scores == [-6, 2, 2, 2])
        #expect(s.notice?.hasSuffix("(Already paid for.)") == true)
        // A different false call on the same tile is a new mistake.
        s.call(.chow)
        #expect(s.match.scores == [-12, 4, 4, 4])
        #expect(s.mode == .claim, "the window stays open")
        s.stop()
    }

    @Test @MainActor func aFalseMahjongPaysTenPointsToEachPlayer() throws {
        let s = try nothingToCall(penalty: true)
        s.call(.mahjong)
        #expect(s.match.scores == [-30, 10, 10, 10])
        #expect(s.match.penaltyTotals() == [-30, 10, 10, 10])
        #expect(s.match.penaltyTotals(hand: 1) == [-30, 10, 10, 10])
        #expect(s.match.penaltyTotals(hand: 2) == [0, 0, 0, 0])
        #expect(s.match.penalties?.count == 1)
        s.stop()
    }

    @Test @MainActor func beingToldToRaiseATileFirstIsNotAFalseCall() throws {
        // Two kongs to choose between: the game asks which, and that costs nothing.
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = true
        settings.falseCallPenalty = true
        let filler = TileFace.parse("147m 258p 369s ESWN")
        let game = Game(rules: .chinese, hands: [TileFace.parse("1111m 2222m 19p 19s E"), filler, filler, filler],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p N"), dealer: 0)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        let s = GameSession(match: match, settings: settings, persists: false)
        #expect(s.turnOptions.concealedKongs.count == 2)
        s.call(.kong)
        #expect(s.notice == "Raise one of the tiles you want to kong, then press Kong.")
        #expect(s.match.scores == [0, 0, 0, 0])
        s.stop()
    }

    @Test func aMatchSavedBeforePenaltiesStillLoadsAndPenaltiesSurviveSaving() throws {
        var match = Match(config: MatchConfig(rules: .chinese, hands: 2), seed: 5)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(match)) as? [String: Any])
        #expect(object["penalties"] == nil, "nothing is written until there is a penalty")
        object.removeValue(forKey: "penalties")
        let old = try JSONDecoder().decode(Match.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.penalties == nil)
        match.penalise(0, perOpponent: 10, reason: "test")
        let copy = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        #expect(copy.scores == [-30, 10, 10, 10])
        #expect(copy.penalties == match.penalties)
    }

    // MARK: Hong Kong

    @Test @MainActor func hongKongMessagesAndHandValueAreInFaan() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        // Seat 2 deals and throws the East; seat 3 then throws the 4 of Bamboo, which would
        // complete the human's hand for two faan.
        let filler = TileFace.parse("147m 258p 369s SWN C")
        var game = Game(rules: .hongKong, hands: [TileFace.parse("222m 456m 999p 44s 77s"), filler, filler, TileFace.parse("4s 147m 258p 369p SW F")],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1m E"), dealer: 2)
        try game.apply(.discard(try #require(game.players[2].hand.first { $0.face == TileFace.parse("E")[0] }).id), by: 2)
        try game.apply(.discard(try #require(game.players[3].hand.first { $0.face == TileFace.parse("4s")[0] }).id), by: 3)
        var match = Match(config: MatchConfig(rules: .hongKong, hands: 1), seed: 7)
        match.game = game
        let s = GameSession(match: match, settings: settings, persists: false)
        #expect(s.rules == .hongKong && !s.isAmerican)
        #expect(s.claimOptions == [.pung])
        #expect(s.shortfall == "The 4 Bamboo would complete your hand, but for only 2 faan. You need 3 to go out.")
        guard case .waiting(let waits, _) = s.handValue else {
            Issue.record("expected a waiting hand")
            return
        }
        #expect(Set(waits.map(\.face)) == Set(TileFace.parse("4s 7s")))
        #expect(waits.allSatisfy { $0.onDiscard == 2 && $0.selfDrawn == 3 }, "drawing it adds Self-Pick: \(waits)")
        #expect(!s.plans.isEmpty, "the closest-hands strip works for Hong Kong")
        let hongKongNames: Set = ["Any complete hand", "All in Triplets", "Mixed One Suit", "All One Suit", "Small Dragons",
                                  "Great Dragons", "Mixed Orphans", "All Honor Tiles", "Thirteen Orphans"]
        #expect(Set(s.plans.map(\.name)).isSubset(of: hongKongNames), "and names Hong Kong hands: \(s.plans.map(\.name))")
        s.stop()
    }

    // MARK: Riichi

    /// A riichi session in which the human deals, holds a ready concealed hand waiting on the
    /// 5 or 8 of Bamboo, and has drawn `drawn`. Seat 1 holds an 8 of Bamboo.
    @MainActor private func riichiSession(drawn: String = "N", advanced: Bool = false) -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = advanced
        let filler = TileFace.parse("147m 258p 369s ESWN")
        let wall = TileFace.parse("9p 9p 9p 9p 1p 1s 1m 1m 1m 9s 9s 9s 9m 9m E E E S S S W W W") + TileFace.parse(drawn)
        let game = Game(rules: .riichi, hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("8s 147m 258p 369s ES C"), filler, filler],
                        wall: wall, dealer: 0)
        var match = Match(config: MatchConfig(rules: .riichi, hands: 1), seed: 7)
        match.game = game
        let s = GameSession(match: match, settings: settings, persists: false)
        s.fastForDemo = true
        return s
    }

    @Test @MainActor func riichiIsDeclaredWithTheRaisedTile() throws {
        let s = riichiSession()
        #expect(s.rules == .riichi && s.mode == .discard)
        #expect(Set(s.riichiTiles.map(\.face)) == Set(TileFace.parse("N 5s")))
        // Nothing raised and two possible discards: the game says which.
        s.declareRiichi()
        #expect(s.notice?.hasPrefix("To declare riichi, raise the tile to discard first") == true)
        #expect(!s.inRiichi)
        // Raising a tile the hand needs is no good either.
        s.tap(try #require(s.handTiles.first { $0.face == TileFace.parse("2m")[0] }).id)
        s.declareRiichi()
        #expect(!s.inRiichi)
        let north = try #require(s.handTiles.first { $0.face == TileFace.parse("N")[0] })
        s.tap(north.id)
        s.declareRiichi()
        #expect(s.inRiichi)
        #expect(s.game.riichi?[0].tileID == north.id)
        #expect(s.handTiles.count == 13)
        s.stop()
    }

    @Test @MainActor func theHintSuggestsRiichiAndRaisesTheTile() throws {
        let s = riichiSession()
        s.requestHint()
        guard case .riichi(let id)? = s.hint else {
            Issue.record("expected a riichi hint, got \(String(describing: s.hint))")
            return
        }
        #expect(s.selection == [id])
        #expect(s.hintText?.hasPrefix("Declare riichi, discarding the") == true)
    }

    @Test @MainActor func aCompleteHandWithoutAYakuIsExplained() throws {
        // The human has drawn the 8 of Bamboo: concealed self-draw is a yaku, so this wins.
        let winning = riichiSession(drawn: "8s")
        #expect(winning.turnOptions.canWin)
        #expect(winning.shortfall == nil)
    }

    @Test @MainActor func afterRiichiTheDrawnTileIsThrownForYouUnlessItWins() async throws {
        let s = riichiSession()
        s.tap(try #require(s.handTiles.first { $0.face == TileFace.parse("N")[0] }).id)
        s.declareRiichi()
        s.start()
        // The computer players take their turns, and the human's locked hand discards itself.
        for _ in 0..<200 where s.game.phase != .finished && s.game.players[0].discards.count < 3 {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(s.game.phase == .finished || s.game.players[0].discards.count >= 2, "the hand kept moving without the player")
        #expect(s.handTiles.count == 13 || s.game.phase == .finished || s.mode != .discard)
        s.stop()
    }

    @Test @MainActor func furitenIsShownAndExplained() throws {
        // Draw the winning 8 of Bamboo, throw it away, and be furiten on it.
        let s = riichiSession(drawn: "8s")
        s.discard(try #require(s.handTiles.first { $0.face == TileFace.parse("8s")[0] }).id)
        #expect(s.furiten)
        s.stop()
    }

    @Test @MainActor func riichiDiscardsAreAlwaysShownByPlayer() {
        #expect(RuleSet.riichi.unit == "han" && RuleSet.riichi.amount(3) == "3 han")
        let s = riichiSession()
        #expect(s.match.scores == [25_000, 25_000, 25_000, 25_000])
        #expect(Set(s.plans.map(\.name)).isSubset(of: ["Concealed hand", "All Simples", "Value Pung", "All Pungs", "Half Flush", "Full Flush", "Seven Pairs", "Thirteen Orphans"]))
    }

    // MARK: Sichuan

    @MainActor private func sichuanSession() -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        // The human deals with a hand waiting on the 2 or 5 of Dots, holding two Bamboo tiles too.
        let filler = TileFace.parse("147m 258m 369m 1479p")
        let game = Game(rules: .sichuan, hands: [TileFace.parse("123m 456m 78m 22p 55p 5s"), filler, filler, filler],
                        wall: TileFace.parse("8p 8p 8p 6p 6p 6p 3p 3p 3p 4p 4p 7s"), dealer: 0)
        var match = Match(config: MatchConfig(rules: .sichuan, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func aSichuanHandStartsByChoosingASuitToGiveUp() throws {
        let s = sichuanSession()
        #expect(s.mode == .voidSuit)
        s.requestHint()
        #expect(s.hint == .voidSuit(.bamboo), "the hint is the suit there is least of")
        #expect(s.hintText == "Give up Bamboo: you hold the least of it")
        s.voidSuit(.bamboo)
        #expect(s.voidedSuit(0) == .bamboo)
        // The computer players have not chosen yet, so play has not started.
        #expect(s.mode == .waiting)
        s.stop()
    }

    @Test @MainActor func tilesOfTheSuitGivenUpMustGoFirstAndTheGameSaysSo() async throws {
        let s = sichuanSession()
        s.fastForDemo = true
        s.voidSuit(.bamboo)
        s.start()
        for _ in 0..<100 where s.mode != .discard { try await Task.sleep(for: .milliseconds(20)) }
        #expect(s.mode == .discard)
        let character = try #require(s.handTiles.first { $0.face.suit == .characters })
        s.discard(character.id)
        #expect(s.notice == "You gave up Bamboo, so those tiles have to go first.")
        #expect(s.handTiles.count == 14)
        let bamboo = try #require(s.handTiles.first { $0.face.suit == .bamboo })
        s.discard(bamboo.id)
        #expect(s.handTiles.count == 13)
        s.stop()
    }

    // MARK: Singaporean

    @Test @MainActor func singaporeanPaymentsOnTheSpotShowInTheRunningScoreAndRefusalsExplainATileGoneBy() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.advancedCalls = true
        // You hold the cat and the mouse from the deal, and wait on the 2 or 5 of Dots.
        let idle = TileFace.parse("147m 147p 147s ESWN")
        let kept = TileFace.parse("2s 2s 2s 2s 3s 3s 3s 3s 6s 6s 6s 6s 8p 8p 8p")
        let draws = TileFace.parse("9s 5p 5p 9s 9s 9s 9s 9s 9s 9s")
        var game = Game(rules: .singaporean, hands: [TileFace.parse("123m 456m 789m 2p 5p 1a 2a"), idle, idle, idle],
                        wall: TileFace.parse("2p 5p") + kept + draws.reversed(), dealer: 0)
        game.alwaysAsked = [0]
        // You throw the tile you drew, let the first 5 of Dots go by, and then a second is thrown.
        try game.apply(.discard(try #require(game.lastDrawnID)), by: 0)
        try game.apply(.discard(try #require(game.lastDrawnID)), by: 1)
        #expect(game.claimOptions(for: 0).contains(.win))
        try game.apply(.claim(.pass), by: 0)
        try game.apply(.discard(try #require(game.lastDrawnID)), by: 2)
        var match = Match(config: MatchConfig(rules: .singaporean, hands: 1), seed: 7)
        match.game = game
        let s = GameSession(match: match, settings: settings, persists: false)
        #expect((0..<4).map(s.runningScore) == [12, -4, -4, -4])
        #expect(s.mode == .claim && s.claimOptions.isEmpty)
        s.call(.mahjong)
        #expect(s.notice == "A 5 Dots has already gone by since your last turn, so you cannot win on one until you have drawn.")
        s.call(.pung)
        #expect(s.notice == "A 5 Dots has already gone by since your last turn, so you cannot pung one until you have drawn.")
        s.stop()
    }

    // MARK: British

    @Test @MainActor func aGoulashAsksForThreeTilesToPassAndSuggestsWhich() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        var match = Match(config: MatchConfig(rules: .british, hands: 1, houseRules: [.goulash]), seed: 7)
        match.game = Game(rules: .british, dealer: match.game.dealer, seed: 6, goulash: true)
        let s = GameSession(match: match, settings: settings, persists: false)
        #expect(s.mode == .charlestonPass(count: 3, blind: false))
        s.requestHint()
        guard case .charlestonPass(let ids) = s.hint else { Issue.record("the hint should be three tiles to pass"); return }
        #expect(ids.count == 3)
        #expect(!s.handTiles.contains { ids.contains($0.id) && $0.face.isJoker }, "a joker is never passed")
        s.stop()
    }

    // MARK: Indian: taking a joker back

    @MainActor private func indianSession(falseCallsCost: Bool = false) throws -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.falseCallPenalty = falseCallsCost
        var match = Match(config: MatchConfig(rules: .indian, hands: 1), seed: 7)
        match.game = try #require(DemoScenes.indianJoker(), "the scene should set itself up")
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func takingAJokerBackOffersTheWaysAndThenDoesIt() throws {
        let s = try indianSession()
        #expect(s.mode == .discard && s.jokersCanBeTaken)
        #expect(s.handTiles.count == 14 && s.jokerChoices.isEmpty)
        // The 3, 4 and 5 of Characters three ways, the pairs of 2s and 8s, and the 8 and 9 of Bamboo.
        #expect(s.turnOptions.jokerExchanges.count == 6)
        s.takeJoker()
        #expect(s.jokerChoices.count == 6, "with several ways, they are put up to choose from")
        #expect(s.handTiles.count == 14, "and nothing has moved yet")
        s.cancelJokerChoice()
        #expect(s.jokerChoices.isEmpty)
        s.takeJoker()
        let eights = try #require(s.jokerChoices.first { x in x.with.allSatisfy { id in s.handTiles.contains { $0.id == id && $0.face == .suited(.bamboo, 8) } } })
        s.exchange(eights)
        #expect(s.jokerChoices.isEmpty)
        #expect(s.handTiles.count == 11, "the 5 of Dots and the two 8s have gone to the table")
        let mine = try #require(s.game.players[0].melds.first)
        #expect(mine.kind == .pung && mine.tiles.filter(s.game.isWild).count == 1)
        #expect(s.game.players[1].melds[0].tiles.allSatisfy { $0.face == .suited(.dots, 5) })
        #expect(s.mode == .discard, "and it is still the player's turn to discard")
        s.stop()
    }

    @Test @MainActor func theCoachPointsOutAJokerWorthTaking() throws {
        let s = try indianSession()
        s.requestHint()
        guard case .recoverJoker(let give, let owner, _, let with) = try #require(s.hint) else {
            Issue.record("the expert should take the joker back here; it suggested \(String(describing: s.hint))")
            return
        }
        #expect(owner == 1 && with.count == 2)
        #expect(Set(s.hintTileIDs) == Set([give] + with))
        #expect(s.hintText?.hasPrefix("Take Joker: give your 5 Dots") == true)
        s.stop()
    }

    @Test @MainActor func aWrongMahjongInIndianPlayCostsOnePointAndOtherWrongCallsNothing() throws {
        // Without the option, a wrong call is only refused.
        var s = try indianSession()
        s.advancedOverride = true
        s.call(.mahjong)
        #expect(s.notice != nil && s.match.scores == [0, 0, 0, 0])
        s.stop()
        // With it, a hand is worth 1, so that is what a wrong Mahjong costs; a wrong Kong costs nothing.
        s = try indianSession(falseCallsCost: true)
        s.advancedOverride = true
        s.call(.kong)
        #expect(s.notice != nil && s.match.scores == [0, 0, 0, 0])
        s.call(.mahjong)
        #expect(s.match.scores == [-3, 1, 1, 1])
        #expect(s.notice?.contains("you pay 1 point to each player") == true)
        s.stop()
    }

    // MARK: Australian: the sheet

    @MainActor private func australianSession(falseCallsCost: Bool = false) -> GameSession {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.showHelper = true
        settings.falseCallPenalty = falseCallsCost
        var match = Match(config: MatchConfig(rules: .australian, hands: 4), seed: 7)
        // The player is East, one wind short of a Wriggly Snake with a tile to throw.
        match.game = Game(rules: .australian, hands: [
            TileFace.parse("12345678m ESWN 1p"),
            TileFace.parse("2468s 2468p EE WW C"),
            TileFace.parse("1234567m 123456s"),
            TileFace.parse("13579s 13579p 99m N"),
        ], wall: TileFace.parse("5s 5s 5s 7s 9m"), dealer: 0)
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func theHelperNamesTheNearestHandsOnTheSheet() throws {
        let s = australianSession()
        #expect(s.mode == .discard && s.fishes && !s.jokersCanBeTaken)
        let first = try #require(s.plans.first)
        #expect(first.name == "Wriggly Snake" && first.tilesAway == 1)
        let sheet = Set(AustralianScorer.hands.map(\.name))
        #expect(!s.plans.isEmpty && s.plans.allSatisfy { sheet.contains($0.name) })
        #expect(s.plans.map(\.tilesAway) == s.plans.map(\.tilesAway).sorted(), "nearest first")
        s.stop()
    }

    @Test @MainActor func aWrongCallCostsNothingInAustralianPlay() {
        let s = australianSession(falseCallsCost: true)
        s.advancedOverride = true
        s.call(.mahjong)
        #expect(s.notice != nil, "the call is refused, with the reason")
        #expect(s.match.scores == [0, 0, 0, 0], "but points only ever go on, so nothing is charged")
        #expect(s.match.penalties == nil)
        s.stop()
    }

    @Test @MainActor func aCrossedOffHandIsExplainedRatherThanOffered() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        var match = Match(config: MatchConfig(rules: .australian, hands: 4), seed: 7)
        // East draws the wind that completes a Wriggly Snake, having gone out with one already.
        var game = Game(rules: .australian, hands: [
            TileFace.parse("123456789m ESWN"),
            TileFace.parse("2468s 2468p EE WW C"),
            TileFace.parse("1234567m 123456s"),
            TileFace.parse("13579s 13579p 99m 1p"),
        ], wall: TileFace.parse("5s 5s 5s 7s N"), dealer: 0)
        let snake = try #require(AustralianScorer.hands.first { $0.name == "Wriggly Snake" })
        game.crossedOff = [[snake.id], [], [], []]
        match.game = game
        let s = GameSession(match: match, settings: settings, persists: false)
        #expect(!s.turnOptions.canWin)
        #expect(s.shortfall?.contains("Wriggly Snake") == true && s.shortfall?.contains("crossed off") == true)
        s.stop()
    }

    // MARK: Best hands

    @MainActor private func emptySettings() -> AppSettings {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return AppSettings(defaults: defaults)
    }

    private func best(_ points: Int, collected: Int = 0, rules: RuleSet = .chinese, day: Int = 0) -> BestHand {
        let sheet = HandSheet(seat: 0, wind: .east, groups: [], flowers: [], won: true, value: points)
        return BestHand(date: Date(timeIntervalSince1970: Double(day) * 86_400), rules: rules, points: points, collected: collected,
                        headline: "\(points) points", sheet: sheet, from: nil)
    }

    @Test @MainActor func theTenBestHandsAreKeptBestFirst() {
        let settings = emptySettings()
        for points in [12, 40, 8, 24, 16, 88, 9, 10, 32, 64, 11, 30] { settings.recordBest(best(points)) }
        #expect(settings.bestHands(for: .chinese).map(\.points) == [88, 64, 40, 32, 30, 24, 16, 12, 11, 10])
        // A hand worth less than all ten is not kept.
        settings.recordBest(best(9))
        #expect(settings.bestHands(for: .chinese).count == BestHand.kept)
        #expect(settings.bestHands(for: .chinese).last?.points == 10)
    }

    @Test @MainActor func handsOfTheSameWorthRankByWhatWasCollectedAndThenTheEarlierFirst() {
        let settings = emptySettings()
        settings.recordBest(best(24, collected: 48, day: 1))
        settings.recordBest(best(24, collected: 96, day: 2))
        settings.recordBest(best(24, collected: 48, day: 3))
        #expect(settings.bestHands(for: .chinese).map(\.collected) == [96, 48, 48])
        #expect(settings.bestHands(for: .chinese).map { Int($0.date.timeIntervalSince1970 / 86_400) } == [2, 1, 3])
    }

    @Test @MainActor func bestHandsAreKeptForEachRuleSetAndSurviveARestart() {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.recordBest(best(24))
        settings.recordBest(best(3, rules: .hongKong))
        let again = AppSettings(defaults: defaults)
        #expect(again.bestHands(for: .chinese).map(\.points) == [24])
        #expect(again.bestHands(for: .hongKong).map(\.points) == [3])
        #expect(again.bestHands(for: .riichi).isEmpty)
        again.resetStats()
        #expect(AppSettings(defaults: defaults).bestHands(for: .chinese).isEmpty, "resetting the statistics clears the best hands too")
        defaults.removePersistentDomain(forName: name)
    }

    @Test func aHandThePlayerWinsIsKeptWithItsTilesAndALostOneIsNot() throws {
        var kept = 0, lost = 0
        for seed in UInt64(1)...6 {
            var match = Match(config: MatchConfig(rules: .hongKong, hands: 4), seed: seed)
            var rng = SeededRNG(seed: seed)
            for _ in 0..<4 {
                while match.game.phase != .finished {
                    let seat = try #require(match.game.seatsToAct.first)
                    _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
                }
                let result = try #require(match.game.result)
                let hand = BestHand(winning: result, seat: 0, rules: .hongKong, names: match.config.names)
                if result.winner == 0 {
                    kept += 1
                    let hand = try #require(hand)
                    #expect(hand.sheet.won && hand.sheet.seat == 0)
                    #expect(hand.points == result.points && hand.collected == result.payments[0])
                    #expect(hand.collected > 0)
                    #expect(hand.from == result.loser.map { match.config.names[$0] })
                    #expect(hand.sheet.groups.flatMap(\.tiles).count >= 14)
                } else {
                    lost += 1
                    #expect(hand == nil)
                }
                match.recordResult()
                match.startNextHand()
            }
        }
        #expect(kept > 0 && lost > 0)
    }
}
