import Foundation
import Testing
@testable import MahjongCore

@Suite struct FilipinoTests {
    // MARK: Scoring

    /// `concealed` includes the winning tile. One flower is held unless `flowers` says otherwise.
    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false, flowers: Int = 1) -> ChineseWin {
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, flowers: flowers)
        w.flowerTiles = [TileFace](repeating: TileFace.parse("E")[0], count: flowers)
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func chow(_ tile: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(tile)[0]) }

    private func paid(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (FilipinoScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    @Test func aHandIsFiveSetsAndAPairAndGoingOutIsWorthFour() {
        // A pong shown, and a wait on the 2 or 5 of Bamboo: nothing but going out.
        let w = win("123m 456p 789s 345s 55m", melds: [pung("2p")], on: "5s")
        #expect(paid(w) == ["Going out": 4])
        #expect(FilipinoScorer.score(w)?.points == 4)
        #expect(FilipinoScorer.isWinningShape(TileFace.parse("123m 456p 789s 345s 55m").counts34, melds: 1))
        #expect(!FilipinoScorer.isWinningShape(TileFace.parse("123m 456p 789s 345s 5m 9m").counts34, melds: 1))
        #expect(RuleSet.filipino.handSize == 16 && RuleSet.filipino.standardMinimum == 0)
    }

    @Test func theExtrasForWhatTheHandIsMadeOf() {
        #expect(paid(win("456p 789s 345m 345s 55m", melds: [chow("1m")], on: "5s")) == ["Going out": 4, "All Chows": 1])
        #expect(paid(win("123m 456m 789m 222p 678s 55s", on: "5s")) == ["Going out": 4, "Pure Straight": 2, "Concealed Hand": 1])
        #expect(paid(win("123m 456m 789m 222m 55m", melds: [chow("3m")], on: "5m"))["Full Flush"] == 2)
        #expect(paid(win("123m 456p 789s 345s 55m", melds: [pung("2p")], on: "5s", flowers: 0)) == ["Going out": 4, "No Flowers": 1])
        var quick = win("123m 456p 789s 345s 55m", melds: [pung("2p")], on: "5s")
        quick.isQuickWin = true
        #expect(paid(quick) == ["Going out": 4, "Quick Win": 1])
        // All five sets on the table, and the last tile pairs the one left.
        let shown = [pung("2p"), chow("1m"), chow("4p"), chow("7s"), pung("9m")]
        #expect(paid(win("5m 5m", melds: shown, on: "5m")) == ["Going out": 4, "All Revealed": 1, "Single": 1])
    }

    @Test func theExtrasForTheWait() {
        // Two pairs, either of which would do.
        #expect(paid(win("777m 999m 444p 33p", melds: [pung("2p"), pung("5s")], on: "4p")) == ["Going out": 4, "All Pongs": 1, "Back to Back": 1])
        // Only the other half of the pair.
        #expect(paid(win("123m 456p 789s 345s 55m", melds: [pung("2p")], on: "5m")) == ["Going out": 4, "Single": 1])
        // Only the end of a run.
        #expect(paid(win("123m 456p 789s 345s 55p", melds: [pung("2p")], on: "3m")) == ["Going out": 4, "Single": 1])
        // Only the middle of a run: paningit, in place of Single.
        #expect(paid(win("123m 456p 789s 345s 55p", melds: [pung("2p")], on: "2m")) == ["Going out": 4, "Paningit": 1])
        // The middle of a run, but another tile would have done as well: nothing.
        #expect(paid(win("1234m 456p 789s 345s 55p", melds: [pung("2p")], on: "2m"))["Paningit"] == nil)
    }

    @Test func sevenPairsAndASetIsAHand() {
        let hand = "1133m 5577p 2244s 99s 666p"
        #expect(FilipinoScorer.isWinningShape(TileFace.parse(hand).counts34, melds: 0))
        #expect(paid(win(hand, on: "9s")) == ["Going out": 4, "Seven Pairs": 2, "Concealed Hand": 1, "Single": 1])
        // The set can be one already shown, or a run.
        #expect(paid(win("1133m 5577p 2244s 99s", melds: [pung("6p")], on: "9s")) == ["Going out": 4, "Seven Pairs": 2, "Single": 1])
        #expect(FilipinoScorer.isWinningShape(TileFace.parse("1133m 5577p 2244s 99s 678p").counts34, melds: 0))
        #expect(!FilipinoScorer.isWinningShape(TileFace.parse("1133m 5577p 2244s 9s 8s 678p").counts34, melds: 0))
    }

    // MARK: Play

    /// Sixteen suit tiles with no pair, and nothing that goes with a 9 of Bamboo.
    private let idle = "147m 258m 147p 258p 147s 3s"
    /// Fifteen of the same with one wind, which the deal sets aside and replaces.
    private let flowered = "147m 258m 147p 258p 147s E"

    /// `draws` in the order they are drawn; `replacements` in the order they replace flowers and kangs.
    private func game(_ hands: [String], replacements: String = "", draws: String, dealer: Seat = 0, rules: [HouseRule] = []) -> Game {
        Game(rules: .filipino, hands: hands.map(TileFace.parse), wall: TileFace.parse(replacements) + TileFace.parse(draws).reversed(),
             dealer: dealer, houseRules: rules)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    private func throwDrawn(_ g: inout Game, _ seat: Seat) throws {
        #expect(g.phase == .turn && g.current == seat)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
    }

    @Test func windsAndDragonsAreFlowersSoOnlyTheSuitsAreHeld() throws {
        let g = Game(rules: .filipino, seed: 11)
        #expect(g.tileCount == 144)
        #expect(g.players.map(\.hand.count) == (0..<4).map { $0 == g.dealer ? 17 : 16 })
        #expect(g.players.allSatisfy { $0.hand.allSatisfy(\.face.isSuited) })
        #expect(g.players.contains { $0.flowers.contains { $0.face.isHonor } })
        #expect(g.isBonusTile(TileFace.parse("E")[0]) && g.isBonusTile(TileFace.parse("C")[0]) && !g.isBonusTile(TileFace.parse("5p")[0]))
        #expect(!Game(rules: .chinese, seed: 1).isBonusTile(TileFace.parse("E")[0]))
    }

    @Test func aHandDealtNoFlowersIsPaidAtOnce() throws {
        let g = game([idle, flowered, flowered, flowered], replacements: "9p 9p 9p", draws: "9s 9s 9s 9s")
        #expect(g.players.map(\.flowers.count) == [0, 1, 1, 1])
        #expect(g.ledger == [3, -1, -1, -1])
        #expect(g.sidePaid == [SidePayment(seat: 0, each: 1, reason: "No Flowers at the deal")])
    }

    @Test func aThirteenthFlowerIsPaidAtOnce() throws {
        let g = game(["ESWN CFP ESWN CF 147m", flowered, flowered, flowered],
                     replacements: "258m 147p 258p 147s 3s 9p 9p 9p", draws: "9s 9s 9s 9s")
        #expect(g.players[0].flowers.count == 13 && g.players[0].hand.count == 17)
        #expect(g.sidePaid?.map(\.reason) == ["Thirteen Flowers"])
        #expect(g.ledger == [3, -1, -1, -1])
    }

    @Test func whoeverThrowsTheWinningTilePaysDoubleAndADrawnWinCostsEveryoneDouble() throws {
        // The dealer holds the wind; its replacement is the last 2 of Dots.
        var g = game(["123m 456p 789s 34s 55m 22p E", flowered, flowered, flowered], replacements: "2p 9p 9p 9p",
                     draws: "9s 5s 9s 9s 9s 9s 9s 9s")
        #expect(g.ledger == [0, 0, 0, 0])
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        var r = try #require(g.result)
        // Going out 4, a concealed hand 1, and it is still within the first five discards.
        #expect(r.lines.map(\.name) == ["Going out", "Concealed Hand", "Quick Win"])
        #expect(r.points == 6)
        #expect(r.payments == [24, -12, -6, -6])
        #expect(r.headline == "6 points")

        g = game(["123m 456p 789s 34s 55m 22p E", flowered, flowered, flowered], replacements: "2p 9p 9p 9p",
                 draws: "1p 1p 1p 1p 1p 1p 1p 1p 5s 1p")
        for _ in 0..<2 { for seat in 0..<4 { try throwDrawn(&g, seat) } }
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        r = try #require(g.result)
        #expect(r.points == 5, "too late for a quick win")
        #expect(r.payments == [30, -10, -10, -10])
        #expect(r.headline == "5 points, bunot")
    }

    @Test func kangsArePaidAtOnceASecretAndASagasaTwiceAsMuchAsOneFromADiscard() throws {
        // A secret: four tiles drawn, kept face down.
        var g = game(["1111m 456p 789s 34s 55m 2p E", flowered, flowered, flowered], replacements: "2p 9p 9p 9p 9p", draws: "9s 9s 9s 9s 9s")
        try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.ledger == [6, -2, -2, -2])
        #expect(g.sidePaid?.last?.reason == "Secret")

        // A kang made with a discard. Nobody here was dealt a flower, which pays all round and cancels out.
        g = game([idle, "111m 258m 147p 258p 147s 3s", idle, idle], replacements: "9p", draws: "9s 9s 9s 9s")
        #expect(g.ledger == [0, 0, 0, 0] && g.sidePaid?.count == 4)
        try g.apply(.discard(try tile(g, 0, "1m").id), by: 0)
        #expect(g.claimOptions(for: 1).contains(.kong))
        try g.apply(.claim(.kong), by: 1)
        #expect(g.ledger == [-1, 3, -1, -1])
        #expect(g.sidePaid?.last?.reason == "Kang of 1 Characters")

        // A sagasa: a pong from a discard, and later the fourth tile from the wall.
        g = game(["1m 55m 147p 258p 147s 369s 9m", idle, idle, idle], replacements: "9p", draws: "9s 5m 9s 9s 9s 5m 9s 9s")
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.pung), by: 0)
        #expect(g.ledger == [0, 0, 0, 0], "a pong is not paid for")
        try g.apply(.discard(try tile(g, 0, "1m").id), by: 0)
        for seat in 1...3 { try throwDrawn(&g, seat) }
        #expect(g.turnOptions(for: 0)?.addKongs == TileFace.parse("5m"))
        try g.apply(.addKong(TileFace.parse("5m")[0]), by: 0)
        #expect(g.ledger == [6, -2, -2, -2])
        #expect(g.sidePaid?.last?.reason == "Sagasa of 5 Characters")
    }

    @Test func aDrawnHandKeepsWhatWasPaidAndIsDealtAgainByTheSameDealer() throws {
        var g = game([idle, flowered, flowered, flowered], replacements: "9p 9p 9p", draws: "9s 9s")
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.payments == [3, -1, -1, -1] && r.dealerKeeps == true)
        #expect(r.sidePayments?.count == 1)
    }

    @Test func aRollOfDoublesDoublesEveryPaymentInTheHand() throws {
        var doubled = 0
        for seed in 1...60 {
            let g = Game(rules: .filipino, seed: UInt64(seed), houseRules: [.doubleDice])
            let dice = try #require(g.dice)
            #expect(dice.count == 2 && dice.allSatisfy { (1...6).contains($0) })
            #expect(g.payoutMultiplier == (dice[0] == dice[1] ? 2 : 1))
            if g.payoutMultiplier == 2 { doubled += 1 }
        }
        #expect(doubled > 0 && doubled < 30)
        #expect(Game(rules: .filipino, seed: 1).dice == nil)

        var g = game(["123m 456p 789s 34s 55m 22p E", flowered, flowered, flowered], replacements: "2p 9p 9p 9p",
                     draws: "9s 5s 9s 9s 9s 9s 9s 9s")
        g.payoutMultiplier = 2
        try throwDrawn(&g, 0)
        try throwDrawn(&g, 1)
        try g.apply(.claim(.win), by: 0)
        #expect(g.result?.payments == [48, -24, -12, -12])
        #expect(g.result?.lines.last?.name == "Doubles rolled")
    }

    // MARK: Matches and computer players

    @Test func theDealerDealsAgainAfterWinningAndFiveMarkersTakeTheJaiAlaiPot() throws {
        var match = Match(config: MatchConfig(rules: .filipino, hands: 16, houseRules: [.jaiAlai]), seed: 13)
        var rng = SeededRNG(seed: 13)
        var expected = [0, 0, 0, 0]
        var pots = 0
        for _ in 0..<15 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            let before = match.scores
            match.recordResult()
            let r = try #require(match.game.result)
            var change = r.payments
            if let winner = r.winner {
                expected[winner] += r.selfDrawn ? 2 : 1
                if expected[winner] >= 5 {
                    expected[winner] -= 5
                    pots += 1
                    for s in 0..<4 { change[s] += s == winner ? 12 : -4 }
                    #expect(match.pots?.last == Match.Pot(hand: match.handNumber, seat: winner, each: 4))
                }
            }
            #expect(match.markers ?? [0, 0, 0, 0] == expected)
            #expect((0..<4).map { match.scores[$0] - before[$0] } == change)
            #expect(match.scores.reduce(0, +) == 0)
            let dealer = match.game.dealer
            match.startNextHand()
            #expect(match.game.dealer == (r.winner == nil || r.winner == dealer ? dealer : (dealer + 1) % 4))
        }
        #expect(pots >= 1 && match.pots?.count == pots)
    }

    @Test func computerPlayersPlayHandsThrough() throws {
        var wins = 0, drawn = 0, total = 0, side = 0
        for seed in 1...40 {
            var game = Game(rules: .filipino, seed: UInt64(seed), houseRules: seed % 2 == 0 ? [.doubleDice] : [])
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
            #expect(!game.players.contains { $0.hand.contains { !$0.face.isSuited } }, "only suit tiles are ever held")
            side += r.sidePayments?.count ?? 0
            if r.winner != nil { wins += 1; total += r.points; #expect(r.points >= 4) } else { drawn += 1 }
        }
        print("FILIPINO wins \(wins) drawn \(drawn) average \(wins > 0 ? Double(total) / Double(wins) : 0) side payments \(side)")
        #expect(wins >= 28)
    }

    // MARK: The joker

    @Test func jokersStandForAnySuitTile() {
        func shape(_ tiles: String, melds: Int = 0, jokers: Int) -> Bool {
            FilipinoScorer.isWinningShape(TileFace.parse(tiles).counts34, melds: melds, jokers: jokers)
        }
        // 4-6 with a joker between them, and a joker to pair the lone 9.
        #expect(shape("123m 46m 789m 222p 678s 9s", jokers: 2))
        #expect(!shape("123m 46m 789m 222p 678s 9s 1p", jokers: 1))
        // Three jokers can be a whole set.
        #expect(shape("123m 456m 789m 222p 55s", jokers: 3))
        // A run filled from below: 8-9 with a joker as the 7.
        #expect(shape("89m 123p 456p 789p 222s 55s", jokers: 1))
        // Seven pairs and a set, with a joker pairing the odd tile.
        #expect(shape("1133m 5577p 2244s 9s 666p", jokers: 1))
        // Seven pairs, and an 8 and 9 that a joker makes into a run.
        #expect(shape("1133m 5577p 2244s 9s 8s 66p", jokers: 1))
        // A 5 and a 9 cannot be a set with only one joker.
        #expect(!shape("1133m 5577p 2244s 9s 5s 66p", jokers: 1))
    }

    @Test func aHandWithJokersIsPaidForTheBestTilesTheyCouldBe() throws {
        // 1-2-3 4-_-6 7-8-9 of Characters with a joker as the 5: a straight, and a full flush
        // if the other joker pairs the 9 of Characters.
        var w = ChineseWin(concealed: TileFace.parse("123m 46m 789m 222m 678m 9m JJ"), winningTile: TileFace.parse("9m")[0], selfDrawn: true, flowers: 1)
        w.flowerTiles = TileFace.parse("E")
        let score = try #require(FilipinoScorer.score(w))
        let names = Set(score.lines.map(\.name))
        #expect(names.isSuperset(of: ["Going out", "Full Flush", "Concealed Hand"]))
        // Worth as much read as a straight as it is read as seven pairs and a set.
        #expect(names.contains("Pure Straight") || names.contains("Seven Pairs"))
        #expect(score.points >= 4 + 2 + 2 + 1)
    }

    @Test func theTileTurnedUpMakesEveryCopyAJoker() throws {
        // The back of the wall starts with the replacements for the three winds, then a 9 of
        // Dots: that is the tile turned up.
        var g = game(["123m 46m 789m 222p 678s 9s 9p", flowered, flowered, flowered], replacements: "1s 1s 1s 9p", draws: "9s 3s 3s 3s 3s", rules: [.filipinoJoker])
        #expect(g.wildFace == TileFace.parse("9p")[0])
        let joker = try tile(g, 0, "9p")
        let ordinary = try tile(g, 0, "9s")
        #expect(g.isWild(joker) && !g.isWild(ordinary))
        // Seventeen tiles: the joker is the 5 of Characters, and the two 9s of Bamboo pair up.
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        #expect(r.winner == 0 && r.lines.contains { $0.name == "Going out" })
        #expect(r.payments.reduce(0, +) == 0 && r.payments[0] > 0)

        // Without the rule the same tiles are not a hand, and nothing is wild.
        let plain = game(["123m 46m 789m 222p 678s 9s 9p", flowered, flowered, flowered], replacements: "1s 1s 1s 9p", draws: "9s 3s 3s 3s 3s")
        #expect(plain.wildFace == nil && plain.turnOptions(for: 0)?.canWin == false)
    }

    @Test func aJokerHelpsToPongAndADiscardedJokerIsDead() throws {
        // Seat 1 holds one 5 of Characters and a joker (a 9 of Dots).
        var g = game(["5m 9p 147m 258m 147p 258p 14s", "5m 9p 147m 28m 147p 258p 147s", flowered, flowered],
                     replacements: "1s 1s 9p", draws: "3s 3s 3s 3s 3s 3s 3s 3s", rules: [.filipinoJoker])
        #expect(g.wildFace == TileFace.parse("9p")[0])
        try g.apply(.discard(try tile(g, 0, "9p").id), by: 0)
        #expect(g.phase == .turn && g.current == 1, "nobody may take a discarded joker")
        try throwDrawn(&g, 1)
        for seat in 2...3 { try throwDrawn(&g, seat) }
        try g.apply(.discard(try tile(g, 0, "5m").id), by: 0)
        #expect(g.claimOptions(for: 1) == [.pung])
        try g.apply(.claim(.pung), by: 1)
        let meld = try #require(g.players[1].melds.first)
        #expect(meld.face == TileFace.parse("5m")[0] && meld.tiles.contains { g.isWild($0) })
    }

    @Test func allFourJokersWinOnTheSpot() throws {
        // The dealer holds three 9s of Dots, and the fourth is the tile turned up at the back
        // of the wall. A secret kang draws it as the replacement.
        var g = game(["999p 1111m 258m 147p 25p 1s", flowered, flowered, flowered], replacements: "1s 1s 1s 9p", draws: "3s 3s 3s", rules: [.filipinoJoker])
        #expect(g.wildFace == TileFace.parse("9p")[0] && g.phase == .turn)
        try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == 0 && r.headline == "Pop eye" && r.points == 4)
        // 8 from each for the win, on top of 2 each for the secret and 1 each for no flowers at the deal.
        #expect(r.payments == [33, -11, -11, -11])
    }

    @Test func computerPlayersPlayWithTheJoker() throws {
        var wins = 0, wild = 0
        for seed in 1...30 {
            var game = Game(rules: .filipino, seed: UInt64(seed), houseRules: [.filipinoJoker])
            #expect(game.wildFace?.isSuited == true)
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
            if let winner = r.winner {
                wins += 1
                wild += game.players[winner].hand.filter { game.isWild($0) }.count
            }
        }
        print("FILIPINO JOKER wins \(wins) jokers in winning hands \(wild)")
        #expect(wins >= 24)
    }
}
