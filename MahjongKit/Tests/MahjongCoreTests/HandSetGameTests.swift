import Foundation
import Testing
@testable import MahjongCore

@Suite struct BuiltInSetTests {
    @Test func everyHandOfTheSetCanBePlayed() throws {
        let set = HandSet.thompsonMaloney
        #expect(set.hands.count == 81)
        #expect(Set(set.hands.map(\.name)).count == set.hands.count)
        #expect(Set(set.hands.map(\.id)).count == set.hands.count)
        for hand in set.hands {
            #expect(hand.problem == nil, "\(hand.name): \(hand.problem ?? "")")
            #expect(try hand.size() == 14, "\(hand.name)")
            #expect(!hand.words.isEmpty)
            let a = try #require(hand.value(for: .australian))
            #expect([500, 1000, 1500, 2000].contains(a.value) && a.fishing == a.value * 2 / 5, "\(hand.name)")
            #expect(hand.value(for: .british)?.value == min(a.value, 1000), "\(hand.name)")
        }
        #expect(set.rules == [.british, .australian])
        #expect(set.isBuiltIn)
        // It survives being written out and read back.
        let again = try HandSet(text: set.text)
        #expect(again.hands.map(\.tiles) == set.hands.map(\.tiles))
        #expect(again.hands.map(\.scores) == set.hands.map(\.scores))
        #expect(again.hands.map(\.fromTheWall) == set.hands.map(\.fromTheWall))
    }

    /// Example hands, each given as tiles, for the hand they should make and one they should not.
    @Test(arguments: [
        ("Yin Yang", "1123455s 5567899p", true),
        ("Yin Yang", "1123455s 5567899s", false),
        ("Up You Go", "ESWN 2446668888p", true),
        ("Down You Go", "ESWN 2222444668m", true),
        ("Civil War", "NNN SSS 1168s 1568p", true),
        ("Sparrow's Sanctuary", "11112233446688s", true),
        ("Wriggly Dragon", "123456789p C FFF P", true),
        ("Dragon's Run", "123456789m CFP EE", true),
        ("Hachi Ban", "12345678p EE SS WW", true),
        ("Hachi Ban", "23456789p CC FF PP", true),
        ("Hachi Ban", "12345679p EE SS WW", false),
        ("Golden Gates", "22446688s 999s FFF", true),
        ("Golden Gates", "22446688s 999s CCC", false),
        ("Dragon's Gates", "2345678s 5s 111s FFF", true),
        ("Blue Mountains", "FFF 222p 444p 888p 99p", true),
        ("Blue Mountains", "FFF 222p 444p 666p 99p", false),
        ("Red Waratah", "CCC 111s 444p 666m FF", true),
        ("Red Waratah", "CCC 222s 444p 666m FF", false),
        ("Lillypilly", "FFF PP 222p 444p 666p", true),
        ("Big Robert", "1234s 2345p 4567m EE", true),
        ("Big Robert, matching runs", "2345s 2345p 2345m CC", true),
        ("Big Robert, matching runs", "1234s 2345p 4567m EE", false),
        ("Moon at Bottom of Well", "123p 345p 456p 789p 55p", true),
        ("Moon at Bottom of Well", "123p 345p 456p 678p 55p", false),
        ("Dragonette", "ESWN CC F P 2244 66s", true),
        ("Dragon's Teeth", "CCC PPP 1234567m 4m", true),
        ("Dragon's Teeth", "CCC PPP 1234567s 4s", false),
        ("Crazy Chows", "1m2p3s 2s3m4p 5p6s7m 7m8p9s 9s9p", true),
        ("All Pair Jade", "FF 22 33 44 66 88 88s", true),
        ("Numbers Doubled", "333s 555s 333p 555p EE", true),
        ("Numbers Doubled", "111s 555s 111p 555p EE", false),
        ("Imperial Jade", "FFF 234s 666s 888s 22s", true),
        ("Imperial Jade", "FFF 234s 234s 888s 66s", false),
        ("Three Philosophers", "123s 456p 789m 2s3m4p 55s", true),
        ("Windy Ones", "111s 111p 111m ESWN E", true),
    ])
    func theSetReadsExampleHands(name: String, tiles: String, made: Bool) throws {
        let set = HandSet.thompsonMaloney
        let hand = try #require(set.hands.first { $0.name == name })
        let playable = try AustralianHand(hand, value: hand.value(for: .australian), set: set.name, id: 1000, size: 14)
        let counts = TileFace.parse(tiles).counts34
        #expect(counts.reduce(0, +) == 14, "\(tiles)")
        #expect((AustralianScorer.reading(playable, counts: counts, melds: []) != nil) == made, "\(name): \(tiles)")
    }
}

@Suite struct HandSetGameTests {
    static let filler = TileFace.parse("147m 258p 369s ESWN")
    static var withSet: HandChoice { HandChoice(sets: [.thompsonMaloney], ownHandsAfter: 1) }

    @Test func anAddedHandGoesOutAndScoresItsOwnValue() throws {
        // Up You Go, one tile short, drawing the last 8.
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 8p"), added: Self.withSet, plainHandValue: 250)
        #expect(game.sheet.contains { $0.name == "Up You Go" })
        #expect(game.handScore(for: 0)?.points == 2000)
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        #expect(result.headline == "Up You Go")
        #expect(result.payments == [2000, 0, 0, 0])
        #expect((result.cardHandID ?? 0) >= AustralianHand.firstAddedID)
        #expect(game.sheetHand(result.cardHandID ?? 0)?.name == "Up You Go")
    }

    @Test func withoutTheSetTheSameTilesAreNotAHand() {
        let mine = TileFace.parse("ESWN 244666888p")
        let game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("1m 1m 1m 8p"))
        #expect(game.handScore(for: 0) == nil)
        #expect(game.sheet.count == AustralianScorer.hands.count)
        #expect(game.playedHands == nil)
    }

    @Test func theFestivalCountGivesAnAddedHandTheSameAsAnyOther() throws {
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 8p"), added: Self.withSet)
        #expect(game.handScore(for: 0)?.points == AustralianScorer.mahjong + AustralianScorer.selfPicked)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.headline == "Up You Go")
    }

    @Test func aHandWithNoValueOfItsOwnScoresThePlainAmount() throws {
        // The Basic Hand, which no set gives a value to.
        let mine = TileFace.parse("111m 222m 333m 456m E")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p E"), added: Self.withSet, plainHandValue: 250)
        #expect(game.handScore(for: 0)?.points == 250)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.headline == "Basic Hand")
        #expect(game.result?.payments[0] == 250)
    }

    @Test func aHandThatMustComeFromTheWallCannotBeClaimed() throws {
        // Seven Twins, waiting for a second 9 of Bamboo.
        let mine = TileFace.parse("11m 44m 77m 22p 55p 88p 9s")
        let thrower = TileFace.parse("9s 147m 258p 369s ESW")
        var game = Game(rules: .australian, hands: [thrower, mine, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 9s 2p"), added: Self.withSet, plainHandValue: 250)
        let nine = try #require(game.players[0].hand.first { $0.face == TileFace.parse("9s")[0] })
        try game.apply(.discard(nine.id), by: 0)
        // Nobody is offered the discard to go out on.
        #expect(!game.claimOptions(for: 1).contains { if case .win = $0 { true } else { false } })
        while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
        // Drawn from the wall, it is a hand.
        #expect(game.current == 1)
        #expect(game.handScore(for: 1)?.points == 500)
    }

    @Test func fishingScoresWhatTheNearestHandGivesForIt() throws {
        // East throws and then the wall is spent, leaving South one tile from Up You Go.
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), mine, Self.filler, Self.filler],
                        wall: [], added: Self.withSet, plainHandValue: 250)
        let line = game.australianFishingLine(for: 1)
        #expect(line.points == 800 && line.detail.contains("Up You Go"))
        // In the festival count, fishing is the same whatever it is for.
        game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), mine, Self.filler, Self.filler], wall: [], added: Self.withSet)
        #expect(game.australianFishingLine(for: 1).points == AustralianScorer.fishing)
    }

    @Test func aHandOnceMadeIsCrossedOffLikeAnyOther() throws {
        var match = Match(config: {
            var c = MatchConfig(rules: .australian, hands: 4)
            c.addedHands = Self.withSet
            c.plainHandValue = 250
            return c
        }(), seed: 5)
        #expect(match.game.handChoice != nil && match.game.plainHandValue == 250)
        #expect(match.game.sheet.count > AustralianScorer.hands.count)
        // Saving and loading keeps the hands the match began with.
        let data = try JSONEncoder().encode(match)
        match = try JSONDecoder().decode(Match.self, from: data)
        #expect(match.game.sheet.contains { $0.name == "Up You Go" })
        #expect(match.config.addedHands == Self.withSet)
    }

    /// Whole hands between computer players with the set added: nobody gets stuck, the scores
    /// are what the hands say, and no decision takes long.
    @Test(arguments: [nil, 250, -1] as [Int?])
    func computerPlayersPlayWithTheSetAdded(plain: Int?) throws {
        var slowest = 0.0, wins = 0, addedWins = 0
        var names: [String: Int] = [:]
        // -1 is the game as it comes, to compare how long a decision takes.
        let bare = plain == -1
        let plain = bare ? nil : plain
        let began = Date()
        for seed in 1...16 {
            var game = Game(rules: .australian, dealer: seed % 4, seed: UInt64(seed), added: bare ? nil : Self.withSet, plainHandValue: plain)
            var rng = SeededRNG(seed: UInt64(seed) &* 13)
            var steps = 0
            while game.phase != .finished {
                steps += 1
                guard steps < 3000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps), seed \(seed)"); break }
                let t0 = Date()
                let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(t0))
                try game.apply(action, by: seat)
            }
            let r = try #require(game.result)
            if let w = r.winner {
                wins += 1
                let hand = try #require(game.sheetHand(r.cardHandID ?? -1))
                names[hand.name, default: 0] += 1
                if !hand.isBuiltIn { addedWins += 1 }
                if let plain { #expect(r.payments[w] == (hand.value?.value ?? plain) || r.payments[w] == hand.value?.exposed) }
            }
        }
        print("PROBE \(bare ? "bare" : "set") \(Int(Date().timeIntervalSince(began))) s, plain \(plain.map(String.init) ?? "festival"): wins \(wins)/16, with added hands \(addedWins), slowest decision \(Int(slowest * 1000)) ms, hands \(names)")
        #expect(wins > 0)
        #expect(slowest < 2.0, "a decision took \(slowest) seconds")
    }
}
