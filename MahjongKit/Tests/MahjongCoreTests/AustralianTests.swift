import Foundation
import Testing
@testable import MahjongCore

@Suite struct AustralianTests {
    // MARK: The sheet

    /// One example of every hand on the sheet, in sheet order.
    static let examples: [(name: String, tiles: String)] = [
        ("Basic Hand", "111m 345m 999m EEE CC"),
        ("Wriggly Snake", "123456789m ESWN E"),
        ("Run, Pung and a Pair", "123456789p 222p 55p"),
        ("Dragon's Tail", "123456789s EEE CC"),
        ("Gates of Heaven", "111m 999m 2345678m 5m"),
        ("Confused Gates", "111m 999p 2345678s 3s"),
        ("Gertie's Garter", "1234567m 1234567s"),
        ("Greta's Garden", "1234567p ESWN CFP"),
        ("Five Odd Honours", "123456789m ESW CF"),
        ("Dragon Pairs", "12345678s CC FF PP"),
        ("Chinese Lantern", "1234567m 4m FFF NNN"),
        ("Scrambled Eggs", "1234567m 246p 1357s"),
        ("Silk Road", "147m 258p 369s 222m 55m"),
        ("Knitting", "1234568m 1234568p"),
        ("Triple Knitting", "13579m 13579p 1357s"),
        ("Potpourri", "222589m 45668p 789s"),
        ("Great Southern Land", "189m 789p 13s SSS CCC"),
        ("Windy Chows", "123m 456p 789s ESWN W"),
        ("Anything", "123m 456p 789s 2m 3p 4s EE"),
        ("Panda in the Bamboo Grove", "123s 123s 456s 789s 55s"),
        ("Windy Seas", "123m 567m 2m 3p 4s 6s 7m 8p NN"),
        ("White Poplar", "1m 2p 3s 4m 5p 6s 7m 8p 9s FFF PP"),
        ("Apple Blossom", "1m 2p 3s 4m 5p 6s 7m 8p 9s PPP FF"),
        ("Running Hot", "1m 2p 3s 4m 5p 6s 7m 8p 9s 2s 3m 4p CC"),
        ("Running Cold", "1m 2p 3s 4m 5p 6s 7m 8p 9s 2s 3m 4p PP"),
        ("Running Irish", "1m 2p 3s 4m 5p 6s 7m 8p 9s 2s 3m 4p FF"),
        ("Teachers", "1m 2p 3s 4m 5p 6s 7m 8p 9s ESW CF"),
        ("Western Command", "111m 555p EEE 234s 99s"),
        ("All Shook Up", "222m 777m 123p 567p E C"),
        ("Crackerjack", "222m 555p 888s WWW FF"),
        ("Feng Shui", "222m 555p 888s CFP EE"),
        ("Numbers Racket", "444m 444p 444s CCC EE"),
        ("Double Numbers", "333m 777m 333s 777s NN"),
        ("Chinese Odds", "111p 333p 555p 777p 99p"),
        ("Heads and Tails", "111m 999m 111p 999s 11s"),
        ("Imperial Jade", "222s 333s 666s FFF 88s"),
        ("Royal Ruby", "CCC 111s 555s 777s 99s"),
        ("Ruby Jade", "CCC FFF 555s 666s 22s"),
        ("Winds and Dragons", "EEE SSS WWW CCC PP"),
        ("Four Blessings", "EEE SSS WWW NNN 55m"),
        ("Three Great Scholars", "CCC FFF PPP 444m 77p"),
        ("Windy Dragons", "EE SS WW NN CCC PPP"),
        ("Unique Wonder", "19m 19p 19s ESWN CFP 9p"),
        ("Seven Odd Honours", "22m 55p 88s ESWN CFP N"),
        ("All Pair Honours", "11m 99m 11p 99s EE CC PP"),
        ("Heavenly Twins", "11223355667799p"),
        ("Wheels of Heaven", "1111p 22p 33p 55p 77p 99p"),
        ("Windfall", "ESWN 22m 33m 55m 66m 88m"),
    ]

    private func hand(_ name: String) throws -> AustralianHand {
        try #require(AustralianScorer.hands.first { $0.name == name })
    }

    private func made(_ tiles: String, melds: [ChineseMeld] = [], crossed: Set<Int> = []) -> String? {
        AustralianScorer.made(TileFace.parse(tiles).counts34, melds: melds, crossed: crossed)?.name
    }

    @Test func everyHandOnTheSheetIsFourteenTiles() {
        let hands = AustralianScorer.hands
        #expect(hands.count == 48)
        #expect(hands.map(\.id) == Array(0..<hands.count))
        #expect(Set(hands.map(\.name)).count == hands.count)
        #expect(hands[0].exposure == .basic && hands.dropFirst().allSatisfy { $0.exposure != .basic })
        for h in hands {
            #expect(!h.variants.isEmpty, "\(h.name) has no reading")
            for v in h.variants { #expect(v.size == 14, "\(h.name) has a reading of \(v.size) tiles") }
            #expect(!h.text.isEmpty && h.text.hasSuffix("."))
        }
        #expect(Self.examples.map(\.name) == hands.map(\.name), "there is an example for every hand, in order")
    }

    @Test func everyHandOnTheSheetCanBeMade() throws {
        for (name, tiles) in Self.examples {
            let faces = TileFace.parse(tiles)
            #expect(faces.count == 14, "\(name): the example has \(faces.count) tiles")
            let h = try hand(name)
            let groups = AustralianScorer.reading(h, counts: faces.counts34, melds: [])
            #expect(groups != nil, "\(name) is not read from \(tiles)")
            #expect(groups?.flatMap { $0 }.sorted() == faces.map(\.index).sorted(), "\(name): the reading uses every tile once")
            let counted = made(tiles) ?? "nothing"
            #expect(counted == name, "\(tiles) is counted as \(counted)")
        }
    }

    @Test func aHandOneTileShortIsOneAway() throws {
        for (name, tiles) in Self.examples {
            let faces = TileFace.parse(tiles)
            let h = try hand(name)
            #expect(AustralianScorer.distance(h, counts: faces.counts34, melds: []) == 0, "\(name)")
            for drop in [0, faces.count / 2, faces.count - 1] {
                var short = faces
                short.remove(at: drop)
                #expect(AustralianScorer.distance(h, counts: short.counts34, melds: []) == 1, "\(name) without \(faces[drop])")
                #expect(AustralianScorer.reading(h, counts: short.counts34, melds: []) == nil)
            }
            // Swapping one tile for one the hand has no use for leaves it one away as well.
            var swapped = faces
            swapped[0] = h.mask & (1 << 33) == 0 || name == "Basic Hand" ? TileFace.parse(name == "Basic Hand" ? "5p" : "P")[0] : TileFace.parse("5p")[0]
            if AustralianScorer.reading(h, counts: swapped.counts34, melds: []) == nil {
                #expect(AustralianScorer.distance(h, counts: swapped.counts34, melds: []) == 1, "\(name) with one tile wrong")
            }
        }
    }

    @Test func theBasicHandIsOneSuitWithOneChowAtMost() {
        #expect(made("111m 345m 999m EEE CC") == "Basic Hand")
        #expect(made("111m 555m 999m EEE 22m") == "Basic Hand", "no chow at all is fine")
        #expect(made("123m 456m 999m EEE CC") == nil, "two chows are one too many")
        #expect(made("111m 345p 999m EEE CC") == nil, "the sets must share a suit")
        // With the pair in another suit it is no Basic Hand, though the sheet has a hand for it.
        #expect(made("111m 345m 999m EEE 5p 5p") == "Western Command")
        #expect(AustralianScorer.reading(AustralianScorer.basic, counts: TileFace.parse("111m 345m 999m EEE 5p 5p").counts34, melds: []) == nil)
        #expect(made("111m 345m 999m EEE C") == nil)
    }

    @Test func aRunAcrossTheSuitsNeedsItsNeighboursInDifferentSuits() {
        #expect(made("147m 258p 369s 222m 55m") == "Silk Road")
        // 1m 2m: two neighbours in the same suit, so the run is not mixed all the way.
        #expect(made("127m 58p 369s 4p 222m 55m") == nil)
        #expect(made("1234567m 246p 1357s") == "Scrambled Eggs")
        #expect(made("1234567m 1234567p") == "Gertie's Garter", "two plain runs are Gertie's Garter, not Scrambled Eggs")
    }

    // MARK: Sets on the table

    @Test func aConcealedHandCannotHaveClaimedSets() throws {
        let cracker = try hand("Crackerjack")
        let rest = TileFace.parse("555p 888s WWW FF").counts34
        #expect(AustralianScorer.reading(cracker, counts: TileFace.parse("222m 555p 888s WWW FF").counts34, melds: []) != nil)
        #expect(AustralianScorer.reading(cracker, counts: rest, melds: [ChineseMeld(.pung, TileFace.parse("2m")[0])]) == nil)
        #expect(AustralianScorer.distance(cracker, counts: rest, melds: [ChineseMeld(.pung, TileFace.parse("2m")[0])]) == nil)
        // Four drawn from the wall and set down are still concealed.
        #expect(AustralianScorer.reading(cracker, counts: rest, melds: [ChineseMeld(.kong, TileFace.parse("2m")[0], concealed: true)]) != nil)
    }

    @Test func pungsOnTheTableMustBelongToTheHand() throws {
        let shook = try hand("All Shook Up")
        let two = TileFace.parse("2m")[0], east = TileFace.parse("E")[0]
        let rest = TileFace.parse("777m 123p 567p E C").counts34
        #expect(AustralianScorer.reading(shook, counts: rest, melds: [ChineseMeld(.pung, two)]) != nil)
        #expect(AustralianScorer.reading(shook, counts: rest, melds: [ChineseMeld(.kong, two)]) != nil, "a kong does for a pung")
        #expect(AustralianScorer.distance(shook, counts: rest, melds: [ChineseMeld(.pung, east)]) == nil, "the hand has no pung of winds")
        #expect(AustralianScorer.distance(shook, counts: rest, melds: [ChineseMeld(.chow, two)]) == nil, "its chows may not be claimed")
    }

    @Test func aClaimedChowLeavesOnlyTheBasicHand() {
        let chow = ChineseMeld(.chow, TileFace.parse("3m")[0])
        #expect(made("111m 999m EEE CC", melds: [chow]) == "Basic Hand")
        #expect(AustralianScorer.canStillMake([chow]))
        #expect(!AustralianScorer.canStillMake([chow], crossed: [0]), "with the Basic Hand crossed off, a chow leaves nothing")
        #expect(!AustralianScorer.canStillMake([chow, ChineseMeld(.chow, TileFace.parse("5m")[0])]), "and it has room for one chow only")
        #expect(AustralianScorer.canStillMake([ChineseMeld(.pung, TileFace.parse("5p")[0])], crossed: [0]))
    }

    @Test func aHandAlreadyWonWithIsCrossedOff() throws {
        let garter = try hand("Gertie's Garter")
        #expect(made("1234567m 1234567s") == "Gertie's Garter")
        // The same tiles are two runs mixed between the suits, and seven knitted pairs.
        let eggs = try hand("Scrambled Eggs")
        #expect(made("1234567m 1234567s", crossed: [garter.id]) == "Scrambled Eggs")
        #expect(made("1234567m 1234567s", crossed: [garter.id, eggs.id]) == "Knitting")
        #expect(made("111m 345m 999m EEE CC", crossed: [0]) == nil)
        // A special hand is counted before the Basic Hand, which stays on the sheet.
        #expect(made("222s 333s 666s FFF 88s") == "Imperial Jade")
        let jade = try hand("Imperial Jade").id
        #expect(made("222s 333s 666s FFF 88s", crossed: [jade]) == "Basic Hand")
    }

    // MARK: Points

    @Test func flowersScoreForTheSeatTheyBelongTo() {
        let all = (34...41).map(TileFace.init(index:))
        func points(_ flowers: [TileFace], _ seat: Wind) -> Int { AustralianScorer.bonusLines(flowers: flowers, seat: seat).reduce(0) { $0 + $1.points } }
        #expect(points([.flower(1), .season(1)], .east) == 2)
        #expect(points([.flower(1), .season(1)], .south) == 0)
        #expect(points([.flower(3), .season(2)], .west) == 1)
        #expect(points(Array(all.prefix(4)), .north) == 5, "a bouquet is four, and the player's own flower in it one more")
        #expect(points(all, .east) == 10)
        #expect(points([], .east) == 0)
    }

    private func tile(_ g: Game, _ seat: Seat, _ code: String) throws -> Tile {
        let face = TileFace.parse(code)[0]
        return try #require(g.players[seat].hand.first { $0.face == face })
    }

    /// East is fishing for a Wriggly Snake when West goes out on South's discard; North holds
    /// a flower of their own seat and one that is not.
    private func fishingGame(houseRules: [HouseRule] = []) throws -> Game {
        var g = Game(rules: .australian, hands: [
            TileFace.parse("12345678m ESWN 1p"),
            TileFace.parse("2468s 2468p EE WW C"),
            TileFace.parse("1234567m 123456s"),
            TileFace.parse("13579s 13579p 9m 4h 1h"),
        ], wall: TileFace.parse("2p 3p 5s 5s 5s 7s 9m"), dealer: 0, houseRules: houseRules)
        #expect(g.players[3].flowers.count == 2 && g.players[3].hand.count == 13)
        #expect(g.calling == [false, false, false, false])
        try g.apply(.discard(try tile(g, 0, "1p").id), by: 0)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        #expect(g.calling == [true, false, false, false], "East is one tile from a Wriggly Snake")
        #expect(g.current == 1)
        return g
    }

    @Test func mahjongScoresSixAndFishingThree() throws {
        var g = try fishingGame()
        try g.apply(.discard(try tile(g, 1, "7s").id), by: 1)
        #expect(g.claimOptions(for: 2).contains(.win))
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        #expect(r.winner == 2 && r.loser == 1 && !r.selfDrawn)
        let garter = try hand("Gertie's Garter").id
        #expect(r.headline == "Gertie's Garter" && r.cardHandID == garter)
        #expect(r.payments == [3, 0, 6, 1], "six for Mahjong, three for fishing, one for North's own flower")
        #expect(r.readySeats == [0])
        #expect(r.lines.first?.points == 6 && r.points == 6)
        #expect(r.arrangement?.flatMap { $0 }.count == 14)
    }

    @Test func theLastTileFromTheWallScoresTwoMore() throws {
        var g = Game(rules: .australian, hands: [
            TileFace.parse("123456789m ESWN"),
            TileFace.parse("2468s 2468p EE WW C"),
            TileFace.parse("1234567m 123456s"),
            TileFace.parse("13579s 13579p 99m 1p"),
        ], wall: TileFace.parse("5s 5s 5s 7s N"), dealer: 0)
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        #expect(r.headline == "Wriggly Snake" && r.selfDrawn)
        #expect(r.payments == [8, 0, 0, 0], "nobody had discarded, so nobody was fishing")
        #expect(r.lines.map(\.points) == [6, 2])
    }

    @Test func fishingAndFlowersScoreWhenTheWallRunsOut() throws {
        var g = try fishingGame()
        // Nobody claims anything and the wall is played to the end.
        var steps = 0
        while g.phase != .finished, steps < 50 {
            steps += 1
            if g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat); continue }
            let seat = g.current
            let drawn = try #require(g.lastDrawnID)
            #expect(g.turnOptions(for: seat)?.canWin != true)
            try g.apply(.discard(drawn), by: seat)
        }
        let r = try #require(g.result)
        #expect(r.winner == nil)
        // West let the 7 of Bamboo go by and was fishing too, for Gertie's Garter.
        #expect(r.payments == [3, 0, 3, 1])
        #expect(r.readySeats == [0, 2])
    }

    @Test func aKongScoresOnlyForAPlayerWhoIsFishingOrOut() throws {
        var g = Game(rules: .australian, hands: [
            TileFace.parse("5555p 333p 777p 99p E"),
            TileFace.parse("2468s 2468m EE WW C"),
            TileFace.parse("1234567m 123456s"),
            TileFace.parse("13579s 1359m 99m 1p N"),
        ], wall: TileFace.parse("1p 6s 6s 1p 8m 6m 4s S"), dealer: 0)
        // East sets down four 5s, draws a replacement from the back, and throws a wind.
        #expect(g.turnOptions(for: 0)?.concealedKongs == TileFace.parse("5p"))
        try g.apply(.concealedKong(TileFace.parse("5p")[0]), by: 0)
        try g.apply(.discard(try tile(g, 0, "E").id), by: 0)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        #expect(g.calling?[0] == false)
        #expect(g.australianLines(for: 0).isEmpty, "not fishing, so the kong scores nothing yet")
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 2)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 3)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        // East draws the 1 of Dots and throws the other wind: now one from Chinese Odds.
        #expect(g.current == 0)
        try g.apply(.discard(try tile(g, 0, "S").id), by: 0)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        #expect(g.calling?[0] == true)
        #expect(g.australianLines(for: 0).map(\.points) == [1])
    }

    // MARK: Claims

    @Test func aChowComesFromThePlayerBeforeAndOnlyOnce() throws {
        var g = Game(rules: .australian, hands: [
            TileFace.parse("1379s 2468p EE WW 9m"),
            TileFace.parse("12m 56m 999m EEW CC 1p"),
            TileFace.parse("12m 55m 5s 5s 77p 88p 99p S"),
            TileFace.parse("13579s 13579p 9s 1p N"),
        ], wall: TileFace.parse("2s 4m 2s 2s 3m"), dealer: 0)
        try g.apply(.discard(try tile(g, 0, "3m").id), by: 0)
        #expect(g.claimOptions(for: 1).count == 1, "the next player may chow")
        #expect(g.claimOptions(for: 2).isEmpty, "nobody else may")
        try g.apply(.claim(g.claimOptions(for: 1)[0]), by: 1)
        #expect(g.players[1].melds.map(\.kind) == [.chow])
        try g.apply(.discard(try tile(g, 1, "1p").id), by: 1)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 2)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 3)
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
        // East draws the 4 of Characters and throws it: South could chow with 5 6, but has a chow.
        try g.apply(.discard(try tile(g, 0, "4m").id), by: 0)
        #expect(g.claimOptions(for: 1).isEmpty, "a hand holds one chow")
    }

    @Test func aClaimThatLeavesNoHandIsNotOffered() throws {
        func game(crossed: [Int]) throws -> Game {
            var g = Game(rules: .australian, hands: [
                TileFace.parse("1379s 2468p EE WW 9m"),
                TileFace.parse("12m 56m 999m EEW CC 1p"),
                TileFace.parse("11m 55m 5s 5s 77p 88p 99p S"),
                TileFace.parse("13579s 13579p 9s 1p N"),
            ], wall: TileFace.parse("2s 2s 2s 4m 3m"), dealer: 0)
            g.crossedOff = [[], crossed, [], []]
            try g.apply(.discard(try tile(g, 0, "3m").id), by: 0)
            return g
        }
        let open = try game(crossed: []), shut = try game(crossed: [0])
        #expect(open.claimOptions(for: 1).count == 1)
        #expect(shut.claimOptions(for: 1).isEmpty, "only the Basic Hand has a chow that can be claimed")
    }

    // MARK: The match

    @Test func theMatchCrossesOffTheHandAndPassesTheDeal() throws {
        #expect(RuleSet.australian.handSize == 13 && RuleSet.australian.standardMinimum == 0 && !RuleSet.australian.dealerRepeats)
        #expect(HouseRule.allCases.filter { $0.rules == .australian }
                == [.australianGoulash, .australianGoulashPairs, .australianRepeats, .australianRoundSheets, .australianDrawKeepsDeal, .australianDrawScoresNoFishing])
        for repeats in [false, true] {
            var match = Match(config: MatchConfig(rules: .australian, hands: 4, houseRules: repeats ? [.australianRepeats] : []), seed: 3)
            let dealer = match.game.dealer
            match.game = Game(rules: .australian, hands: [
                TileFace.parse("123456789m ESWN"),
                TileFace.parse("2468s 2468p EE WW C"),
                TileFace.parse("1234567m 123456s"),
                TileFace.parse("13579s 13579p 99m 1p"),
            ], wall: TileFace.parse("5s 5s 5s 7s N"), dealer: 0)
            try match.game.apply(.declareWin, by: 0)
            match.recordResult()
            #expect(match.scores == [8, 0, 0, 0])
            let snake = try hand("Wriggly Snake").id
            #expect(match.crossedOff == (repeats ? nil : [[snake], [], [], []]))
            match.startNextHand()
            #expect(match.game.crossed(0) == (repeats ? [] : [snake]))
            #expect(match.game.crossed(1).isEmpty)
            #expect(match.game.dealer == (dealer + 1) % 4, "the deal passes whoever won")
            #expect(match.game.phase == .turn)
        }
    }

    @Test func aGoulashFollowsADrawnHandWhereItIsPlayed() throws {
        for goulash in [false, true] {
            var match = Match(config: MatchConfig(rules: .australian, hands: 4, houseRules: goulash ? [.australianGoulash] : []), seed: 3)
            match.game = try fishingGame()
            var steps = 0
            while match.game.phase != .finished, steps < 50 {
                steps += 1
                if match.game.phase == .claims, let seat = match.game.seatsToAct.first { try match.game.apply(.claim(.pass), by: seat); continue }
                try match.game.apply(.discard(try #require(match.game.lastDrawnID)), by: match.game.current)
            }
            match.recordResult()
            #expect(match.scores == [3, 0, 3, 1])
            match.startNextHand()
            #expect(match.game.phase == (goulash ? .charleston : .turn))
            #expect(match.game.isGoulash == goulash)
            #expect(match.game.tileCount == 144, "a goulash here adds no tiles")
            guard goulash else { continue }
            // Three exchanges of three tiles, and then play as usual.
            var rng = SeededRNG(seed: 1)
            var passes = 0
            while match.game.phase == .charleston, passes < 40, let seat = match.game.seatsToAct.first {
                passes += 1
                try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            #expect(match.game.phase == .turn)
            #expect(match.game.players.map(\.hand.count).sorted() == [13, 13, 13, 14])
        }
    }

    /// Plays the hand in progress until the wall runs out, everyone throwing what they draw.
    private func playToADraw(_ match: inout Match) throws {
        var steps = 0
        while match.game.phase != .finished, steps < 400 {
            steps += 1
            if match.game.phase == .claims, let seat = match.game.seatsToAct.first { try match.game.apply(.claim(.pass), by: seat); continue }
            let seat = match.game.current
            let thrown = try #require(match.game.lastDrawnID ?? match.game.players[seat].hand.last?.id)
            try match.game.apply(.discard(thrown), by: seat)
        }
    }

    /// A hand the first seat goes out with at once: a Wriggly Snake.
    private func snakeGame() -> Game {
        Game(rules: .australian, hands: [
            TileFace.parse("123456789m ESWN"), TileFace.parse("2468s 2468p EE WW C"),
            TileFace.parse("1234567m 123456s"), TileFace.parse("13579s 13579p 99m 1p"),
        ], wall: TileFace.parse("5s 5s 5s 7s N"), dealer: 0)
    }

    @Test func eastStaysAfterADrawnHandWhereThatIsPlayed() throws {
        for stays in [false, true] {
            var match = Match(config: MatchConfig(rules: .australian, hands: 8, houseRules: stays ? [.australianDrawKeepsDeal] : []), seed: 3)
            let dealer = match.game.dealer
            match.game = try fishingGame()
            try playToADraw(&match)
            match.recordResult()
            #expect(match.game.result?.winner == nil)
            match.startNextHand()
            #expect(match.game.dealer == (stays ? dealer : (dealer + 1) % 4), "after a draw East \(stays ? "stays" : "passes")")
            #expect(match.handNumber == 2)
            // A hand somebody wins moves the deal on either way.
            let before = match.game.dealer
            match.game = snakeGame()
            try match.game.apply(.declareWin, by: 0)
            match.recordResult()
            match.startNextHand()
            #expect(match.game.dealer == (before + 1) % 4)
        }
    }

    @Test func fishingScoresNothingInADrawnHandWhereThatIsPlayed() throws {
        for none in [false, true] {
            var match = Match(config: MatchConfig(rules: .australian, hands: 4, houseRules: none ? [.australianDrawScoresNoFishing] : []), seed: 3)
            match.game = try fishingGame(houseRules: match.config.activeHouseRules)
            try playToADraw(&match)
            match.recordResult()
            // With the option only the flower of a player's own seat is left: no fishing, no kongs.
            #expect(match.scores == (none ? [0, 0, 0, 1] : [3, 0, 3, 1]))
            #expect(match.game.australianFishingScores(drawn: true) == !none && match.game.australianFishingScores(drawn: false))
        }
    }

    @Test func crossingOffStartsAgainWithEachRoundWhereThatIsPlayed() throws {
        for perRound in [false, true] {
            var match = Match(config: MatchConfig(rules: .australian, hands: 8, houseRules: perRound ? [.australianRoundSheets] : []), seed: 3)
            let snake = try hand("Wriggly Snake").id
            for number in 1...4 {
                // The first seat goes out with a Wriggly Snake in the first hand, and after that nobody does.
                if number == 1 {
                    match.game = snakeGame()
                    try match.game.apply(.declareWin, by: 0)
                } else {
                    try playToADraw(&match)
                }
                match.recordResult()
                #expect(match.game.result?.winner == (number == 1 ? 0 : nil))
                match.startNextHand()
                // Four hands make a round: in the fifth the sheets are clear again, where that is played.
                let crossed = match.game.crossed(0)
                if number < 4 { #expect(crossed == [snake], "hand \(number + 1)") }
                if number == 4 { #expect(crossed == (perRound ? [] : [snake]), "the fifth hand opens a new round") }
            }
        }
    }

    @Test(arguments: [false, true])
    func aGoulashGoesRoundTheTableOrBetweenPairs(inPairs: Bool) throws {
        let options: [HouseRule] = inPairs ? [.australianGoulash, .australianGoulashPairs] : [.australianGoulash]
        var match = Match(config: MatchConfig(rules: .australian, hands: 4, houseRules: options), seed: 3)
        match.game = try fishingGame()
        try playToADraw(&match)
        match.recordResult()
        match.startNextHand()
        var g = match.game
        #expect(g.phase == .charleston && g.isGoulash && g.exchangesInPairs == inPairs)
        let east = g.dealer
        func seat(_ wind: Int) -> Seat { (east + wind) % 4 }
        // Who each player's tiles go to, by wind (0 East, 1 South, 2 West, 3 North), exchange
        // by exchange: round the table as the game comes, or between pairs where that is played.
        let targets: [[Int]] = inPairs ? [[2, 3, 0, 1], [1, 0, 3, 2], [3, 2, 1, 0]] : [[2, 3, 0, 1], [1, 2, 3, 0], [3, 0, 1, 2]]
        for (round, to) in targets.enumerated() {
            #expect(g.phase == .charleston, "exchange \(round + 1)")
            var given: [Seat: [Int]] = [:]
            for wind in 0..<4 {
                #expect(g.passTarget(of: seat(wind)) == seat(to[wind]), "exchange \(round + 1), wind \(wind)")
                given[seat(wind)] = g.players[seat(wind)].hand.prefix(3).map(\.id)
            }
            for s in 0..<4 { try g.apply(.charlestonPass(given[s] ?? []), by: s) }
            // Each player's three tiles are now with the player they were for.
            for wind in 0..<4 {
                let got = Set(g.players[seat(to[wind])].hand.map(\.id))
                #expect(Set(given[seat(wind)] ?? []).isSubset(of: got), "exchange \(round + 1), wind \(wind)")
            }
        }
        #expect(g.phase == .turn && g.current == east)
        #expect(g.players.map(\.hand.count).sorted() == [13, 13, 13, 14])
        // A British goulash goes round the table whatever the Australian game is set to.
        let british = Game(rules: .british, dealer: 1, seed: 5, goulash: true)
        #expect(british.phase == .charleston && !british.exchangesInPairs)
        #expect((0..<4).map { british.passTarget(of: $0) } == [2, 3, 0, 1])
    }

    // MARK: Computer players

    @Test(arguments: [[HouseRule](), [.australianRepeats]])
    func theComputerPlayersFinishHandsLegally(options: [HouseRule]) throws {
        var match = Match(config: MatchConfig(rules: .australian, hands: 12, houseRules: options), seed: 11)
        var rng = SeededRNG(seed: 11)
        var wins = 0
        var slowest = 0.0
        var names = Set<String>()
        while !match.isOver {
            let total = match.game.tileCount
            var steps = 0
            while match.game.phase != .finished {
                steps += 1
                #expect(steps < 2000)
                guard steps < 2000, let seat = match.game.seatsToAct.first else { break }
                let level: BotLevel = [.expert, .intermediate, .beginner, .expert][seat]
                let start = Date()
                let action = Bot(level: level).decide(match.game, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(start))
                try match.game.apply(action, by: seat)
                #expect(match.game.tileCount == total)
                for p in match.game.players { #expect(p.melds.filter { $0.kind == .chow }.count <= 1) }
            }
            let g = match.game
            let r = try #require(g.result)
            if let winner = r.winner {
                wins += 1
                let p = g.players[winner]
                let sets = p.melds.map { ChineseMeld($0.kind == .chow ? .chow : $0.kind == .pung ? .pung : .kong, $0.face, concealed: $0.concealed) }
                let hand = try #require(AustralianScorer.made(p.hand.map(\.face).counts34, melds: sets, crossed: g.crossed(winner)))
                #expect(r.cardHandID == hand.id && r.headline == hand.name)
                #expect(r.payments[winner] >= 6)
                #expect(!g.crossed(winner).contains(hand.id))
                names.insert(hand.name)
            }
            #expect(r.payments.allSatisfy { $0 >= 0 }, "points only ever go on")
            match.recordResult()
            match.startNextHand()
        }
        #expect(wins >= 7, "most hands should be won before the wall runs out; \(wins) of 12 were")
        #expect(slowest < 2, "a computer player took \(slowest) seconds over one decision")
        if !options.contains(.australianRepeats) {
            #expect(names.count >= 3, "with hands crossed off, different hands get made: \(names.sorted())")
            for s in 0..<4 { #expect(Set(match.crossedOff?[s] ?? []).count == (match.crossedOff?[s] ?? []).count) }
        }
    }
}
