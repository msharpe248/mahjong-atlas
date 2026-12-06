import Foundation
import Testing
@testable import MahjongCore

private func totalTiles(_ g: Game) -> Int {
    // Counted independently of the engine's own tally, including riichi's indicator tiles.
    g.wall.count + (g.indicators?.count ?? 0)
        + g.players.reduce(0) { $0 + $1.hand.count + $1.flowers.count + $1.discards.count + $1.melds.reduce(0) { $0 + $1.tiles.count } }
}

/// Plays random legal moves until the hand ends, checking invariants after every action.
private func playRandomly(_ game: inout Game, seed: UInt64, winChance: Double = 1) throws {
    var rng = SeededRNG(seed: seed)
    let expected = game.rules == .american ? 152 : game.rules == .riichi ? 136 : game.rules == .sichuan ? 108
        : game.rules == .vietnamese ? (game.vietnamese?.tileCount ?? 160) : 144
    var steps = 0
    while game.phase != .finished {
        steps += 1
        #expect(steps < 5000)
        guard let seat = game.seatsToAct.randomElement(using: &rng) else { Issue.record("nobody to act"); return }
        let hand = game.players[seat].hand
        let action: Action
        switch game.phase {
        case .voiding:
            action = .voidSuit(Suit.allCases.randomElement(using: &rng)!)
        case .opening:
            // Vietnamese: some of the jokers held, or none.
            let able = hand.filter { game.isWild($0) || game.isBonusTile($0.face) }
            action = .setAside(able.filter { _ in Bool.random(using: &rng) }.map(\.id))
        case .charleston:
            let c = game.charleston!
            switch c.step {
            case .vote: action = .charlestonVote(Bool.random(using: &rng))
            case .courtesyOffer: action = .courtesyOffer(Int.random(in: 0...3, using: &rng))
            default:
                let need = c.step == .courtesyPass ? c.agreed[seat] : (c.step.allowsBlind ? Int.random(in: 0...3, using: &rng) : 3)
                action = .charlestonPass(hand.filter { !$0.face.isJoker }.shuffled(using: &rng).prefix(need).map(\.id))
            }
        case .turn:
            let o = game.turnOptions(for: seat)!
            if o.canWin && Double.random(in: 0..<1, using: &rng) < winChance {
                action = .declareWin
            } else if o.canAbort && Bool.random(using: &rng) {
                action = .abortHand
            } else if let id = o.mustDiscard {
                action = .discard(id)
            } else if let id = o.riichiDiscards.first, Bool.random(using: &rng) {
                action = .riichi(id)
            } else if let k = o.concealedKongs.first, Bool.random(using: &rng) {
                action = .concealedKong(k)
            } else if let k = o.addKongs.first, Bool.random(using: &rng) {
                action = .addKong(k)
            } else if let x = o.jokerExchanges.first, Bool.random(using: &rng) {
                action = .exchangeJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex)
            } else if let b = o.bounces.first, Bool.random(using: &rng) {
                action = .bounce(handTileID: b.handTileID, meldIndex: b.meldIndex)
            } else if let id = o.setAside.randomElement(using: &rng), Bool.random(using: &rng) {
                action = .setAside([id])
            } else {
                // Riichi bars throwing back a tile that swaps with the one just called.
                let free = hand.filter { !o.barredDiscards.contains($0.face) }
                action = .discard((free.isEmpty ? hand : free).randomElement(using: &rng)!.id)
            }
        case .claims, .robKong:
            let options = game.claimOptions(for: seat)
            #expect(!options.isEmpty || game.alwaysAsked?.contains(seat) == true)
            action = .claim(options.isEmpty || Bool.random(using: &rng) ? .pass : options.randomElement(using: &rng)!)
        case .finished:
            return
        }
        let before = game.pile.map(\.id)
        try game.apply(action, by: seat)
        #expect(totalTiles(game) == expected)
        // The shared pile holds exactly the discards on the table, keeps its order, and only
        // ever grows at the end.
        let after = game.pile.map(\.id)
        #expect(Set(after) == Set(game.players.flatMap(\.discards).map(\.id)) && Set(after).count == after.count)
        let kept = after.filter(before.contains)
        #expect(kept == before.filter(after.contains))
        #expect(Array(after.prefix(kept.count)) == kept, "new discards go on the end of the pile")
        if case .discard(let id) = action { #expect(after.last == id) }
        if game.phase == .turn {
            let p = game.players[game.current]
            let melded = game.rules.isClassic ? 3 * p.melds.count : p.melds.reduce(0) { $0 + $1.tiles.count }
            #expect(p.hand.count + melded == (game.rules.isClassic ? game.rules.handSize + 1 : 14), "current player should hold a full hand")
        }
    }
    let r = game.result!
    if game.rules == .riichi {
        // Riichi stakes go onto the table, so a drawn hand can leave points unclaimed.
        let staked = (0..<4).filter { game.hasDeclaredRiichi($0) }.count
        #expect(r.payments.reduce(0, +) == (r.winner == nil ? -1000 * staked : 0) || r.winner != nil)
        if r.note != nil { #expect(r.dealerKeeps == true && r.winner == nil) }
    } else {
        #expect(r.payments.reduce(0, +) == 0)
    }
    // In Sichuan a winner may have paid out more for kongs than the win brought in.
    if let w = r.winner, game.rules != .sichuan { #expect(r.payments[w] > 0) }
}

@Suite struct GameTests {
    @Test func dealsChinese() {
        let g = Game(rules: .chinese, seed: 7)
        #expect(totalTiles(g) == 144)
        #expect(g.phase == .turn && g.current == 0)
        #expect(g.players[0].hand.count == 14)
        #expect(g.players[1].hand.count == 13)
        #expect(g.players.allSatisfy { p in !p.hand.contains { $0.face.isFlower } })
    }

    @Test func dealsAmericanIntoCharleston() {
        let g = Game(rules: .american, dealer: 2, seed: 7)
        #expect(totalTiles(g) == 152)
        #expect(g.phase == .charleston)
        #expect(g.players[2].hand.count == 14)
        #expect(g.seatsToAct == [0, 1, 2, 3])
        #expect(g.seatWind(2) == .east && g.seatWind(3) == .south)
    }

    @Test(arguments: 1...60) func randomChineseHands(seed: Int) throws {
        var g = Game(rules: .chinese, dealer: seed % 4, seed: UInt64(seed))
        try playRandomly(&g, seed: UInt64(seed) &* 31)
    }

    @Test(arguments: 1...40) func randomHongKongHands(seed: Int) throws {
        var g = Game(rules: .hongKong, dealer: seed % 4, seed: UInt64(seed))
        try playRandomly(&g, seed: UInt64(seed) &* 31)
        #expect(g.phase == .finished)
        if let r = g.result, r.winner != nil {
            #expect(r.payments.reduce(0, +) == 0)
            #expect(r.points >= 3, "three faan to go out")
        }
    }

    @Test(arguments: 1...40) func randomTaiwaneseHands(seed: Int) throws {
        var g = Game(rules: .taiwanese, dealer: seed % 4, seed: UInt64(seed))
        #expect(g.players[(g.dealer + 1) % 4].hand.count == 16)
        try playRandomly(&g, seed: UInt64(seed) &* 31)
        #expect(g.phase == .finished)
        #expect(g.wall.count >= 16 || g.result?.winner != nil, "the last sixteen tiles are never drawn")
    }

    @Test(arguments: 1...60) func randomRiichiHands(seed: Int) throws {
        var g = Game(rules: .riichi, dealer: seed % 4, seed: UInt64(seed))
        #expect(g.indicators?.count == 10)
        #expect(g.doraIndicators.count == 1)
        try playRandomly(&g, seed: UInt64(seed) &* 31)
        #expect(g.phase == .finished)
        #expect(g.wall.count >= 4 || g.result?.winner != nil, "the four replacement tiles are never drawn as ordinary tiles")
        if let r = g.result, r.winner != nil {
            #expect(r.points >= 1, "a hand needs a yaku")
            #expect(r.payments.reduce(0, +) == 0)
        }
    }

    @Test(arguments: 1...40) func randomRiichiHandsWithEveryHouseRule(seed: Int) throws {
        var g = Game(rules: .riichi, dealer: seed % 4, seed: UInt64(seed), houseRules: [.redFives, .abortiveDraws])
        try playRandomly(&g, seed: UInt64(seed) &* 17)
        #expect(g.phase == .finished)
    }

    @Test(arguments: 1...60) func randomSichuanHands(seed: Int) throws {
        var g = Game(rules: .sichuan, dealer: seed % 4, seed: UInt64(seed))
        #expect(g.phase == .voiding && g.seatsToAct.count == 4)
        try playRandomly(&g, seed: UInt64(seed) &* 13)
        #expect(g.phase == .finished)
        let won = g.wonSeats ?? []
        #expect(won.count <= 3 && Set(won).count == won.count)
        #expect(g.wall.isEmpty || won.count == 3, "the hand runs until three have won or the wall is gone")
        #expect(g.result?.winner == won.first)
    }

    @Test(arguments: 1...60) func randomAmericanHands(seed: Int) throws {
        var g = Game(rules: .american, dealer: seed % 4, seed: UInt64(seed))
        try playRandomly(&g, seed: UInt64(seed) &* 17)
    }

    /// A seat that calls tiles unprompted is asked about every discard, claimable or not.
    @Test(arguments: 1...20) func randomHandsWithEveryoneAlwaysAsked(seed: Int) throws {
        var g = Game(rules: seed % 2 == 0 ? .chinese : .american, dealer: seed % 4, seed: UInt64(seed), charleston: false)
        g.alwaysAsked = [0, 1, 2, 3]
        try playRandomly(&g, seed: UInt64(seed) &* 13)
    }

    @Test func alwaysAskedSeatIsAskedAboutADiscardItCannotClaim() throws {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        func deal() -> Game {
            Game(rules: .chinese, hands: [filler, filler, filler, filler], wall: TileFace.parse("9p 9p 9p 9p 5s 5s"))
        }
        // Normally nobody can use the 1 Characters, so play moves straight on to seat 1's draw.
        var plain = deal()
        try plain.apply(.discard(plain.players[0].hand[0].id), by: 0)
        #expect(plain.phase == .turn && plain.current == 1)

        // With seat 2 always asked, the hand waits for seat 2 and nobody else.
        var asked = deal()
        asked.alwaysAsked = [2]
        try asked.apply(.discard(asked.players[0].hand[0].id), by: 0)
        #expect(asked.phase == .claims)
        #expect(asked.seatsToAct == [2])
        #expect(asked.claimOptions(for: 2).isEmpty)
        #expect(throws: GameError.self) { try asked.apply(.claim(.pung), by: 2) }
        #expect(asked.phase == .claims, "a refused claim leaves the window open")
        try asked.apply(.claim(.pass), by: 2)
        #expect(asked.phase == .turn && asked.current == 1)
    }

    // MARK: Relaxed scoring

    /// Seat 3 discards the 3 Dots, which completes seat 0's hand for 7 points.
    private func sevenPointHandOffered(minimum: Int?) throws -> Game {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .chinese,
                        hands: [TileFace.parse("11m 24p 456p 456s 789s"), filler, filler, TileFace.parse("3p 147m 258p 369s ESW")],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        game.minimumPoints = minimum
        let three = try #require(game.players[3].hand.first { $0.face == TileFace.parse("3p")[0] })
        try game.apply(.discard(three.id), by: 3)
        return game
    }

    @Test func aHandShortOfEightPointsCannotGoOutUnderTheOfficialRules() throws {
        let game = try sevenPointHandOffered(minimum: nil)
        #expect(game.pointsToGoOut == 8)
        #expect(!game.claimOptions(for: 0).contains(.win))
    }

    @Test func relaxedScoringLetsAnyCompleteHandGoOut() throws {
        var game = try sevenPointHandOffered(minimum: 0)
        #expect(game.pointsToGoOut == 0)
        #expect(game.claimOptions(for: 0).contains(.win))
        try game.apply(.claim(.win), by: 0)
        #expect(game.phase == .finished)
        let result = try #require(game.result)
        #expect(result.winner == 0)
        #expect(result.points == 7, "the hand is still scored in full")
        // The discarder pays the basic 8 plus the hand; the other two pay the basic 8.
        #expect(result.payments == [8 + 7 + 8 + 8, -8, -8, -(8 + 7)])
    }

    @Test func aMatchPassesItsMinimumToEveryHand() {
        var relaxed = MatchConfig(rules: .chinese, hands: 2)
        #expect(!relaxed.relaxedScoring)
        relaxed.relaxedScoring = true
        #expect(relaxed.minimumPoints == 0)
        #expect(Match(config: relaxed, seed: 3).game.pointsToGoOut == 0)
        #expect(Match(config: MatchConfig(rules: .chinese), seed: 3).game.pointsToGoOut == 8)
    }

    @Test func aMatchSavedBeforeRelaxedScoringStillLoads() throws {
        // What a saved configuration looked like before the option existed.
        let old = #"{"rules":"chinese","hands":4,"botLevels":["intermediate","intermediate","intermediate"],"names":["You","Mei","Arthur","Sofia"],"charleston":true}"#
        let config = try JSONDecoder().decode(MatchConfig.self, from: Data(old.utf8))
        #expect(config.minimumPoints == nil)
        #expect(!config.relaxedScoring)
        // And a relaxed one survives a round trip.
        var relaxed = config
        relaxed.relaxedScoring = true
        let copy = try JSONDecoder().decode(MatchConfig.self, from: JSONEncoder().encode(relaxed))
        #expect(copy.relaxedScoring)
    }

    @Test(arguments: 1...12) func computerPlayersFinishRelaxedHands(seed: Int) throws {
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1, botLevels: [.beginner, .intermediate, .expert], minimumPoints: 0),
                          seed: UInt64(seed))
        var rng = SeededRNG(seed: UInt64(seed))
        var steps = 0
        while match.game.phase != .finished {
            steps += 1
            #expect(steps < 2000)
            let seat = try #require(match.game.seatsToAct.first)
            let level: BotLevel = seat == 0 ? .expert : match.config.botLevels[seat - 1]
            _ = try match.game.apply(Bot(level: level).decide(match.game, seat: seat, rng: &rng), by: seat)
        }
        #expect(match.game.result != nil)
    }

    @Test func relaxedHandsAreWonMoreOftenThanOfficialOnes() throws {
        func wins(minimum: Int?) throws -> Int {
            var won = 0
            for seed in 1...30 {
                var game = Game(rules: .chinese, seed: UInt64(seed))
                game.minimumPoints = minimum
                var rng = SeededRNG(seed: UInt64(seed))
                while game.phase != .finished {
                    let seat = try #require(game.seatsToAct.first)
                    _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
                }
                if game.result?.winner != nil { won += 1 }
            }
            return won
        }
        let official = try wins(minimum: nil), relaxed = try wins(minimum: 0)
        #expect(relaxed >= official, "relaxed \(relaxed) of 30, official \(official) of 30")
        #expect(relaxed >= 24, "nearly every relaxed hand should end in a win, got \(relaxed) of 30")
    }

    @Test func charlestonMovesTilesAround() throws {
        var g = Game(rules: .american, seed: 3)
        let before = g.players.map { Set($0.hand.map(\.id)) }
        let passed = (0..<4).map { s in Array(g.players[s].hand.filter { !$0.face.isJoker }.prefix(3).map(\.id)) }
        for s in 0..<4 { try g.apply(.charlestonPass(passed[s]), by: s) }
        #expect(g.charleston?.step == .firstAcross)
        for s in 0..<4 {
            let now = Set(g.players[s].hand.map(\.id))
            #expect(now.isSuperset(of: passed[(s + 3) % 4]), "seat \(s) receives from the seat before it")
            #expect(now.isDisjoint(with: passed[s]))
            #expect(now.count == before[s].count)
        }
        // Jokers may not be passed.
        if let s = (0..<4).first(where: { g.players[$0].hand.contains { $0.face.isJoker } }) {
            let joker = g.players[s].hand.first { $0.face.isJoker }!
            let others = g.players[s].hand.filter { !$0.face.isJoker }.prefix(2).map(\.id)
            #expect(throws: GameError.self) { try g.apply(.charlestonPass([joker.id] + others), by: s) }
        }
    }

    @Test func chineseDiscardWinPaysCorrectly() throws {
        // Seat 1 waits on 5s for a Pure Straight; seat 0 (dealer) draws and discards it.
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var g = Game(rules: .chinese,
                     hands: [filler, TileFace.parse("123456789m 222p 5s"), filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p 5s"))
        #expect(g.current == 0 && g.players[0].hand.count == 14)
        let drawn = g.players[0].hand.last!
        #expect(drawn.face == TileFace.parse("5s")[0])
        try g.apply(.discard(drawn.id), by: 0)
        #expect(g.phase == .claims && g.seatsToAct == [1])
        #expect(g.claimOptions(for: 1) == [.win])
        try g.apply(.claim(.win), by: 1)
        let r = g.result!
        #expect(r.winner == 1 && r.loser == 0 && r.points == 20)
        #expect(r.payments == [-28, 44, -8, -8])
    }

    @Test func chowOnlyFromThePlayerBefore() throws {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var g = Game(rules: .chinese,
                     hands: [filler, TileFace.parse("46s 19m 19p ESWN CFP"), TileFace.parse("46s 19m 19p ESWN CFP"), filler],
                     wall: TileFace.parse("9p 9p 9p 9p 5s"))
        try g.apply(.discard(g.players[0].hand.last!.id), by: 0)
        // Only seat 1 (next in turn) may chow; seat 2 holds the same tiles but cannot.
        #expect(g.seatsToAct == [1])
        guard case .chow(let ids)? = g.claimOptions(for: 1).first else { Issue.record("expected a chow"); return }
        try g.apply(.claim(.chow(ids)), by: 1)
        #expect(g.phase == .turn && g.current == 1)
        #expect(g.players[1].melds.first?.kind == .chow)
        #expect(g.players[0].discards.isEmpty)
        #expect(g.pile.isEmpty, "a claimed discard leaves the pile")
        #expect(g.turnOptions(for: 1)?.canWin == false)
    }

    /// Seat 0 holds 6 6 7 8 of Bamboo and `discarder` throws a 6 of Bamboo.
    private func sixBambooThrown(by discarder: Seat) throws -> Game {
        let filler = TileFace.parse("147m 258p 369p ESWN")
        var hands = [TileFace.parse("6678s 19m 19p ESWN C"), filler, filler, filler]
        hands[discarder] = TileFace.parse("6s 147m 258p 39p ESWN")
        var g = Game(rules: .chinese, hands: hands, wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: discarder)
        let six = try #require(g.players[discarder].hand.first { $0.face == TileFace.parse("6s")[0] })
        try g.apply(.discard(six.id), by: discarder)
        return g
    }

    @Test func aTileYouCouldPungOrChowOffersBothFromThePlayerBefore() throws {
        // Seat 3 plays just before seat 0.
        let g = try sixBambooThrown(by: 3)
        let options = g.claimOptions(for: 0)
        #expect(options.contains(.pung))
        #expect(options.contains { if case .chow = $0 { true } else { false } }, "6-7-8 with the discard")
    }

    @Test(arguments: [1, 2]) func theSameTileFromAnyoneElseCanOnlyBePunged(discarder: Int) throws {
        let g = try sixBambooThrown(by: discarder)
        let options = g.claimOptions(for: 0)
        #expect(options.contains(.pung))
        #expect(!options.contains { if case .chow = $0 { true } else { false } })
    }

    @Test func americanSelfDrawnWinPaysDouble() throws {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var g = Game(rules: .american,
                     hands: [TileFace.parse("NNNN EEEE WWWW SS"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p"))
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        // 25-point hand, jokerless doubles it to 50, self-drawn so everyone pays double.
        #expect(g.result?.points == 50)
        #expect(g.result?.payments == [300, -100, -100, -100])
    }

    @Test func americanExposureAndJokerExchange() throws {
        let filler = TileFace.parse("147m 258p 369s ESW")
        // Seat 0 discards a North; seat 2 holds N + joker and can expose a pung or kong.
        var g = Game(rules: .american,
                     hands: [TileFace.parse("147m 258p 369s ESW N N"), filler + TileFace.parse("9p"),
                             TileFace.parse("N JJ EEEE WWW SS 1m"), filler + TileFace.parse("9p")],
                     wall: TileFace.parse("9s 9s 9s 9s 9s 9s"))
        let north = g.players[0].hand.first { $0.face == .wind(.north) }!
        try g.apply(.discard(north.id), by: 0)
        #expect(g.seatsToAct == [2])
        let options = g.claimOptions(for: 2)
        #expect(options.count == 2, "pung (N + N + joker... ) and kong")
        try g.apply(.claim(options.last!), by: 2)
        #expect(g.current == 2 && g.players[2].melds[0].kind == .kong && g.players[2].melds[0].hasJoker)
        try g.apply(.discard(g.players[2].hand.first { $0.face == TileFace.parse("1m")[0] }!.id), by: 2)
        // Seat 3 draws; seat 0 later holds a North and may swap it for a joker in seat 2's kong.
        #expect(g.current == 3)
        try g.apply(.discard(g.players[3].hand.last!.id), by: 3)
        #expect(g.current == 0)
        let x = g.turnOptions(for: 0)!.jokerExchanges
        #expect(x.count == 1 && x[0].owner == 2)
        try g.apply(.exchangeJoker(handTileID: x[0].handTileID, owner: 2, meldIndex: 0), by: 0)
        #expect(g.players[0].hand.contains { $0.face.isJoker })
        #expect(g.players[2].melds[0].tiles.filter { $0.face.isJoker }.count == 1)
    }

    @Test func gameSurvivesCoding() throws {
        var g = Game(rules: .american, seed: 11)
        try playRandomly(&g, seed: 5, winChance: 0)
        let data = try JSONEncoder().encode(g)
        let back = try JSONDecoder().decode(Game.self, from: data)
        #expect(back.result?.payments == g.result?.payments)
        #expect(back.players.map(\.hand) == g.players.map(\.hand))
    }
}
