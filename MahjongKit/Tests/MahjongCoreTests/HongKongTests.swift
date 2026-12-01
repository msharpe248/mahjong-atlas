import Foundation
import Testing
@testable import MahjongCore

@Suite struct HongKongTests {
    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false,
                     seat: Wind = .south, round: Wind = .east, flowers: [TileFace] = []) -> ChineseWin {
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, seatWind: seat, prevalentWind: round, flowers: flowers.count)
        w.flowerTiles = flowers
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func chow(_ tile: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(tile)[0]) }
    private func kong(_ tile: String, concealed: Bool = false) -> ChineseMeld { ChineseMeld(.kong, TileFace.parse(tile)[0], concealed: concealed) }

    /// The faan scored, by name, for checking exactly what was counted.
    private func faan(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (HongKongScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    // MARK: The table

    @Test func theHalfSpicyTableDoublesEveryFaanToFourThenEveryTwo() {
        #expect((0...13).map(HongKongScorer.basePoints) == [1, 2, 4, 8, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384])
    }

    @Test func everyElementHasANameAChineseNameAndAValue() {
        for f in HongKongFaan.allCases {
            #expect(!f.name.isEmpty && !f.chineseName.isEmpty && !f.summary.isEmpty)
            #expect(f.faan >= 1 && f.faan <= 13)
        }
        #expect(HongKongFaan.allCases.count == 34)
        #expect(Set(HongKongFaan.allCases.map(\.name)).count == 34)
    }

    // MARK: Ordinary hands

    @Test func aConcealedHandOfChowsWithNoFlowersIsThreeFaan() {
        let w = win("123m 456m 789p 234s 55s", on: "4s")
        #expect(faan(w) == ["Common Hand": 1, "Concealed Hand": 1, "No Flowers": 1])
        #expect(HongKongScorer.score(w)?.points == 3)
    }

    @Test func theSameHandWithAnOpenChowAndAFlowerIsOneFaan() {
        // Seat is South, whose flower is number 2; this is flower 1.
        let w = win("123m 456m 234s 55s", melds: [chow("7p")], on: "4s", flowers: [.flower(1)])
        #expect(faan(w) == ["Common Hand": 1])
    }

    @Test func drawingTheWinningTileAddsSelfPick() {
        let w = win("123m 456m 789p 234s 55s", on: "4s", selfDrawn: true)
        #expect(faan(w) == ["Common Hand": 1, "Concealed Hand": 1, "No Flowers": 1, "Self-Pick": 1])
    }

    @Test func allInTripletsIsThreeAndADragonPungOneMore() {
        let w = win("999p CCC EE", melds: [pung("2m"), pung("5p")], on: "E")
        #expect(faan(w) == ["All in Triplets": 3, "Red Dragon": 1, "No Flowers": 1])
    }

    @Test func mixedOneSuitIsThreeAndAllOneSuitSeven() {
        #expect(faan(win("123s 456s 99s", melds: [chow("7s"), pung("N")], on: "9s"))["Mixed One Suit"] == 3)
        let pure = faan(win("123s 456s 22s", melds: [chow("7s"), pung("9s")], on: "2s"))
        #expect(pure["All One Suit"] == 7)
        #expect(pure["Mixed One Suit"] == nil)
    }

    @Test func pungsOfTerminalsAndHonorsAreMixedOrphansOnTopOfAllInTriplets() {
        let w = win("999p EE", melds: [pung("1m"), pung("9s"), pung("C")], on: "E")
        let f = faan(w)
        #expect(f["Mixed Orphans"] == 1)
        #expect(f["All in Triplets"] == 3)
        #expect(f["Red Dragon"] == 1)
    }

    @Test func twoDragonPungsAndAPairOfTheThirdAreSmallDragons() {
        let f = faan(win("123m PP", melds: [pung("C"), pung("F"), chow("4p")], on: "P"))
        #expect(f["Small Dragons"] == 5)
        #expect(f["Red Dragon"] == 1 && f["Green Dragon"] == 1)
        #expect(f["White Dragon"] == nil, "a pair is not a pung")
    }

    @Test func threeDragonPungsAreGreatDragonsAndReachTheLimit() {
        let w = win("123m 55m", melds: [pung("C"), pung("F"), pung("P")], on: "5m")
        let f = faan(w)
        #expect(f["Great Dragons"] == 8)
        #expect(f["Red Dragon"] == 1 && f["Green Dragon"] == 1 && f["White Dragon"] == 1)
        #expect(f["Mixed One Suit"] == 3)
        // 8 + 3 + 3 + 1 for no flowers is 15, which counts as the limit of 10.
        #expect(f["Limit"] == -5)
        #expect(HongKongScorer.score(w)?.points == 10)
    }

    @Test func threeWindPungsAndAPairOfTheFourthAreSmallWinds() {
        let f = faan(win("123m NN", melds: [pung("E"), pung("S"), pung("W")], on: "N", seat: .south, round: .east))
        #expect(f["Small Winds"] == 6)
        #expect(f["Seat Wind"] == 1, "the South pung")
        #expect(f["Prevailing Wind"] == 1, "the East pung")
        #expect(f["Mixed One Suit"] == 3)
    }

    @Test func aPungOfAWindThatIsBothSeatAndRoundScoresTwice() {
        let f = faan(win("123m 456p 99s", melds: [pung("E"), chow("2s")], on: "9s", seat: .east, round: .east))
        #expect(f["Seat Wind"] == 1 && f["Prevailing Wind"] == 1)
    }

    // MARK: Flowers

    @Test func yourOwnFlowerAndSeasonAreOneFaanEach() {
        // South is seat 2: flower 2 and season 2.
        let f = faan(win("123m 456m 789p 234s 55s", on: "4s", seat: .south, flowers: [.flower(2), .season(2), .flower(4)]))
        #expect(f["Flower of Own Wind"] == 1)
        #expect(f["Season of Own Wind"] == 1)
        #expect(f["No Flowers"] == nil)
    }

    @Test func aFullSetOfFlowersIsTwoFaanAndReplacesTheOwnFlower() {
        let f = faan(win("123m 456m 789p 234s 55s", on: "4s", seat: .south, flowers: (1...4).map(TileFace.flower)))
        #expect(f["All Flowers"] == 2)
        #expect(f["Flower of Own Wind"] == nil)
    }

    // MARK: Limit hands

    @Test func thirteenOrphansCountAsTheLimitAndScoreNothingForFlowers() {
        let w = win("19m 19p 19s ESWN CFP 1m", on: "1m")
        let f = faan(w)
        #expect(f["Thirteen Orphans"] == 13)
        #expect(f["No Flowers"] == nil, "limit hands score nothing for flowers")
        #expect(f["Concealed Hand"] == nil, "it has to be concealed anyway")
        #expect(HongKongScorer.score(w)?.points == 10)
    }

    @Test func fourWindPungsAreGreatWinds() {
        let f = faan(win("55m", melds: [pung("E"), pung("S"), pung("W"), pung("N")], on: "5m"))
        #expect(f["Great Winds"] == 13)
        #expect(f["Seat Wind"] == nil && f["All in Triplets"] == nil)
    }

    @Test func fourConcealedPungsAreSelfTripletsOnlyIfADiscardFinishedThePair() {
        let onThePair = faan(win("222m 555p 999p 777s EE", on: "E"))
        #expect(onThePair["Self Triplets"] == 10)
        let onAPung = faan(win("222m 555p 999p 777s EE", on: "7s"))
        #expect(onAPung["Self Triplets"] == nil)
        #expect(onAPung["All in Triplets"] == 3)
        let drawn = faan(win("222m 555p 999p 777s EE", on: "7s", selfDrawn: true))
        #expect(drawn["Self Triplets"] == 10)
        #expect(drawn["Self-Pick"] == 1, "how the hand was won still counts")
    }

    @Test func nineGatesNeedsTheThirteenTilePatternBeforeADiscard() {
        #expect(faan(win("1112345678999s 5s", on: "5s"))["Nine Gates"] == 10)
        // Holding 1112345678 99 and two 5s, a discarded 9 completes a flush but not the gates.
        let late = faan(win("111234556789s 99s", on: "9s"))
        #expect(late["Nine Gates"] == nil)
        #expect(late["All One Suit"] == 7)
        #expect(faan(win("111234556789s 99s", on: "9s", selfDrawn: true))["Nine Gates"] == 10)
    }

    @Test func allHonorsAndAllTerminalsAreLimitHands() {
        #expect(faan(win("CCC NN", melds: [pung("E"), pung("S"), pung("F")], on: "N"))["All Honor Tiles"] == 10)
        #expect(faan(win("999p 11s", melds: [pung("1m"), pung("9m"), pung("1p")], on: "1s"))["Orphans"] == 10)
    }

    @Test func fourKongsAreAllKongs() {
        let f = faan(win("55m", melds: [kong("2m"), kong("7p"), kong("3s"), kong("C")], on: "5m"))
        #expect(f["All Kongs"] == 13)
    }

    // MARK: How the hand was won

    @Test func aKongReplacementARobbedKongAndTheLastTileEachAddAFaan() {
        var w = win("123m 456m 55s", melds: [kong("7p", concealed: true), chow("2s")], on: "5s", selfDrawn: true)
        w.isReplacement = true
        #expect(faan(w)["Win by Kong"] == 1)
        #expect(faan(w)["Self-Pick"] == 1)
        w.isDoubleKong = true
        #expect(faan(w)["Win by Double Kong"] == 8)
        #expect(faan(w)["Win by Kong"] == nil)
        var robbed = win("123m 456m 789p 23s 55s 4s", on: "4s")
        robbed.isRobbingKong = true
        #expect(faan(robbed)["Robbing the Kong"] == 1)
        var last = win("123m 456m 789p 234s 55s", on: "4s")
        last.isLastTile = true
        #expect(faan(last)["Win by Last Catch"] == 1)
    }

    @Test func seventeenIsNotAHandAndSevenPairsDoNotWin() {
        #expect(HongKongScorer.score(win("1122m 3344p 5566s EE", on: "E")) == nil)
        #expect(!HongKongScorer.isWinningShape(TileFace.parse("1122m 3344p 5566s EE").counts34, melds: 0))
        #expect(HongKongScorer.isWinningShape(TileFace.parse("19m 19p 19s ESWN CFP 1m").counts34, melds: 0))
    }

    // MARK: Seven pairs, when the match plays them

    @Test func sevenPairsWinOnlyWhenSwitchedOn() throws {
        var w = win("1122m 3344p 5566s EE", on: "E")
        #expect(HongKongScorer.score(w) == nil)
        w.allowsSevenPairs = true
        #expect(faan(w) == ["Seven Pairs": 4, "No Flowers": 1])
        var flush = win("1122s 3344s 5566s EE", on: "E", selfDrawn: true)
        flush.allowsSevenPairs = true
        #expect(faan(flush) == ["Seven Pairs": 4, "Mixed One Suit": 3, "No Flowers": 1, "Self-Pick": 1])
        var honors = win("EE SS WW NN CC FF PP", on: "P")
        honors.allowsSevenPairs = true
        #expect(faan(honors)["All Honor Tiles"] == 10)
    }

    @Test func aMatchCarriesItsHouseRulesIntoEveryHand() throws {
        var config = MatchConfig(rules: .hongKong, hands: 2)
        #expect(!config[.sevenPairs])
        config[.sevenPairs] = true
        config[.redFives] = true
        #expect(config.activeHouseRules == [.sevenPairs], "a riichi rule has no effect in a Hong Kong match")
        var match = Match(config: config, seed: 4)
        #expect(match.game.plays(.sevenPairs) && !match.game.plays(.redFives))
        #expect(!Match(config: MatchConfig(rules: .hongKong), seed: 4).game.plays(.sevenPairs))
        // The option survives saving, and an older configuration without it still loads.
        let copy = try JSONDecoder().decode(MatchConfig.self, from: JSONEncoder().encode(config))
        #expect(copy[.sevenPairs])
        let old = #"{"rules":"hongKong","hands":4,"botLevels":["intermediate","intermediate","intermediate"],"names":["You","Mei","Arthur","Sofia"],"charleston":true}"#
        #expect(try JSONDecoder().decode(MatchConfig.self, from: Data(old.utf8)).houseRules == nil)
        config[.sevenPairs] = false
        #expect(config.houseRules == [.redFives])
        _ = match.game
        match = Match(config: config, seed: 4)
        #expect(!match.game.plays(.sevenPairs))
    }

    @Test func sevenPairsCanBeWonInTheGame() throws {
        let filler = TileFace.parse("147m 258p 369s SWN C")
        func game(_ rules: [HouseRule]) throws -> Game {
            var g = Game(rules: .hongKong, hands: [TileFace.parse("1122m 3344p 5566s 4s"), filler, filler, TileFace.parse("4s 147m 258p 369p SW F")],
                         wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1m E"), dealer: 2, houseRules: rules)
            g.minimumPoints = 0
            try g.apply(.discard(try #require(g.players[2].hand.first { $0.face == TileFace.parse("E")[0] }).id), by: 2)
            try g.apply(.discard(try #require(g.players[3].hand.first { $0.face == TileFace.parse("4s")[0] }).id), by: 3)
            return g
        }
        #expect(try !game([]).claimOptions(for: 0).contains(.win))
        var on = try game([.sevenPairs])
        #expect(on.claimOptions(for: 0).contains(.win))
        try on.apply(.claim(.win), by: 0)
        #expect(on.result?.lines.contains { $0.name == "Seven Pairs" } == true)
    }

    // MARK: In the game

    /// Seat 3 discards the 4 of Bamboo to seat 0, who holds `hand`. Seat 2 deals and has
    /// already thrown a tile, so this is not the dealer's first discard.
    private func fourBambooThrown(to hand: String, minimum: Int? = nil) throws -> Game {
        let filler = TileFace.parse("147m 258p 369s SWN C")
        var g = Game(rules: .hongKong, hands: [TileFace.parse(hand), filler, filler, TileFace.parse("4s 147m 258p 369p SW F")],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1m E"), dealer: 2)
        g.minimumPoints = minimum
        let east = try #require(g.players[2].hand.first { $0.face == TileFace.parse("E")[0] })
        try g.apply(.discard(east.id), by: 2)
        #expect(g.phase == .turn && g.current == 3, "nobody can use the East")
        let four = try #require(g.players[3].hand.first { $0.face == TileFace.parse("4s")[0] })
        try g.apply(.discard(four.id), by: 3)
        return g
    }

    @Test func threeFaanGoOutAndTheDiscarderAlonePaysDouble() throws {
        var g = try fourBambooThrown(to: "123m 456m 789p 23s 55s")
        #expect(g.pointsToGoOut == 3)
        #expect(g.claimOptions(for: 0).contains(.win))
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.points == 3)
        #expect(r.headline == "3 faan")
        // Three faan is 8 on the table: the discarder pays 16, the others nothing.
        #expect(r.payments == [16, 0, 0, -16])
    }

    @Test func goingOutOnTheDealersFirstDiscardIsTheEarthlyHand() throws {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var g = Game(rules: .hongKong, hands: [TileFace.parse("123m 456m 789p 23s 55s"), filler, filler, TileFace.parse("4s 147m 258p 369p ESW")],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        let four = try #require(g.players[3].hand.first { $0.face == TileFace.parse("4s")[0] })
        try g.apply(.discard(four.id), by: 3)
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.lines.contains { $0.name == "Earthly Hand" })
        #expect(r.points == 10)
        #expect(r.payments == [256, 0, 0, -256])
    }

    @Test func twoFaanAreNotEnoughUnlessScoringIsRelaxed() throws {
        // Three pungs and a chow: neither a Common Hand nor All in Triplets. Concealed with no
        // flowers, it is worth two faan.
        var g = try fourBambooThrown(to: "222m 456m 999p 44s 77s")
        #expect(HongKongScorer.score(win("222m 456m 999p 444s 77s", on: "4s"))?.points == 2)
        #expect(g.claimOptions(for: 0) == [.pung], "the tile can be punged but not won on")
        g.minimumPoints = 0
        #expect(g.pointsToGoOut == 0)
        #expect(g.claimOptions(for: 0).contains(.win), "relaxed scoring lets it go out")
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.points == 2)
        // Two faan is 4 on the table, paid double by the discarder.
        #expect(r.payments == [8, 0, 0, -8])
    }

    @Test func aSelfDrawnHandCollectsTheTableAmountFromEveryone() throws {
        // The dealer holds thirteen tiles and draws the 4 of Bamboo to finish.
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var g = Game(rules: .hongKong, hands: [TileFace.parse("123m 456m 789p 23s 55s"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 4s"), dealer: 0)
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        // East going out with the tiles dealt is the Heavenly Hand: the limit.
        #expect(r.lines.contains { $0.name == "Heavenly Hand" })
        #expect(r.points == 10)
        #expect(r.payments == [3 * 128, -128, -128, -128])
    }

    @Test func aMatchUsesThreeFaanUnlessRelaxed() {
        #expect(RuleSet.hongKong.standardMinimum == 3)
        #expect(RuleSet.hongKong.isClassic && !RuleSet.american.isClassic)
        #expect(RuleSet.hongKong.amount(1) == "1 faan" && RuleSet.chinese.amount(1) == "1 point")
        #expect(Match(config: MatchConfig(rules: .hongKong), seed: 2).game.pointsToGoOut == 3)
        #expect(Match(config: MatchConfig(rules: .hongKong, minimumPoints: 0), seed: 2).game.pointsToGoOut == 0)
        #expect(RuleSet.hongKong.makeTiles().count == 144)
    }

    @Test func computerPlayersWinHongKongHandsRegularly() throws {
        var wins = 0, faan = 0
        for seed in 1...30 {
            var game = Game(rules: .hongKong, seed: UInt64(seed))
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
                faan += r.points
                #expect(r.points >= 3)
                #expect(r.payments.reduce(0, +) == 0)
            }
        }
        #expect(wins >= 15, "expert players should finish at least half the hands, got \(wins) of 30")
        print("HONGKONG wins \(wins)/30, average faan \(wins == 0 ? 0 : Double(faan) / Double(wins))")
    }
}
