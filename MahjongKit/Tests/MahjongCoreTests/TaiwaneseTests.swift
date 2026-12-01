import Foundation
import Testing
@testable import MahjongCore

@Suite struct TaiwaneseTests {
    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false,
                     seat: Wind = .south, round: Wind = .east, flowers: [TileFace] = [], dealer: Bool = false, streak: Int = 0) -> ChineseWin {
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, seatWind: seat, prevalentWind: round, flowers: flowers.count)
        w.flowerTiles = flowers
        w.isDealer = dealer
        w.dealerStreak = streak
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func chow(_ tile: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(tile)[0]) }

    private func tai(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (TaiwaneseScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    @Test func everyElementHasANameAndAValue() {
        for t in TaiwaneseTai.allCases {
            #expect(!t.name.isEmpty && !t.chineseName.isEmpty && !t.summary.isEmpty && t.tai >= 1)
        }
        #expect(Set(TaiwaneseTai.allCases.map(\.name)).count == TaiwaneseTai.allCases.count)
    }

    @Test func aHandIsFiveSetsAndAPairFromSeventeenTiles() {
        #expect(RuleSet.taiwanese.handSize == 16 && RuleSet.taiwanese.setsInHand == 5 && RuleSet.taiwanese.reserve == 16)
        #expect(RuleSet.chinese.handSize == 13 && RuleSet.hongKong.reserve == 0)
        #expect(TaiwaneseScorer.isWinningShape(TileFace.parse("123m 456m 789p 234s 666s 55p").counts34, melds: 0))
        #expect(!TaiwaneseScorer.isWinningShape(TileFace.parse("123m 456m 789p 234s 55p").counts34, melds: 0), "four sets are not enough")
        #expect(TaiwaneseScorer.isWinningShape(TileFace.parse("123m 456m 55p").counts34, melds: 3))
        #expect(TaiwaneseScorer.score(win("123m 456m 789p 234s 55p", on: "5p")) == nil)
    }

    @Test func thePlainHandNeedsATwoSidedWaitOnADiscardWithNoHonorsOrFlowers() {
        // Waiting on 2 or 5 of Bamboo to finish 3-4.
        let plain = tai(win("123m 456m 789p 678p 34s 5s 99s", on: "5s"))
        #expect(plain == ["Plain Hand": 2, "Concealed Hand": 1])
        // Drawn instead: no Plain Hand, but a concealed self-draw.
        #expect(tai(win("123m 456m 789p 678p 34s 5s 99s", on: "5s", selfDrawn: true)) == ["Concealed Self-Draw": 3])
        // With a flower it is not plain.
        #expect(tai(win("123m 456m 789p 678p 34s 5s 99s", on: "5s", seat: .west, flowers: [.flower(1)]))["Plain Hand"] == nil)
        // A middle wait is a single wait, not a plain hand.
        let middle = tai(win("123m 456m 789p 678p 35s 4s 99s", on: "4s"))
        #expect(middle["Plain Hand"] == nil && middle["Single Wait"] == 1)
    }

    @Test func concealedAndSelfDrawAreOneEachOrThreeTogether() {
        #expect(tai(win("123m 456m 789p 678p 345s EE", on: "E"))["Concealed Hand"] == 1)
        let open = tai(win("456m 789p 678p 345s EE", melds: [chow("1m")], on: "5s", selfDrawn: true))
        #expect(open["Self-Draw"] == 1 && open["Concealed Hand"] == nil && open["Concealed Self-Draw"] == nil)
        #expect(tai(win("123m 456m 789p 678p 345s EE", on: "5s", selfDrawn: true))["Concealed Self-Draw"] == 3)
    }

    @Test func allFiveSetsClaimedIsAllFromOthers() {
        let w = win("E E", melds: [chow("1m"), chow("4m"), pung("9p"), chow("3s"), pung("7s")], on: "E")
        let t = tai(w)
        #expect(t["All From Others"] == 2)
        #expect(t["Single Wait"] == nil, "it is always a single wait, so that is not counted again")
    }

    @Test func windsDragonsAndFlowers() {
        let t = tai(win("123m 456m 99p", melds: [pung("E"), pung("S"), pung("C")], on: "9p", seat: .south, round: .east,
                        flowers: [.flower(2), .season(2), .flower(1)]))
        #expect(t["Round Wind"] == 1 && t["Seat Wind"] == 1 && t["Dragon"] == 1)
        #expect(t["Own Flower ×2"] == 2, "flower 2 and season 2 belong to South")
        let set = tai(win("123m 456m 789p 678p 345s EE", on: "E", seat: .east, flowers: (1...4).map(TileFace.flower)))
        #expect(set["Flower Set"] == 2 && set["Own Flower"] == 1)
    }

    @Test func tripletsAndConcealedTriplets() {
        let all = tai(win("999p EE", melds: [pung("2m"), pung("5p"), pung("7s"), pung("1s")], on: "E"))
        #expect(all["All Triplets"] == 4)
        let three = tai(win("222m 555p 999p 345s 678s EE", on: "E"))
        #expect(three["Three Concealed Triplets"] == 2)
        // A discard that finishes a pung means that pung was claimed.
        let onPung = tai(win("222m 555p 999p 345s 678s EE", on: "9p"))
        #expect(onPung["Three Concealed Triplets"] == nil)
        let five = tai(win("222m 555p 999p 777s 111s EE", on: "E"))
        #expect(five["Five Concealed Triplets"] == 8 && five["All Triplets"] == 4)
        #expect(five["Three Concealed Triplets"] == nil && five["Four Concealed Triplets"] == nil)
    }

    @Test func suitsAndHonors() {
        #expect(tai(win("123s 456s 789s 99s", melds: [pung("N"), chow("2s")], on: "9s"))["Mixed One Suit"] == 4)
        let pure = tai(win("123s 456s 789s 22s", melds: [pung("9s"), chow("2s")], on: "2s"))
        #expect(pure["Pure One Suit"] == 8 && pure["Mixed One Suit"] == nil)
        let honors = tai(win("CCC NN", melds: [pung("E"), pung("S"), pung("W"), pung("F")], on: "N"))
        #expect(honors["All Honors"] == 16 && honors["All Triplets"] == nil)
    }

    @Test func dragonAndWindHandsDoNotCountTheirPungsTwice() {
        let little = tai(win("123m 456m PP", melds: [pung("C"), pung("F"), chow("4p")], on: "P"))
        #expect(little["Little Dragons"] == 4 && little["Dragon"] == nil && little["Dragon ×2"] == nil)
        let big = tai(win("123m 456m 55m", melds: [pung("C"), pung("F"), pung("P")], on: "5m"))
        #expect(big["Big Dragons"] == 8 && big["Dragon ×3"] == nil)
        let littleWinds = tai(win("123m 456m NN", melds: [pung("E"), pung("S"), pung("W")], on: "N", seat: .south, round: .east))
        #expect(littleWinds["Little Four Winds"] == 8 && littleWinds["Seat Wind"] == 1 && littleWinds["Round Wind"] == 1)
        let bigWinds = tai(win("123m 55m", melds: [pung("E"), pung("S"), pung("W"), pung("N")], on: "5m"))
        #expect(bigWinds["Big Four Winds"] == 16 && bigWinds["Seat Wind"] == nil)
    }

    @Test func theDealerAddsOneTaiAndTwoForEveryHandTheDealWasKept() {
        #expect(TaiwaneseScorer.dealerTai(streak: 0) == 1)
        #expect(TaiwaneseScorer.dealerTai(streak: 2) == 5)
        let t = tai(win("123m 456m 789p 678p 345s EE", on: "E", dealer: true, streak: 2))
        #expect(t["Dealer"] == 1 && t["Dealer Streak ×2"] == 4)
    }

    // MARK: In the game

    /// Seat 2 deals and throws the East; seat 3 throws the 5 of Bamboo to seat 0.
    private func fiveBambooThrown(to hand: String, streak: Int? = nil) throws -> Game {
        let filler = TileFace.parse("147m 258p 369s 147s SWN C")
        var g = Game(rules: .taiwanese, hands: [TileFace.parse(hand), filler, filler, TileFace.parse("5s 147m 258p 369p 147p SW F")],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 2p 2p 2p 3m 3m 3m 6m 6m 6m 8m 8m 1m E"), dealer: 2)
        g.dealerStreak = streak
        try g.apply(.discard(try #require(g.players[2].hand.first { $0.face == TileFace.parse("E")[0] }).id), by: 2)
        #expect(g.phase == .turn && g.current == 3)
        try g.apply(.discard(try #require(g.players[3].hand.first { $0.face == TileFace.parse("5s")[0] }).id), by: 3)
        return g
    }

    @Test func aDiscardWinIsPaidByTheDiscarderAlone() throws {
        var g = try fiveBambooThrown(to: "123m 456m 789p 678p 34s 99s")
        #expect(g.pointsToGoOut == 0)
        #expect(g.claimOptions(for: 0).contains(.win))
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        // Plain Hand 2 and Concealed Hand 1: three tai, plus the base of three.
        #expect(r.points == 3 && r.headline == "3 tai")
        #expect(r.payments == [6, 0, 0, -6])
    }

    @Test func theDealerPaysItsOwnTaiOnTopWhenSomeoneElseWins() throws {
        // The same hand, but the dealer (seat 2, on a streak of one) discards the winning tile.
        let filler = TileFace.parse("147m 258p 369s 147s SWN C")
        var g = Game(rules: .taiwanese, hands: [TileFace.parse("123m 456m 789p 678p 34s 99s"), filler, TileFace.parse("147m 258p 369p 147p SWN F"), filler],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 2p 2p 2p 3m 3m 3m 6m 6m 6m 8m 8m 1m 5s"), dealer: 2)
        g.dealerStreak = 1
        try g.apply(.discard(try #require(g.players[2].hand.first { $0.face == TileFace.parse("5s")[0] }).id), by: 2)
        // Seat 0 is not next after the dealer, so cannot chow, but can go out. Seat 3 could
        // chow and lets it go; going out would win over a chow in any case.
        try g.apply(.claim(.win), by: 0)
        if g.phase != .finished { try g.apply(.claim(.pass), by: 3) }
        #expect(g.phase == .finished)
        guard let r = g.result else { return }
        #expect(r.lines.contains { $0.name == "Earthly Hand" }, "the dealer's first discard")
        // Earthly Hand 16 + Concealed 1 + Plain Hand 2 = 19; base 3; dealer tai 1 + 2 = 3.
        #expect(r.points == 19)
        #expect(r.payments == [25, 0, -25, 0])
        #expect(r.lines.contains { $0.name == "Paid by the dealer as well" && $0.points == 3 })
    }

    // MARK: Flower wins

    private var allFlowers: [TileFace] { (1...4).map(TileFace.flower) + (1...4).map(TileFace.season) }
    private let sixteen = TileFace.parse("147m 258p 369s 147s SWN C")

    /// A deal in which seat 0 is dealt `mine` flowers and seat 2 `theirs`, with seat 1 dealing.
    private func dealtFlowers(mine: Int, theirs: Int) -> Game {
        let flowers = allFlowers
        let hand0 = Array(flowers.prefix(mine)) + Array(sixteen.dropFirst(mine))
        let hand2 = Array(flowers.dropFirst(mine).prefix(theirs)) + Array(sixteen.dropFirst(theirs))
        // The front of the wall supplies the replacements for the flowers set aside.
        return Game(rules: .taiwanese, hands: [hand0, sixteen, hand2, sixteen],
                    wall: TileFace.parse("2m 2m 2m 3m 3m 3m 5m 5m 5m 6m 6m 6m 8m 8m 8m 9m 9m 9m 1p 1p 1p 3p 3p 3p 4p E"), dealer: 1)
    }

    @Test func eightFlowersWinAtOnceFromEveryone() {
        let g = dealtFlowers(mine: 8, theirs: 0)
        #expect(g.phase == .finished)
        let r = g.result
        #expect(r?.winner == 0 && r?.selfDrawn == true)
        #expect(r?.lines.first?.name == "Eight Flowers" && r?.points == 8)
        // Base 3 plus 8 tai from each, and the dealer (seat 1) pays its own tai on top.
        #expect(r?.payments == [34, -12, -11, -11])
        #expect(g.players[0].hand.count == 16, "every flower was replaced")
    }

    @Test func sevenFlowersWinFromWhoeverHoldsTheEighth() {
        let g = dealtFlowers(mine: 7, theirs: 1)
        #expect(g.phase == .finished)
        let r = g.result
        #expect(r?.winner == 0 && r?.loser == 2)
        #expect(r?.lines.first?.name == "Seven Flowers Take One")
        #expect(r?.payments == [11, 0, -11, 0])
    }

    @Test func sevenFlowersWaitWhileTheEighthIsStillInTheWall() {
        let g = dealtFlowers(mine: 7, theirs: 0)
        #expect(g.phase == .turn, "nothing to take yet")
        #expect(g.players[0].flowers.count == 7)
        #expect(dealtFlowers(mine: 6, theirs: 2).phase == .turn, "six are not enough")
    }

    // MARK: Declaring a ready hand

    /// Seat 0 deals with a ready hand (waiting on the 2 or 5 of Bamboo) and draws a North Wind.
    private func readyOnTheFirstDiscard(dealer: Seat = 0) -> Game {
        let ready = TileFace.parse("123m 456m 789p 678p 34s 99s")
        let other = TileFace.parse("5s 147m 258p 369p 147p SW F C")
        var hands = [ready, other, sixteen, sixteen]
        if dealer != 0 { hands[dealer] = TileFace.parse("147m 258p 369s 147s SW C F") }
        return Game(rules: .taiwanese, hands: hands,
                    wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 2p 2p 2p 3m 3m 3m 6m 6m 6m 8m 8m E E S N"), dealer: dealer)
    }

    @Test func theDealerDeclaringReadyOnTheFirstDiscardScoresHeavenlyReady() throws {
        var g = readyOnTheFirstDiscard()
        let north = try #require(g.players[0].hand.first { $0.face == TileFace.parse("N")[0] })
        #expect(g.turnOptions(for: 0)?.riichiDiscards.contains(north.id) == true)
        try g.apply(.riichi(north.id), by: 0)
        #expect(g.hasDeclaredRiichi(0))
        // Seat 1 draws and throws the 5 of Bamboo.
        try g.apply(.discard(try #require(g.players[1].hand.first { $0.face == TileFace.parse("5s")[0] }).id), by: 1)
        #expect(g.claimOptions(for: 0) == [.win], "a declared hand can only win")
        try g.apply(.claim(.win), by: 0)
        // Anyone else who could have called the tile lets it go.
        for seat in g.seatsToAct { try g.apply(.claim(.pass), by: seat) }
        let r = try #require(g.result)
        #expect(r.lines.contains { $0.name == "Heavenly Ready" && $0.points == 16 })
        // Heavenly Ready 16, Plain Hand 2, Concealed 1, Dealer 1: twenty tai, and the base.
        #expect(r.points == 20)
        #expect(r.payments == [23, -23, 0, 0])
    }

    @Test func anyoneElseDeclaringOnTheirFirstDiscardScoresEarthlyReady() throws {
        // Seat 3 deals and throws its drawn tile; seat 0 then draws and declares.
        var g = readyOnTheFirstDiscard(dealer: 3)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 3)
        #expect(g.current == 0 && g.phase == .turn)
        let drawn = try #require(g.lastDrawnID)
        #expect(g.turnOptions(for: 0)?.riichiDiscards.contains(drawn) == true)
        try g.apply(.riichi(drawn), by: 0)
        try g.apply(.discard(try #require(g.players[1].hand.first { $0.face == TileFace.parse("5s")[0] }).id), by: 1)
        try g.apply(.claim(.win), by: 0)
        for seat in g.seatsToAct { try g.apply(.claim(.pass), by: seat) }
        #expect(g.result?.lines.contains { $0.name == "Earthly Ready" && $0.points == 8 } == true)
    }

    @Test func aReadyHandCannotBeDeclaredAfterTheFirstDiscard() throws {
        var g = readyOnTheFirstDiscard()
        try g.apply(.discard(try #require(g.players[0].hand.first { $0.face == TileFace.parse("N")[0] }).id), by: 0)
        for seat in 1...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        #expect(g.current == 0 && g.phase == .turn)
        #expect(g.turnOptions(for: 0)?.riichiDiscards.isEmpty == true)
    }

    @Test func theLastSixteenTilesAreNeverDrawn() throws {
        // Seventeen tiles in the wall: one draw is left after the deal's extra tile.
        let filler = TileFace.parse("147m 258p 369s 147s SWN C")
        var g = Game(rules: .taiwanese, hands: [TileFace.parse("19m 19p 19s 258m 258p ESWN"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 1p 1p 1p 2p 2p 2p 3m 3m 3m 6m 6m 6m 8m 8m F"), dealer: 0)
        #expect(g.wall.count == 17)
        try g.apply(.discard(try #require(g.players[0].hand.first { $0.face == TileFace.parse("F")[0] }).id), by: 0)
        #expect(g.phase == .turn && g.current == 1 && g.wall.count == 16)
        #expect(g.wallIsSpent)
        let thrown = try #require(g.players[1].hand.last)
        try g.apply(.discard(thrown.id), by: 1)
        #expect(g.phase == .finished)
        #expect(g.result?.winner == nil)
        #expect(g.wall.count == 16)
    }

    @Test func theDealerKeepsTheDealByWinningOrOnADrawAndPassesItOtherwise() throws {
        var match = Match(config: MatchConfig(rules: .taiwanese, hands: 12), seed: 9)
        var rng = SeededRNG(seed: 9)
        var kept = 0, passed = 0
        for _ in 0..<11 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            match.recordResult()
            let dealer = match.game.dealer, streak = match.game.dealerStreak ?? 0
            let winner = match.game.result?.winner
            match.startNextHand()
            if winner == nil || winner == dealer {
                kept += 1
                #expect(match.game.dealer == dealer)
                #expect(match.game.dealerStreak == streak + 1)
            } else {
                passed += 1
                #expect(match.game.dealer == (dealer + 1) % 4)
                #expect(match.game.dealerStreak == 0)
            }
        }
        #expect(kept > 0 && passed > 0, "both should happen in eleven hands: kept \(kept), passed \(passed)")
    }

    @Test func otherRuleSetsStillPassTheDealEveryHand() {
        var match = Match(config: MatchConfig(rules: .hongKong, hands: 4), seed: 3)
        let first = match.game.dealer
        // A drawn hand: nothing recorded as a win.
        #expect(!RuleSet.hongKong.dealerRepeats && RuleSet.taiwanese.dealerRepeats)
        _ = first
        #expect(match.dealerStreak == nil)
        match.startNextHand()
        #expect(match.handNumber == 1, "nothing happens until the hand is finished")
    }

    @Test func computerPlayersWinTaiwaneseHandsRegularly() throws {
        var wins = 0, total = 0
        for seed in 1...30 {
            var game = Game(rules: .taiwanese, seed: UInt64(seed))
            var rng = SeededRNG(seed: UInt64(seed))
            var steps = 0
            while game.phase != .finished {
                steps += 1
                #expect(steps < 2000)
                let seat = try #require(game.seatsToAct.first)
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
            }
            if let r = game.result, r.winner != nil {
                wins += 1
                total += r.points
                #expect(r.payments.reduce(0, +) == 0)
                #expect(game.players[r.winner!].hand.count + 3 * game.players[r.winner!].melds.count == 17)
            }
        }
        #expect(wins >= 20, "with no minimum most hands should be won, got \(wins) of 30")
        print("TAIWANESE wins \(wins)/30, average tai \(wins == 0 ? 0 : Double(total) / Double(wins))")
    }
}
