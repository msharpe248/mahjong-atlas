import Foundation
import Testing
@testable import MahjongCore

@Suite struct BritishTests {
    // MARK: Scoring

    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false,
                     seat: Wind = .south, round: Wind = .east, bonus: String = "") -> ChineseWin {
        let tiles = TileFace.parse(bonus)
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, seatWind: seat, prevalentWind: round, flowers: tiles.count)
        w.flowerTiles = tiles
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func kong(_ tile: String, concealed: Bool = false) -> ChineseMeld { ChineseMeld(.kong, TileFace.parse(tile)[0], concealed: concealed) }
    private func chow(_ tile: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(tile)[0]) }

    private func total(_ w: ChineseWin) -> Int? { BritishScorer.score(w)?.points }
    /// The lines that add points, by name.
    private func points(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (BritishScorer.score(w)?.lines ?? []).filter { $0.doubles == nil }.map { ($0.name, $0.points) })
    }
    /// The lines that double the hand, by name.
    private func doubles(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (BritishScorer.score(w)?.lines ?? []).compactMap { l in l.doubles.map { (l.name, $0) } })
    }

    /// South, in the East round: an exposed pung of twos and of West, a concealed pung of fives, one chow.
    private let plainMelds = "2m W"
    private func plain(on tile: String = "9s", selfDrawn: Bool = false, bonus: String = "") -> ChineseWin {
        win("555p 678s 99s", melds: [pung("2m"), pung("W")], on: tile, selfDrawn: selfDrawn, bonus: bonus)
    }

    @Test func setsScorePointsAndGoingOutScoresTwenty() {
        #expect(points(plain()) == ["Mah-Jong": 20, "Pung of 2 Characters": 2, "Pung of West Wind": 4, "Pung of 5 Dots": 4])
        #expect(doubles(plain()).isEmpty)
        #expect(total(plain()) == 30)
        #expect(total(plain(selfDrawn: true)) == 32, "two more for drawing the winning tile")
        // A pung finished with a discard is an exposed one.
        #expect(points(plain(on: "5p"))["Pung of 5 Dots"] == 2)
        #expect(BritishScorer.setPoints(kong: true, face: TileFace.parse("5p")[0], concealed: false) == 8)
        #expect(BritishScorer.setPoints(kong: true, face: TileFace.parse("5p")[0], concealed: true) == 16)
        #expect(BritishScorer.setPoints(kong: true, face: TileFace.parse("E")[0], concealed: false) == 16)
        #expect(BritishScorer.setPoints(kong: true, face: TileFace.parse("1p")[0], concealed: true) == 32)
    }

    @Test func aHandMayHoldOnlyOneChow() {
        #expect(total(win("123m 456m 777p 88s", melds: [pung("W")], on: "8s")) == nil)
        #expect(total(win("456m 777p 88s", melds: [pung("W"), chow("1m")], on: "8s")) == nil)
        #expect(total(win("456m 777p 88s", melds: [pung("W"), pung("1m")], on: "8s")) != nil)
        #expect(!BritishScorer.isWinningShape(TileFace.parse("123m 456m 777p 88s").counts34, melds: 1))
        #expect(BritishScorer.isWinningShape(TileFace.parse("456m 777p 88s").counts34, melds: 2))
        #expect(!BritishScorer.isWinningShape(TileFace.parse("456m 777p 88s").counts34, melds: 2, chows: 1))
    }

    @Test func scoringPairs() {
        #expect(points(win("555p 678s CC", melds: [pung("2m"), pung("W")], on: "C"))["Pair of Red Dragon"] == 2)
        #expect(points(win("555p 678s SS", melds: [pung("2m"), pung("W")], on: "S"))["Pair of South Wind"] == 2, "own wind")
        #expect(points(win("555p 678s EE", melds: [pung("2m"), pung("W")], on: "E"))["Pair of East Wind"] == 2, "wind of the round")
        #expect(points(win("555p 678s EE", melds: [pung("2m"), pung("W")], on: "E", seat: .east))["Pair of East Wind"] == 4, "both at once")
        #expect(points(win("555p 678s NN", melds: [pung("2m"), pung("W")], on: "N"))["Pair of North Wind"] == nil)
    }

    @Test func doublesForDragonsWindsAndACleanHand() {
        // East in the East round: an exposed pung of red dragons, concealed pungs of ones and East, a chow.
        let w = win("111m 234m 99m EEE", melds: [pung("C")], on: "9m", selfDrawn: true, seat: .east)
        #expect(points(w) == ["Mah-Jong": 20, "Pung of Red Dragon": 4, "Pung of 1 Characters": 8, "Pung of East Wind": 8, "Winning tile from the wall": 2])
        #expect(doubles(w) == ["Red Dragons": 1, "Own wind": 1, "Wind of the round": 1, "Clean hand": 1])
        #expect(total(w) == 42 * 16)
    }

    @Test func noHandScoresMoreThanTheLimit() {
        let w = win("111m 999m 111p EEE SS", on: "S", seat: .east)
        #expect(doubles(w) == ["Own wind": 1, "Wind of the round": 1, "No chows": 1, "All concealed": 1, "All majors": 1])
        #expect(total(w) == 1000)
        #expect(BritishScorer.score(w)?.lines.last?.name == "Limit")
    }

    @Test func flowersScoreFourEachAndDoubleForYourOwnOrAFullSet() {
        #expect(total(plain(bonus: "1h")) == 34)
        #expect(total(plain(bonus: "2h")) == 68, "South's own flower")
        #expect(total(plain(bonus: "26h")) == 38 * 4, "own flower and own season")
        #expect(doubles(plain(bonus: "1234h")) == ["All four flowers": 2])
        #expect(total(plain(bonus: "1234h")) == 46 * 4)
        #expect(doubles(plain(bonus: "5678h 2h")) == ["All four seasons": 2, "Own flower": 1])
    }

    @Test func theWaysOfGoingOutThatDouble() {
        var w = plain(selfDrawn: true)
        w.isLastTile = true
        #expect(doubles(w) == ["Last tile of the wall": 1])
        w.selfDrawn = false
        #expect(doubles(w) == ["Final discard": 1])
        var box = plain(selfDrawn: true)
        box.isReplacement = true
        #expect(doubles(box) == ["Tile from the kong box": 1])
        var robbed = plain()
        robbed.isRobbingKong = true
        #expect(doubles(robbed) == ["Robbing a kong": 1])
        var original = plain()
        original.isOriginalCall = true
        #expect(doubles(original) == ["Original call": 1])
    }

    @Test func purityIsScoredNormallyAndDoubledThreeTimes() {
        let w = win("777m 999m 33m", melds: [pung("2m"), pung("5m")], on: "3m")
        #expect(doubles(w) == ["Purity": 3, "No chows": 1])
        #expect(total(w) == (20 + 2 + 2 + 4 + 8) * 16)
        // One suit with a chow, or with honours, is only a clean hand.
        #expect(doubles(win("777m 789m 33m", melds: [pung("2m"), pung("5m")], on: "3m")) == ["Clean hand": 1])
    }

    @Test func theSpecialHandsThatAreAShape() {
        func hand(_ tiles: String, on tile: String, selfDrawn: Bool = false) -> (String?, Int?) {
            let s = BritishScorer.score(win(tiles, on: tile, selfDrawn: selfDrawn))
            return (s?.lines.first?.name, s?.points)
        }
        #expect(hand("19m 19p 19s ESWN CFP 1m", on: "1m") == ("The Thirteen Unique Wonders", 1000))
        #expect(hand("11m 99m 11p 99s EE CC PP", on: "P") == ("All Pair Honours", 500))
        #expect(hand("1234567m 1234567p", on: "7p") == ("Knitting", 500))
        #expect(hand("1123456m 1123456p", on: "6p") == ("Knitting", 500))
        #expect(hand("12345m 12345p 1234s", on: "5p") == ("Triple Knitting", 500))
        #expect(hand("1112345678999m 5m", on: "5m") == ("The Gates of Heaven", 1000))
        #expect(hand("1123456789m ESWN", on: "N") == ("The Wriggling Snake", 1000))
        #expect(hand("111m 444m 777m EEE CC", on: "C", selfDrawn: true) == ("Buried Treasure", 1000))
        // Buried treasure has to be drawn; on a discard the same tiles are an ordinary hand.
        #expect(hand("111m 444m 777m EEE CC", on: "C").0 == "Mah-Jong")
        // Knitting in three suits, or pairs of minor tiles, are nothing.
        #expect(hand("1234567m 123456p 7s", on: "7s").1 == nil)
        #expect(hand("22m 99m 11p 99s EE CC PP", on: "P").1 == nil)
        // Flowers are added to a special hand, with only the flowers' own doubles.
        #expect(BritishScorer.score(win("19m 19p 19s ESWN CFP 1m", on: "1m", bonus: "2h"))?.points == 1000 + 8)
    }

    @Test func theSpecialHandsMadeOfSetsAreWorthHalfOnceASetIsExposed() {
        func hand(_ w: ChineseWin) -> (String?, Int?) {
            let s = BritishScorer.score(w)
            return (s?.lines.first?.name, s?.points)
        }
        #expect(hand(win("444s 666s FF", melds: [pung("2s"), pung("3s")], on: "F")) == ("Imperial Jade", 500))
        #expect(hand(win("222s 333s 444s 666s FF", on: "F")) == ("Imperial Jade", 1000))
        #expect(hand(win("111m 999m 111p 999p 11s", on: "1s")) == ("Heads and Tails", 1000))
        // With sets exposed these are worth half the limit, but the same tiles scored as an
        // ordinary hand, with all their doubles, come to more; the player gets the better figure.
        #expect(hand(win("555m 88m", melds: [pung("C"), pung("F"), pung("P")], on: "8m")) == ("Mah-Jong", 1000))
        #expect(hand(win("WWW CCC FF", melds: [pung("E"), pung("S")], on: "F")) == ("Mah-Jong", 1000))
        #expect(hand(win("5m 5m", melds: [pung("E"), pung("S"), pung("W"), pung("N")], on: "5m")) == ("Mah-Jong", 576))
        // Concealed, they are the limit by name.
        #expect(hand(win("CCC FFF PPP 555m 88m", on: "8m")) == ("Three Great Scholars", 1000))
        #expect(hand(win("EEE SSS WWW CCC FF", on: "F")).1 == 1000)
        #expect(hand(win("EEE SSS WWW NNN 55m", on: "5m")) == ("Four Blessings Hovering Over the Door", 1000))
        let hidden = [kong("2m", concealed: true), kong("5p", concealed: true), kong("7s", concealed: true), kong("E", concealed: true)]
        #expect(hand(win("9p 9p", melds: hidden, on: "9p")) == ("Fourfold Plenty", 1000))
        #expect(hand(win("9p 9p", melds: [kong("2m")] + hidden.dropFirst(), on: "9p")) == ("Fourfold Plenty", 500))
        #expect(BritishHand.allCases.count == 19)
    }

    @Test func theLimitHandsThatAreAWayOfGoingOut() {
        func first(_ change: (inout ChineseWin) -> Void, on tile: String = "9s") -> String? {
            var w = win("555p 678s 99s", melds: [pung("2m"), pung("W")], on: tile, selfDrawn: true)
            change(&w)
            let s = BritishScorer.score(w)
            return s?.points == 1000 ? s?.lines.first?.name : nil
        }
        #expect(first { $0.isHeavenly = true } == "Heaven's Blessing")
        #expect(first { $0.selfDrawn = false; $0.isEarthly = true } == "Earth's Blessing")
        #expect(first { $0.isDoubleKong = true; $0.isReplacement = true } == "Twofold Fortune")
        // The 5 of Dots from the kong box, and the 1 of Dots as the last tile of the wall.
        var plum = win("55p 678s 999s", melds: [pung("2m"), pung("W")], on: "5p", selfDrawn: true)
        plum.isReplacement = true
        #expect(BritishScorer.score(plum)?.lines.first?.name == "Gathering the Plum Blossom from the Roof")
        var moon = win("11p 678s 999s", melds: [pung("2m"), pung("W")], on: "1p", selfDrawn: true)
        moon.isLastTile = true
        #expect(BritishScorer.score(moon)?.lines.first?.name == "Plucking the Moon from the Bottom of the Sea")
        moon.winningTile = TileFace.parse("9s")[0]
        #expect(BritishScorer.score(moon)?.lines.first?.name == "Mah-Jong")
    }

    @Test func aLosersHandIsScoredTooAndFishingForASpecialHandScoresTwoFifths() {
        func loser(_ concealed: String, melds: [ChineseMeld] = [], seat: Wind = .east, bonus: String = "") -> Int {
            BritishScorer.loserScore(concealed: TileFace.parse(concealed), melds: melds, flowers: TileFace.parse(bonus), seat: seat, round: .east).points
        }
        #expect(loser("147m 147p 147s ESWN") == 0)
        // East: an exposed pung of dragons (4) and a concealed pung of East (8), doubled three times.
        #expect(loser("EEE 55p 147m 9s", melds: [pung("C")]) == 12 * 8)
        #expect(loser("EEE FF 147m 9s 2p", melds: [pung("C")]) == 14 * 8)
        #expect(loser("147m 147p 147s ESWN", seat: .south, bonus: "2h") == 8)
        #expect(loser("19m 19p 19s ESWN CFP") == 400)
        #expect(loser("1234567m 123456p") == 200)
        #expect(loser("1234567m 123456p", bonus: "1h") == 208)
    }

    // MARK: Play

    private let idle = "147m 147p 147s ESWN"

    /// `draws` in the order they are drawn; `replacements` come out of the kong box first.
    private func game(_ hands: [String], replacements: String = "", draws: String, dealer: Seat = 0) -> Game {
        let box = TileFace.parse(replacements)
        let rest = [TileFace](repeating: TileFace.parse("2s")[0], count: BritishScorer.kongBox - box.count)
        return Game(rules: .british, hands: hands.map(TileFace.parse), wall: box + rest + TileFace.parse(draws).reversed(), dealer: dealer)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    @discardableResult
    private func throwDrawn(_ g: inout Game, _ seat: Seat) throws -> [GameEvent] {
        #expect(g.phase == .turn && g.current == seat)
        return try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
    }

    @Test func flowersAndKongsAreReplacedFromAKongBoxOfFourteenThatIsNotToppedUp() throws {
        let fresh = Game(rules: .british, seed: 3)
        #expect(fresh.tileCount == 144)
        #expect(fresh.reserve + (fresh.replacementsDrawn ?? 0) == 14)
        var g = game(["1111m 555p 777p 22s 9s 1h", idle, idle, idle], replacements: "9s 2s", draws: "8s 8s 8s 8s 8s")
        #expect(g.reserve == 13, "one tile has replaced the flower")
        try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.reserve == 12)
        #expect(g.wall.count == 12 + 4)
    }

    @Test func theHandIsADrawWhenOnlyTheKongBoxIsLeftAndEastDealsAgain() throws {
        var g = game([idle, idle, idle, idle], draws: "8s 8s")
        try throwDrawn(&g, 0)
        let events = try throwDrawn(&g, 1)
        #expect(g.phase == .finished && events.contains(.wallExhausted))
        #expect(g.wall.count == 14)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.payments == [0, 0, 0, 0] && r.dealerKeeps == true)
    }

    @Test func aPlayerMayChowOnlyOnce() throws {
        var g = game(["3m 6m 147p 147s ESWN 9p", "12m 45m 258p 258s EW", idle, idle], draws: "8s 9p 8s 8s 8s 8s 8s 8s")
        try g.apply(.discard(try tile(g, 0, "3m").id), by: 0)
        let first = try #require(g.claimOptions(for: 1).first)
        guard case .chow = first else { Issue.record("a chow should be offered"); return }
        try g.apply(.claim(first), by: 1)
        try g.apply(.discard(try tile(g, 1, "E").id), by: 1)
        for seat in 2...3 { try throwDrawn(&g, seat) }
        // East throws the 6, which would make 4-5-6: but the one chow has been used.
        try g.apply(.discard(try tile(g, 0, "6m").id), by: 0)
        #expect(g.phase == .turn && g.current == 1, "no second chow is offered")
        #expect(g.players[1].melds.count == 1)
    }

    /// A hand of one chow, three concealed pungs and a single 4 of Bamboo, waiting for its pair.
    private let waiting = "123m 555p 777p 999s 4s"

    @Test func aReadyHandIsCalledForThePlayer() throws {
        var g = game([waiting, idle, idle, idle], draws: "8s 8s 8s 8s 8s 8s 8s")
        #expect(g.calling == [false, false, false, false])
        let events = try throwDrawn(&g, 0)
        #expect(events.contains(.calling(0, false)))
        #expect(g.calling == [true, false, false, false])
        // Said once, not every turn.
        for seat in 1...3 { try throwDrawn(&g, seat) }
        #expect(!(try throwDrawn(&g, 0)).contains(.calling(0, false)))
        // A hand one tile from a special hand is fishing.
        var special = game(["19m 19p 19s ESWN CFP", idle, idle, idle], draws: "8s 8s 8s")
        #expect((try throwDrawn(&special, 0)).contains(.calling(0, true)))
    }

    @Test func everyoneSettlesWithEveryoneAndEastPaysAndIsPaidDouble() throws {
        // Seat 2 holds a concealed pung of red dragons: 8, doubled once.
        let dragons = "CCC 147m 147p 147s E"
        var g = game([waiting, idle, dragons, idle], draws: "8s 4s 8s 8s 8s 8s")
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        var r = try #require(g.result)
        // 20 + 4 + 4 + 8 for the pungs, doubled for a concealed hand and for the original call.
        #expect(r.points == 36 * 4)
        #expect(r.lines.contains { $0.name == "Original call" })
        #expect(r.handScores == [144, 0, 16, 0])
        // East won: each loser pays 288. Seats 1 and 3 each pay seat 2 its 16.
        #expect(r.payments == [864, -304, -256, -304])
        #expect(r.dealerKeeps == true)

        // The same hand with seat 3 as East: East pays double to the winner, and double to seat 2.
        g = game([waiting, idle, dragons, idle], draws: "8s 8s 4s 8s 8s 8s 8s", dealer: 3)
        try throwDrawn(&g, 3)
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        r = try #require(g.result)
        #expect(r.handScores == [144, 0, 16, 0])
        #expect(r.payments == [576, -160, -96, -320])
        #expect(r.dealerKeeps == false, "East did not go out, so the deal passes")
    }

    @Test func eastKeepsTheDealByGoingOutButOnlyThreeTimesRunning() throws {
        var g = game([waiting, idle, idle, idle], draws: "8s 4s 8s 8s 8s 8s")
        g.dealerStreak = 3
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        #expect(g.result?.dealerKeeps == false)
        var match = Match(config: MatchConfig(rules: .british, hands: 6), seed: 9)
        var rng = SeededRNG(seed: 9)
        for _ in 0..<5 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            match.recordResult()
            let r = try #require(match.game.result)
            let dealer = match.game.dealer
            #expect(r.dealerKeeps == (r.winner == nil || (r.winner == dealer && (match.game.dealerStreak ?? 0) < 3)))
            match.startNextHand()
            #expect(match.game.dealer == (r.dealerKeeps == true ? dealer : (dealer + 1) % 4))
            #expect(match.scores.reduce(0, +) == 0)
        }
    }

    @Test func goingOutWithTheTileThatReplacesAKongDoublesTheHand() throws {
        var g = game(["1111m 555p 777p 22s 9s", idle, idle, idle], replacements: "2s", draws: "9s 8s 8s 8s")
        #expect(g.turnOptions(for: 0)?.canWin == false)
        try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        #expect(r.lines.contains { $0.name == "Tile from the kong box" && $0.doubles == 1 })
        // 20, 32 for the kong, 4 + 4 + 4 for the pungs, 2 for the wall; no chows, concealed, kong box.
        #expect(r.points == 66 * 8)
        #expect(r.payments == [3 * 1056, -1056, -1056, -1056])
    }

    @Test func throwingTheSuitToThreeSetsOfItOnShowIsLettingOffACannon() throws {
        var g = game(["11m 33m 55m 789m 9m 1s 5s 9s", idle, "CCC 147m 147p 147s E", idle], draws: "9p 1m 3m 5m 9m 8s 8s 8s 8s")
        try throwDrawn(&g, 0)
        for spare in ["1s", "5s", "9s"] {
            try throwDrawn(&g, 1)
            try g.apply(.claim(.pung), by: 0)
            try g.apply(.discard(try tile(g, 0, spare).id), by: 0)
        }
        #expect(g.calling?[0] == true)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        // 20 + 4 + 2 + 2 for three exposed pungs, doubled for a clean hand.
        #expect(r.points == 56)
        #expect(r.lines.last?.name == "Paid for by @1")
        // East's 56 is owed double by all three, and seat 1 pays the lot. Seat 2's dragons earn nothing.
        #expect(r.payments == [336, -336, 0, 0])
    }

    // MARK: Computer players

    @Test func computerPlayersPlayHandsThrough() throws {
        var wins = 0, drawn = 0, total = 0, chowBreaches = 0
        for seed in 1...40 {
            var game = Game(rules: .british, seed: UInt64(seed))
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
            for p in game.players where p.melds.filter({ $0.kind == .chow }).count > 1 { chowBreaches += 1 }
            if let winner = r.winner {
                wins += 1
                total += r.points
                #expect(r.points >= 20)
                #expect(r.handScores?[winner] == r.points)
                #expect(game.calling?[winner] == true || game.players[winner].discards.isEmpty, "the winner had called")
            } else {
                drawn += 1
                #expect(game.wall.count == game.reserve)
            }
        }
        print("BRITISH wins \(wins) drawn \(drawn) average \(wins > 0 ? total / wins : 0)")
        #expect(chowBreaches == 0)
        #expect(wins >= 28)
    }
}

@Suite struct GoulashTests {
    private func faces(_ s: String) -> [TileFace] { TileFace.parse(s) }
    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }

    // MARK: Wild tiles

    @Test func jokersCompleteAHandOfPungsButNeverAChow() {
        // Two pungs made, and eight tiles in hand. Three jokers: one makes the fives a pung
        // and two are the pair.
        #expect(BritishScorer.isWinningShape(faces("222m 55m").counts34, melds: 2, noChows: true, jokers: 3))
        // Two jokers: a third five, and a second nine for the pair.
        #expect(BritishScorer.isWinningShape(faces("222m 55m 9s").counts34, melds: 2, noChows: true, jokers: 2))
        // Three loose tiles are too many for two jokers.
        #expect(!BritishScorer.isWinningShape(faces("222m 5m 9s 8s").counts34, melds: 2, noChows: true, jokers: 2))
        #expect(BritishScorer.canFormWild(faces("222m 55m 777p 9s").counts34, need: 3, jokers: 2), "a third five and a second nine")
        #expect(!BritishScorer.canFormWild(faces("222m 55m 777p 9s 8s").counts34, need: 3, jokers: 1))
        // A run is no use, joker or not.
        #expect(!BritishScorer.canFormWild(faces("222m 55m 777p 123s").counts34, need: 4, jokers: 0))
        #expect(!BritishScorer.canFormWild(faces("222m 55m 777p 12s").counts34, need: 4, jokers: 1))
        // Four of a tile are a pung and a single, and the single can be paired with a joker.
        #expect(BritishScorer.canFormWild(faces("2222m 555m 777p 999s").counts34, need: 4, jokers: 1))
    }

    @Test func jokersFillInASpecialHand() {
        #expect(BritishScorer.specialShape(faces("19m 19p 19s ESWN CF").counts34, jokers: 2) == .thirteenWonders)
        #expect(BritishScorer.specialShape(faces("19m 19p 19s ESWN CF 2m").counts34, jokers: 1) == nil)
        #expect(BritishScorer.specialShape(faces("1234567m 123456p").counts34, jokers: 1) == .knitting)
        #expect(BritishScorer.specialShape(faces("123456789m ESW").counts34, jokers: 2) == .wrigglingSnake)
        #expect(BritishScorer.specialShape(faces("111234567899m").counts34, jokers: 2) == .gatesOfHeaven)
        #expect(BritishScorer.specialShape(faces("11m 99m 11p 99s EE CC P").counts34, jokers: 1) == .allPairHonours)
        #expect(BritishScorer.specialShape(faces("1234m 1234p 123s 5m 5p").counts34, jokers: 1) == .tripleKnitting)
        #expect(BritishScorer.specialShape(faces("1234m 1234p 12s 5m 5p 9s").counts34, jokers: 1) == nil)
    }

    @Test func aJokerCountsAsTheTileThatScoresMost() throws {
        // East, with a pung of East down: three jokers are best as a pung of dragons, leaving
        // the fives as the pair.
        var w = ChineseWin(concealed: faces("222m 55m 777p JJJ"), melds: [pung("E")], winningTile: faces("7p")[0], selfDrawn: true,
                           seatWind: .east, prevalentWind: .east, flowers: 0)
        w.noChows = true
        let score = try #require(BritishScorer.score(w))
        #expect(score.points == (20 + 4 + 4 + 4 + 8 + 2) * 8)
        #expect(score.lines.contains { $0.name.hasSuffix("Dragons") && $0.doubles == 1 })
        #expect(!score.lines.contains { $0.name == "No chows" }, "nobody could have a chow, so there is no double for it")
        // A special hand finished with jokers scores its fixed amount.
        let wonders = ChineseWin(concealed: faces("19m 19p 19s ESWN CF JJ"), melds: [], winningTile: faces("F")[0], selfDrawn: false,
                                 seatWind: .south, prevalentWind: .east, flowers: 0)
        #expect(BritishScorer.score(wonders)?.points == 1000)
    }

    // MARK: Play

    private let idle = "147m 147p 147s ESWN"

    private func game(_ hands: [String], draws: String) -> Game {
        let box = [TileFace](repeating: TileFace.parse("2s")[0], count: BritishScorer.kongBox)
        return Game(rules: .british, hands: hands.map(TileFace.parse), wall: box + TileFace.parse(draws).reversed(), goulash: true)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    /// Everyone passes their first three tiles that are not jokers.
    private func passAll(_ g: inout Game) throws {
        for seat in 0..<4 {
            let ids = g.players[seat].hand.filter { !$0.face.isJoker }.prefix(3).map(\.id)
            try g.apply(.charlestonPass(Array(ids)), by: seat)
        }
    }

    @Test func threeTilesAreExchangedAcrossThenRightThenLeftBeforePlay() throws {
        var g = game(["123m 456m 789m 1234p", "123p 456p 789p 1234s", "123s 456s 789s EESS", "EESS WWNN CCFFP"], draws: "9s 8s 8s 8s")
        #expect(g.phase == .charleston && g.charleston?.title == "Goulash: pass 3 across")
        #expect(g.charleston?.allowsBlind == false)
        #expect(g.seatsToAct == [0, 1, 2, 3])
        // Three tiles exactly, and never a joker.
        #expect(throws: GameError.self) { try g.apply(.charlestonPass(Array(g.players[0].hand.prefix(2).map(\.id))), by: 0) }
        let mine = g.players[0].hand.prefix(3).map(\.id)
        try passAll(&g)
        #expect(g.players[2].hand.filter { mine.contains($0.id) }.count == 3, "the player opposite has them")
        #expect(g.charleston?.title == "Goulash: pass 3 right")
        let second = g.players[0].hand.prefix(3).map(\.id)
        try passAll(&g)
        #expect(g.players[1].hand.filter { second.contains($0.id) }.count == 3)
        #expect(g.charleston?.title == "Goulash: pass 3 left")
        let third = g.players[0].hand.prefix(3).map(\.id)
        try passAll(&g)
        #expect(g.players[3].hand.filter { third.contains($0.id) }.count == 3)
        #expect(g.phase == .turn && g.current == 0 && g.charleston == nil)
        #expect(g.players.map(\.hand.count) == [14, 13, 13, 13])
        // East can play on, whatever became of the tile first drawn.
        try g.apply(.discard(g.players[0].hand[0].id), by: 0)
        #expect(g.players[0].discards.count == 1)
    }

    @Test func aJokerCannotBePassed() throws {
        var g = game(["J 147m 147p 147s ESW", idle, idle, idle], draws: "9s 8s 8s 8s")
        let joker = try tile(g, 0, "J")
        let others = g.players[0].hand.filter { !$0.face.isJoker }.prefix(2).map(\.id)
        #expect(throws: GameError.self) { try g.apply(.charlestonPass([joker.id] + others), by: 0) }
    }

    @Test func aJokerHelpsToPungThereAreNoChowsAndADiscardedJokerIsDead() throws {
        // The player after East holds a 5 of Dots and a joker, and 2-3 of Characters. Everyone
        // holds three winds, which are what gets passed round in the exchanges.
        let others = "147m 258p 369s 9m ESW"
        var g = game(["5p 1m J 147p 147s 9m ESW", "5p J 23m 289p 258s ESW", others, others],
                     draws: "9p 6s 6s 6s 6s 6s 6s 6s 6s 6s 6s 6s")
        for _ in 0..<3 {
            for seat in 0..<4 {
                try g.apply(.charlestonPass(g.players[seat].hand.filter { $0.face.wind != nil }.map(\.id)), by: seat)
            }
        }
        #expect(g.phase == .turn && g.current == 0)
        // A 1 of Characters would make 1-2-3: not in a goulash.
        try g.apply(.discard(try tile(g, 0, "1m").id), by: 0)
        #expect(g.phase == .turn && g.current == 1, "no chow is offered")
        for seat in 1...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        // A discarded joker cannot be taken by anyone.
        try g.apply(.discard(try tile(g, 0, "J").id), by: 0)
        #expect(g.phase == .turn && g.current == 1)
        for seat in 1...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        // The 5 of Dots: one in hand and a joker make the pung.
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        #expect(g.claimOptions(for: 1) == [.pung])
        try g.apply(.claim(.pung), by: 1)
        let meld = try #require(g.players[1].melds.first)
        #expect(meld.kind == .pung && meld.face == TileFace.parse("5p")[0])
        #expect(meld.tiles.filter { $0.face.isJoker }.count == 1)
    }

    @Test func aDrawnHandIsFollowedByAGoulashWhereThatIsPlayed() throws {
        func drawn(_ rules: [HouseRule]) throws -> Match {
            var match = Match(config: MatchConfig(rules: .british, hands: 4, houseRules: rules), seed: 3)
            let box = [TileFace](repeating: TileFace.parse("2s")[0], count: BritishScorer.kongBox)
            match.game = Game(rules: .british, hands: [String](repeating: idle, count: 4).map(TileFace.parse),
                              wall: box + TileFace.parse("8s 8s"), dealer: match.game.dealer)
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                try match.game.apply(.discard(try #require(match.game.lastDrawnID)), by: seat)
            }
            #expect(match.game.result?.winner == nil)
            match.recordResult()
            return match
        }
        var with = try drawn([.goulash])
        let dealer = with.game.dealer
        with.startNextHand()
        #expect(with.game.isGoulash && with.game.tileCount == 148 && with.game.phase == .charleston)
        #expect(with.game.dealer == dealer, "the same East deals the goulash")
        var without = try drawn([])
        without.startNextHand()
        #expect(!without.game.isGoulash && without.game.tileCount == 144 && without.game.phase == .turn)
    }

    @Test func computerPlayersPlayAGoulashThrough() throws {
        var wins = 0, drawn = 0, jokersUsed = 0
        for seed in 1...30 {
            var game = Game(rules: .british, seed: UInt64(seed), goulash: true)
            #expect(game.tileCount == 148 && game.phase == .charleston)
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
            #expect(!game.players.contains { $0.melds.contains { $0.kind == .chow } }, "no chows in a goulash")
            if let winner = r.winner {
                wins += 1
                jokersUsed += game.players[winner].hand.filter { $0.face.isJoker }.count
                    + game.players[winner].melds.reduce(0) { $0 + $1.tiles.filter { $0.face.isJoker }.count }
            } else { drawn += 1 }
        }
        print("GOULASH wins \(wins) drawn \(drawn) jokers in winning hands \(jokersUsed)")
        #expect(wins >= 20)
    }
}
