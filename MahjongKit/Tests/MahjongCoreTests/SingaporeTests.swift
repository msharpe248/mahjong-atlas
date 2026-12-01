import Foundation
import Testing
@testable import MahjongCore

@Suite struct SingaporeTests {
    // MARK: Scoring

    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false,
                     seat: Wind = .east, round: Wind = .east, bonus: String = "") -> ChineseWin {
        let tiles = TileFace.parse(bonus)
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, seatWind: seat, prevalentWind: round, flowers: tiles.count)
        w.flowerTiles = tiles
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }

    private func tai(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (SingaporeScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    private func points(_ w: ChineseWin) -> Int? { SingaporeScorer.score(w)?.points }

    @Test func theSetHasFourAnimalsAndEachTaiDoublesTheHand() {
        let tiles = RuleSet.singaporean.makeTiles()
        #expect(tiles.count == 148)
        #expect(tiles.filter(\.face.isAnimal).map(\.face.description).sorted() == ["A1", "A2", "A3", "A4"])
        #expect(TileFace.parse("1234a").map { $0.name() } == ["Cat", "Mouse", "Rooster", "Centipede"])
        #expect(TileFace.parse("15h").map { $0.name() } == ["Plum", "Spring"])
        #expect((0...7).map(SingaporeScorer.base) == [1, 2, 4, 8, 16, 32, 32, 32])
        #expect(RuleSet.singaporean.standardMinimum == 1 && RuleSet.singaporean.reserve == 15)
    }

    @Test func aHandWithNoPatternIsAChickenHand() {
        let w = win("123m 456m 789p 222p 55s", on: "5s")
        #expect(tai(w) == ["Chicken Hand": 0])
        #expect(points(w) == 0)
    }

    @Test func allChowsNeedsAPlainPairAndOnADiscardMoreThanOneWait() {
        // Waiting on the 1 or 4 of Dots, with a flower that is not East's own.
        #expect(tai(win("123m 456m 789p 234p 55s", on: "4p", bonus: "2h")) == ["All Chows": 1])
        // No bonus tiles at all: Ping Hu.
        #expect(tai(win("123m 456m 789p 234p 55s", on: "4p")) == ["Ping Hu": 4])
        // Waiting only for the pair: not on a discard, but fine if drawn.
        #expect(tai(win("123m 456m 789p 234p 55s", on: "5s")) == ["Chicken Hand": 0])
        #expect(tai(win("123m 456m 789p 234p 55s", on: "5s", selfDrawn: true)) == ["Ping Hu": 4])
        // A pair of dragons, or of a wind that scores, spoils it. A guest wind does not.
        #expect(tai(win("123m 456m 789p 234p CC", on: "4p")) == ["Chicken Hand": 0])
        #expect(tai(win("123m 456m 789p 234p EE", on: "4p")) == ["Chicken Hand": 0])
        #expect(tai(win("123m 456m 789p 234p SS", on: "4p", round: .south)) == ["Chicken Hand": 0])
        #expect(tai(win("123m 456m 789p 234p WW", on: "4p")) == ["Ping Hu": 4])
    }

    @Test func pungsAndColours() {
        #expect(tai(win("999p 777s 33m", melds: [pung("2m"), pung("5p")], on: "3m")) == ["All Pungs": 2])
        #expect(tai(win("123m 456m 789m 22m WWW", on: "2m")) == ["Half Colour": 2])
        #expect(tai(win("111m 456m 789m 234m 55m", on: "5m")) == ["Full Colour": 4])
        #expect(tai(win("999s WWW 11p", melds: [pung("1m"), pung("9p")], on: "1p")) == ["All Pungs": 2, "Half Terminals": 2])
        // Honours alone are a Full Colour hand too, and here well past the limit.
        let honors = SingaporeScorer.score(win("WW PPP", melds: [pung("E"), pung("S"), pung("C")], on: "W"))
        #expect(honors?.points == 5)
        #expect(honors?.lines.contains { $0.name == "Full Colour" } == true)
        #expect(honors?.lines.last?.name == "Limit")
        #expect(points(win("999p 11s", melds: [pung("1m"), pung("9m"), pung("1p")], on: "1s")) == 5, "All Terminals is 9, held to the limit")
        #expect(tai(win("999p 11s", melds: [pung("1m"), pung("9m"), pung("1p")], on: "1s"))["All Terminals"] == 9)
    }

    @Test func dragonsAndWinds() {
        #expect(tai(win("123m 456m 789p 55s", melds: [pung("C")], on: "5s")) == ["Dragon": 1])
        #expect(tai(win("123m 456p PP", melds: [pung("C"), pung("F")], on: "P")) == ["Dragon ×2": 2, "Small Three Dragons": 1])
        let all = tai(win("123m PPP 55s", melds: [pung("C"), pung("F")], on: "5s"))
        #expect(all["All Dragons"] == 7 && all["Dragon ×3"] == nil)
        // East in the East round: the wind counts twice.
        #expect(tai(win("123m 456m 789p 55s", melds: [pung("E")], on: "5s")) == ["Prevailing Wind": 1, "Seat Wind": 1])
        #expect(tai(win("123m 456m 789p 55s", melds: [pung("S")], on: "5s", seat: .south)) == ["Seat Wind": 1])
        #expect(tai(win("123m 456m 789p 55s", melds: [pung("W")], on: "5s", seat: .south)) == ["Chicken Hand": 0])
        // Three winds and a pair of the fourth are four in all, with nothing more for the winds themselves.
        #expect(tai(win("123m NN", melds: [pung("E"), pung("S"), pung("W")], on: "N")) == ["Small Four Winds": 4, "Half Colour": 2, "Limit": -1])
        #expect(tai(win("19m 19p 19s ESWN CFP 1m", on: "1m"))["Thirteen Wonders"] == 8)
    }

    @Test func bonusTilesCountTowardTheHand() {
        let hand = "123m 456m 789p 222p 55s"
        #expect(tai(win(hand, on: "5s", bonus: "13a")) == ["Animal ×2": 2, "Chicken Hand": 0])
        #expect(tai(win(hand, on: "5s", bonus: "1234a")) == ["Animal ×4": 4, "Animal Set": 1, "Chicken Hand": 0])
        // South's own tiles are the second flower and the second season.
        #expect(tai(win(hand, on: "5s", seat: .south, bonus: "26h")) == ["Own Flower ×2": 2, "Chicken Hand": 0])
        #expect(tai(win(hand, on: "5s", seat: .south, bonus: "15h")) == ["Chicken Hand": 0])
        #expect(tai(win(hand, on: "5s", bonus: "1234h")) == ["Own Flower": 1, "Flower Set": 1, "Chicken Hand": 0])
        #expect(tai(win(hand, on: "5s", bonus: "5678h")) == ["Own Flower": 1, "Season Set": 1, "Chicken Hand": 0])
    }

    @Test func theWayTheHandWasWon() {
        var w = win("123m 456m 789p 222p 55s", on: "5s", selfDrawn: true)
        w.isReplacement = true
        #expect(tai(w) == ["Replacement Tile": 1, "Chicken Hand": 0])
        w.isReplacement = false
        w.isLastTile = true
        #expect(tai(w) == ["Last Tile": 1, "Chicken Hand": 0])
        var robbed = win("123m 456m 789p 222p 55s", on: "5s")
        robbed.isRobbingKong = true
        #expect(tai(robbed) == ["Robbing the Kong": 1, "Chicken Hand": 0])
    }

    @Test func sevenPairsAreAHandOnlyWhenThatRuleIsPlayed() {
        var w = win("1122m 3344p 5566s 99p", on: "9p")
        #expect(SingaporeScorer.score(w) == nil)
        w.allowsSevenPairs = true
        #expect(tai(w) == ["Seven Pairs": 0])
        var coloured = win("1122m 3344m 55m EE WW", on: "W")
        coloured.allowsSevenPairs = true
        #expect(tai(coloured) == ["Half Colour": 2, "Seven Pairs": 0])
    }

    // MARK: Play

    /// Thirteen tiles with no pair and no two that could take a third to make a run.
    private let idle = "147m 147p 147s ESWN"
    /// The fifteen tiles that are never drawn.
    private let kept = "2s 2s 2s 2s 3s 3s 3s 3s 6s 6s 6s 6s 8p 8p 8p"

    /// `draws` are in the order they will be drawn; `replacements` in the order they replace
    /// bonus tiles and kongs. The dealer's first draw is the first of `draws`.
    private func game(_ hands: [String], replacements: String = "", draws: String, dealer: Seat = 0,
                      rules: [HouseRule] = []) -> Game {
        Game(rules: .singaporean, hands: hands.map(TileFace.parse),
             wall: TileFace.parse(replacements) + TileFace.parse(kept) + TileFace.parse(draws).reversed(),
             dealer: dealer, houseRules: rules)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    private func throwDrawn(_ g: inout Game, _ seat: Seat) throws {
        #expect(g.phase == .turn && g.current == seat)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
    }

    /// A hand waiting on the 2 or 5 of Dots, with no tai in it.
    private let waiting = "123m 456m 789m 22p 55p"
    /// The same hand with East's own flower, which the deal replaces with the second 5 of Dots.
    private let flowered = "123m 456m 789m 22p 5p 1h"

    @Test func bonusTilesInTheDealAreReplacedAndAPairOfThemIsPaidDouble() throws {
        let g = game([idle, "147m 147p 147s ES 1a 2a", idle, idle], replacements: "W N", draws: "9s 9s 9s 9s 9s 9s")
        #expect(g.players[1].flowers.map(\.face.description) == ["A1", "A2"])
        #expect(g.players[1].hand.count == 13 && !g.players[1].hand.contains { $0.face.isBonus })
        #expect(g.ledger == [-4, 12, -4, -4])
        #expect(g.sidePaid == [SidePayment(seat: 1, each: 4, reason: "Cat and mouse")])
    }

    @Test func aPairCompletedDuringPlayIsPaidAtOnce() throws {
        // East holds the cat and East's flower from the deal, then draws the mouse and East's season.
        var g = game(["123m 456m 789m 2p 5p 1a 1h", idle, idle, idle], replacements: "5p 9p 9p 9p", draws: "2a 9s 9s 9s 5h 9s 9s 9s 9s")
        #expect(g.ledger == [6, -2, -2, -2], "the mouse arrived as the dealer's first draw")
        #expect(g.sidePaid?.map(\.reason) == ["Cat and mouse"])
        #expect(g.players[0].hand.count == 14)
        for seat in 0..<4 { try throwDrawn(&g, seat) }
        #expect(g.current == 0 && g.players[0].flowers.count == 4)
        #expect(g.ledger == [12, -4, -4, -4])
        #expect(g.sidePaid?.map(\.reason) == ["Cat and mouse", "Own flower and season"])
    }

    @Test func aKongIsPaidByEveryoneAtOnce() throws {
        var g = game(["1111m 456m 789m 22p 5p", idle, idle, idle], replacements: "9p", draws: "9s 9s 9s 9s 9s 9s")
        let events = try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.ledger == [6, -2, -2, -2])
        #expect(events.contains(.bonusPaid(0, 6, "Kong of 1 Characters")))
        #expect(g.phase == .turn && g.current == 0)
    }

    @Test func aWinOnADiscardCostsTheDiscarderDoubleAndASelfDrawnWinCostsEveryoneDouble() throws {
        var g = game([flowered, idle, idle, idle], replacements: "5p", draws: "9s 5p 9s 9s 9s 9s 9s 9s")
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        #expect(g.claimOptions(for: 0).contains(.win))
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.points == 1 && r.headline == "1 tai")
        // One tai is worth 2: the discarder pays 4, the others 2.
        #expect(r.payments == [8, -4, -2, -2])
        #expect(r.dealerKeeps == false, "the deal moves on after any win")

        var own = game([flowered, idle, idle, idle], replacements: "5p", draws: "9s 9s 9s 9s 2p 9s 9s 9s 9s")
        try throwDrawn(&own, 0)
        for seat in 1...3 { try throwDrawn(&own, seat) }
        #expect(own.turnOptions(for: 0)?.canWin == true)
        try own.apply(.declareWin, by: 0)
        // Own Flower 1, and the pung of twos means no chow pattern: 1 tai, 4 from everyone.
        #expect(own.result?.payments == [12, -4, -4, -4])
    }

    @Test func aHandWithNoTaiCannotGoOutUnlessTheMatchIsRelaxed() throws {
        var g = game([waiting, idle, idle, idle], draws: "2p 9s 9s 9s 9s 9s")
        #expect(g.turnOptions(for: 0)?.canWin == false)
        #expect(g.handScore(for: 0)?.points == 0)
        g.minimumPoints = 0
        #expect(g.turnOptions(for: 0)?.canWin == true)
    }

    @Test func theLastFifteenTilesAreNeverDrawnAndTheLastTileIsNotDiscarded() throws {
        var g = game([waiting, idle, idle, idle], draws: "9s 9s")
        try throwDrawn(&g, 0)
        #expect(g.current == 1 && g.wall.count == 15 && g.wallIsSpent)
        let events = try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        #expect(g.phase == .finished && events.contains(.wallExhausted))
        #expect(g.players[1].discards.isEmpty, "the last tile stays in the hand")
        let r = try #require(g.result)
        #expect(r.winner == nil && r.payments == [0, 0, 0, 0])
        #expect(r.dealerKeeps == true, "a drawn hand with no kong: the same player deals again")
    }

    @Test func theLastTileCanStillMakeAKongAndThenTheDealMovesOn() throws {
        var g = game(["1111m 456m 789m 22p 5p", idle, idle, idle], draws: "9s")
        #expect(g.wallIsSpent)
        #expect(g.turnOptions(for: 0)?.concealedKongs == TileFace.parse("1m"))
        try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.phase == .finished, "nothing replaces the fourth tile, so the hand ends")
        let r = try #require(g.result)
        #expect(r.payments == [6, -2, -2, -2], "the kong is still paid")
        #expect(r.sidePayments?.count == 1)
        #expect(r.dealerKeeps == false)
    }

    @Test func aTileThatHasGoneByCannotBeWonOrPungedUntilThePlayerHasMovedAgain() throws {
        var g = game([flowered, idle, idle, idle], replacements: "5p",
                     draws: "9s 5p 5p 9s 9s 5p 9s 9s 9s 9s 9s 9s")
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        #expect(Set(g.claimOptions(for: 0)) == [.win, .pung])
        try g.apply(.claim(.pass), by: 0)
        // The same tile again, before East has drawn: neither a win nor a pung.
        try throwDrawn(&g, 2)
        #expect(g.phase == .turn && g.current == 3, "nobody was asked")
        #expect(g.hasGoneBy(TileFace.parse("5p")[0], for: 0))
        try throwDrawn(&g, 3)
        try throwDrawn(&g, 0)
        #expect(!g.hasGoneBy(TileFace.parse("5p")[0], for: 0))
        try throwDrawn(&g, 1)
        #expect(g.claimOptions(for: 0).contains(.win), "East has drawn since, so the tile can be taken")
    }

    @Test func aPlayerCannotChowBackTheTileTheyThrewLast() throws {
        // East throws a 2 of Characters while holding 3-4, and the player before East then throws another.
        var g = game(["2m 34m 789m 147p 14s EW", idle, idle, idle], draws: "9s 9s 9s 2m 9s 9s 9s 5m 9s 9s 9s 9s")
        try g.apply(.discard(try tile(g, 0, "2m").id), by: 0)
        try throwDrawn(&g, 1)
        try throwDrawn(&g, 2)
        try throwDrawn(&g, 3)
        #expect(g.phase == .turn && g.current == 0, "no chow was offered on the 2 of Characters")
        #expect(g.threwLast(TileFace.parse("2m")[0], seat: 0))
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try throwDrawn(&g, 2)
        try throwDrawn(&g, 3)
        #expect(g.phase == .claims, "a 5 of Characters makes 3-4-5")
        #expect(g.claimOptions(for: 0).contains { if case .chow = $0 { true } else { false } })
    }

    /// East collects three pungs from the next player's discards, throwing a spare tile each time.
    private func feedThreePungs(_ g: inout Game, spares: [String]) throws {
        try throwDrawn(&g, 0)
        for spare in spares {
            try throwDrawn(&g, 1)
            #expect(g.claimOptions(for: 0).contains(.pung))
            try g.apply(.claim(.pung), by: 0)
            if g.phase == .finished { return }
            try g.apply(.discard(try tile(g, 0, spare).id), by: 0)
        }
    }

    @Test func feedingTheLastDragonMeansPayingForEveryone() throws {
        var g = game(["CC FF PP 45m 77p 1s 5s 9s", idle, idle, idle], draws: "9p C F P 9s 9s 9s 6m 9s 9s 9s 9s")
        try feedThreePungs(&g, spares: ["1s", "5s", "9s"])
        #expect(g.payAll == [1, nil, nil, nil])
        for seat in 1...3 { try throwDrawn(&g, seat) }
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        // All Dragons, held to the limit of 5 tai: 32, doubled for a self-drawn hand, from each
        // of three players, and all of it from the one who fed the third dragon.
        #expect(r.points == 5)
        #expect(r.payments == [192, -192, 0, 0])
        #expect(r.lines.last?.name == "Paid for by @1")
    }

    @Test func whereThatRuleIsPlayedTheThirdDragonWinsOnTheSpot() throws {
        var g = game(["CC FF PP 45m 77p 1s 5s 9s", idle, idle, idle], draws: "9p C F P 9s 9s 9s 6m 9s 9s 9s 9s", rules: [.instantSets])
        try feedThreePungs(&g, spares: ["1s", "5s", "9s"])
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == 0 && r.loser == 1 && r.points == 5)
        #expect(r.lines.map(\.name) == ["All Dragons", "Limit"])
        // Paid like a win on that discard: 64 from the player who threw it, 32 from the others.
        #expect(r.payments == [128, -64, -32, -32])
    }

    @Test func throwingTheSuitToThreeSetsOfItOnShowMeansPayingForAFullColourHand() throws {
        var g = game(["11m 33m 55m 789m 9m 1s 5s 9s", idle, idle, idle], draws: "9p 1m 3m 5m 9m 9s 9s 9s 9s 9s")
        try feedThreePungs(&g, spares: ["1s", "5s", "9s"])
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.lines.map(\.name) == ["Full Colour", "Paid for by @1"])
        // 4 tai is 16: 32 from the discarder and 16 from each of the others, all paid by one.
        #expect(r.payments == [64, -64, 0, 0])
    }

    @Test func withTheWallNearlyGoneAFreshWinningTileIsPaidForByWhoeverThrewIt() throws {
        var g = game([flowered, idle, idle, idle], replacements: "5p", draws: "9s 5p 9s")
        try throwDrawn(&g, 0)
        #expect(g.wall.count == 16)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.payments == [8, -8, 0, 0])
        #expect(r.lines.last?.detail == "Threw a tile nobody had discarded, with the wall almost gone")
    }

    @Test func sevenFlowersWinWhenAnotherPlayerDrawsTheEighthAndEightWinOutright() throws {
        // East is dealt seven flowers and seasons: two whole sets bar one, and East's own pair.
        let dealt = "147m 147p 1234567h"
        var g = game([dealt, idle, idle, idle], replacements: "1s 4s 7s E S W N", draws: "9s 8h 9s 9s 9s")
        #expect(g.players[0].flowers.count == 7 && g.phase == .turn)
        #expect(g.ledger == [24, -8, -8, -8], "all four flowers, and East's own flower and season in the deal")
        try throwDrawn(&g, 0)
        // The next player draws the eighth, which is handed over.
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == 0 && r.loser == 1)
        #expect(r.lines.map(\.name) == ["Seven Flowers", "Limit"])
        #expect(g.players[0].flowers.count == 8 && g.players[1].flowers.isEmpty)
        #expect(r.payments == [24 + 128, -8 - 64, -8 - 32, -8 - 32])

        let own = game([dealt, idle, idle, idle], replacements: "1s 4s 7s E S W N", draws: "8h 9s 9s 9s")
        let all = try #require(own.result)
        #expect(all.winner == 0 && all.loser == nil && all.lines.first?.name == "Eight Flowers")
        // The fourth season completes that set too (4 from everyone) before the hand is settled.
        #expect(all.payments == [36 + 192, -12 - 64, -12 - 64, -12 - 64])
    }

    // MARK: Matches and computer players

    @Test func theDealMovesOnAfterAWinAndStaysAfterADrawWithNoKong() throws {
        var match = Match(config: MatchConfig(rules: .singaporean, hands: 8), seed: 5)
        var rng = SeededRNG(seed: 5)
        for _ in 0..<7 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            match.recordResult()
            let r = try #require(match.game.result)
            #expect(r.dealerKeeps == (r.winner == nil && !(r.sidePayments ?? []).contains { $0.reason.hasPrefix("Kong") }))
            let dealer = match.game.dealer
            match.startNextHand()
            #expect(match.game.dealer == (r.dealerKeeps == true ? dealer : (dealer + 1) % 4))
            #expect(match.scores.reduce(0, +) == 0)
        }
    }

    @Test func computerPlayersPlayHandsThrough() throws {
        var wins = 0, drawn = 0, side = 0
        for seed in 1...40 {
            var game = Game(rules: .singaporean, seed: UInt64(seed), houseRules: seed % 2 == 0 ? [.singaporeSevenPairs, .instantSets] : [])
            #expect(game.tileCount == 148)
            var rng = SeededRNG(seed: UInt64(seed))
            var steps = 0
            while game.phase != .finished {
                steps += 1
                #expect(steps < 3000)
                let seat = try #require(game.seatsToAct.first)
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
            }
            let r = try #require(game.result)
            #expect(r.payments.reduce(0, +) == 0)
            #expect(game.wall.count >= 15, "the last fifteen tiles are never drawn")
            #expect(!game.players.contains { $0.hand.contains { $0.face.isBonus } })
            if let winner = r.winner, r.winningTile != nil { #expect(r.points >= 1, "seat \(winner) went out with no tai") }
            if r.winner != nil { wins += 1 } else { drawn += 1 }
            side += r.sidePayments?.count ?? 0
        }
        print("SINGAPORE wins \(wins) drawn \(drawn) side payments \(side)")
        #expect(wins >= 28)
    }
}
