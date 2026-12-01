import Foundation
import Testing
@testable import MahjongCore

@Suite struct SichuanTests {
    // MARK: Scoring

    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false, void: Suit? = .bamboo) -> ChineseWin {
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0], selfDrawn: selfDrawn)
        w.voidSuit = void
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func kong(_ tile: String) -> ChineseMeld { ChineseMeld(.kong, TileFace.parse(tile)[0]) }

    private func fan(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (SichuanScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    @Test func eachFanDoublesTheHandUpToTheCap() {
        #expect((0...6).map(SichuanScorer.value) == [1, 2, 4, 8, 8, 8, 8])
        #expect(RuleSet.sichuan.makeTiles().count == 108)
        #expect(!RuleSet.sichuan.makeTiles().contains { !$0.face.isSuited })
        #expect(RuleSet.sichuan.standardMinimum == 0 && RuleSet.sichuan.amount(2) == "2 fan")
    }

    @Test func aPlainHandWinsForNoFan() {
        let w = win("123m 456m 789p 234p 55m", on: "5m")
        #expect(fan(w) == ["Plain Hand": 0])
        #expect(SichuanScorer.score(w)?.points == 0)
        #expect(fan(win("123m 456m 789p 234p 55m", on: "5m", selfDrawn: true)) == ["Self-Draw": 1])
    }

    @Test func theHandPatterns() {
        #expect(fan(win("999p 777m 33m", melds: [pung("2m"), pung("5p")], on: "3m")) == ["All Pungs": 1])
        #expect(fan(win("3m 3m", melds: [pung("2m"), pung("5p"), pung("9p"), pung("7m")], on: "3m")) == ["All Pungs": 1, "Golden Hook": 1])
        #expect(fan(win("123m 456m 789m 234m 55m", on: "5m")) == ["Full Flush": 2])
        #expect(fan(win("234m 456m 678p 234p 55m", on: "5m")) == ["All Simples": 1])
        #expect(fan(win("123m 789m 123p 789p 99m", on: "9m")) == ["Terminals in Every Set": 2])
        #expect(fan(win("1122m 3344m 5566p 99p", on: "9p")) == ["Seven Pairs": 2])
    }

    @Test func everyFourOfAKindIsARoot() {
        #expect(fan(win("1111m 3344m 5566p 99p", on: "9p")) == ["Seven Pairs": 2, "Root": 1])
        #expect(fan(win("345m 456p 789p 66m", melds: [kong("2m")], on: "6m"))["Root"] == 1)
        // Four of a tile held as a pung and a run, never declared: still a root.
        #expect(fan(win("222m 234m 456p 789p 55m", on: "5m"))["Root"] == 1)
    }

    @Test func theCapHoldsABigHandToEight() {
        let big = win("1111m 2233m 4455m 66m", on: "6m", selfDrawn: true)
        let score = SichuanScorer.score(big)
        #expect((score?.points ?? 0) >= 6, "seven pairs, full flush, a root and self-draw")
        #expect(SichuanScorer.value(fan: score?.points ?? 0) == 8)
    }

    @Test func aHandStillHoldingTheSuitGivenUpCannotWin() {
        #expect(SichuanScorer.score(win("123m 456m 789p 234s 55m", on: "5m", void: .bamboo)) == nil)
        #expect(SichuanScorer.score(win("123m 456m 789p 234s 55m", on: "5m", void: nil)) == nil, "three suits are never a hand")
        #expect(SichuanScorer.score(win("123m 456m 789p 234p 55m", on: "5m", void: .bamboo)) != nil)
    }

    // MARK: Play

    private let filler = "147m 258m 369m 1479p"

    /// A hand in which everyone gives up Bamboo unless told otherwise.
    private func game(_ hands: [String], wall: String, dealer: Seat = 0, voids: [Suit] = [.bamboo, .bamboo, .bamboo, .bamboo]) throws -> Game {
        var g = Game(rules: .sichuan, hands: hands.map(TileFace.parse), wall: TileFace.parse(wall), dealer: dealer)
        #expect(g.phase == .voiding)
        for seat in 0..<4 { try g.apply(.voidSuit(voids[seat]), by: seat) }
        #expect(g.phase == .turn && g.current == dealer)
        return g
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    @Test func everyoneNamesASuitBeforePlayStarts() throws {
        var g = Game(rules: .sichuan, seed: 9)
        #expect(g.tileCount == 108 && g.phase == .voiding)
        #expect(g.seatsToAct == [0, 1, 2, 3])
        #expect(throws: GameError.self) { try g.apply(.discard(g.players[g.dealer].hand[0].id), by: g.dealer) }
        try g.apply(.voidSuit(.dots), by: 2)
        #expect(g.seatsToAct == [0, 1, 3])
        #expect(throws: GameError.self) { try g.apply(.voidSuit(.bamboo), by: 2) }
        for seat in [0, 1, 3] { try g.apply(.voidSuit(.characters), by: seat) }
        #expect(g.phase == .turn && g.voided == [.characters, .characters, .dots, .characters])
    }

    @Test func theSuitGivenUpHasToBeThrownFirst() throws {
        var g = try game(["123m 456m 789m 11p 5s 7s", filler, filler, filler], wall: "2p 2p 2p 3p 3p 3p 9s")
        let options = try #require(g.turnOptions(for: 0))
        #expect(!options.barredDiscards.isEmpty && options.barredDiscards.allSatisfy { $0.suit != .bamboo })
        #expect(throws: GameError.self) { try g.apply(.discard(try tile(g, 0, "1m").id), by: 0) }
        try g.apply(.discard(try tile(g, 0, "5s").id), by: 0)
        #expect(g.players[0].discards.count == 1)
    }

    @Test func thereAreNoChowsAndATileOfTheSuitGivenUpCannotBeCalled() throws {
        // Seat 1 follows the dealer and holds 2-3 of Dots and a pair of 9 of Dots.
        var g = try game(["123m 456m 789m 11p 1p 9p 5s", "1477m 258m 36m 23p 99p", filler, filler],
                         wall: "6m 6m 6m 6m 4m 4m 4m 2p 2p 2p 3p 3p 3p 8m")
        try g.apply(.discard(try tile(g, 0, "5s").id), by: 0)
        #expect(g.phase == .turn && g.current == 1, "nobody can use a Bamboo tile")
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        for seat in 2...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        try g.apply(.discard(try tile(g, 0, "1p").id), by: 0)
        #expect(g.phase == .turn, "1-2-3 would be a chow, and there are none")
        for seat in 1...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        try g.apply(.discard(try tile(g, 0, "9p").id), by: 0)
        #expect(g.phase == .claims && g.claimOptions(for: 1) == [.pung])
    }

    @Test func aConcealedKongIsPaidAtOnceByEveryoneStillPlaying() throws {
        var g = try game(["1111m 456m 789m 22p 5p", filler, filler, filler], wall: "6p 2p 2p 3p 3p 3p 8p")
        let events = try g.apply(.concealedKong(TileFace.parse("1m")[0]), by: 0)
        #expect(g.ledger == [6, -2, -2, -2])
        #expect(events.contains(.kongPaid(0, 6)))
        #expect(g.phase == .turn && g.current == 0, "the replacement tile is drawn")
    }

    @Test func aWinOnADiscardIsPaidByTheDiscarderAndPlayGoesOn() throws {
        // Seat 0 waits on 2 or 5 of Dots; the dealer (seat 3) throws a 5.
        var g = try game(["123m 456m 789m 22p 55p", filler, filler, "5p 147m 258m 369m 147p"], wall: "8p 8p 8p 6p 6p 6p 3p 3p 3p 4p", dealer: 3)
        try g.apply(.discard(try tile(g, 3, "5p").id), by: 3)
        try g.apply(.claim(.win), by: 0)
        #expect(g.phase == .turn, "the hand is not over")
        #expect(g.hasWon(0) && g.wonSeats == [0])
        // All Pungs? No: three runs and a pung of fives. A plain hand, worth 1.
        #expect(g.ledger == [1, 0, 0, -1])
        #expect(g.current == 1, "the player after the winner draws next")
        // The winner is never asked to do anything again.
        var rng = SeededRNG(seed: 1)
        while g.phase != .finished {
            #expect(!g.seatsToAct.contains(0))
            let seat = try #require(g.seatsToAct.first)
            _ = try g.apply(Bot(level: .expert).decide(g, seat: seat, rng: &rng), by: seat)
        }
        #expect(g.result?.winner == 0)
        #expect(g.result?.payments.reduce(0, +) == 0)
        #expect(g.result?.nextDealer == 0, "the first to win deals next")
    }

    @Test func aSelfDrawnWinIsPaidByEveryoneStillPlaying() throws {
        var g = try game(["123m 456m 789m 22p 55p", filler, filler, filler], wall: "8p 8p 8p 6p 6p 6p 3p 3p 3p 2p")
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        // Self-Draw is one fan: 2 from each of three.
        #expect(g.ledger == [6, -2, -2, -2])
        #expect(g.phase == .turn && g.current == 1)
        // A later self-drawn win is paid only by the two still in.
        #expect(g.hasWon(0))
    }

    @Test func severalPlayersCanWinOnTheSameDiscard() throws {
        var g = try game(["123m 456m 789m 22p 55p", "5p 147m 258m 369m 147p", "234m 456m 678m 55p 88p", filler],
                         wall: "9p 9p 9p 6p 6p 6p 3p 3p 3p 4p", dealer: 1)
        try g.apply(.discard(try tile(g, 1, "5p").id), by: 1)
        try g.apply(.claim(.win), by: 0)
        try g.apply(.claim(.win), by: 2)
        #expect(Set(g.wonSeats ?? []) == [0, 2])
        // Seat 2's hand is all simples (1 fan, so 2); seat 0's is plain (1).
        #expect(g.ledger == [1, -3, 2, 0])
        // Turn order from the discarder is seats 2, 3, 0, so seat 0 is the last winner and the
        // player after it, the discarder, draws next.
        #expect(g.phase == .turn && g.current == 1, "play resumes after the last winner")
    }

    @Test func withFourTilesLeftAHandThatCanWinMust() throws {
        var g = try game(["123m 456m 789m 22p 55p", filler, filler, filler], wall: "8p 8p 2p")
        let options = try #require(g.turnOptions(for: 0))
        #expect(options.canWin && options.mustWin)
        #expect(throws: GameError.self) { try g.apply(.discard(try tile(g, 0, "1m").id), by: 0) }
        try g.apply(.declareWin, by: 0)
        #expect(g.hasWon(0))
    }

    @Test func whenTheWallRunsOutThoseNotReadyPayThoseWhoAre() throws {
        // Seat 0 is ready for a small hand and seat 3 for a big one. Seat 1 is not ready and
        // has made a kong. Seat 2 still holds the Bamboo it gave up.
        var g = try game(["123m 456m 789m 22p 55p", "9999p 147m 258m 36m 1p", "147m 258m 369m 12p 5s 7s", "1112345678999m"],
                         wall: "4p 3p 8p")
        try g.apply(.discard(try tile(g, 0, "8p").id), by: 0)
        #expect(g.current == 1 && g.phase == .turn)
        try g.apply(.concealedKong(TileFace.parse("9p")[0]), by: 1)
        #expect(g.ledger == [-2, 6, -2, -2])
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.title == "Drawn hand")
        #expect(r.note == "Ready: @0, @3. Not ready: @1. Still holding the suit they gave up: @2")
        // The kong money goes back. Seat 2 pays 8 to each ready player. Seat 1 pays seat 0 its
        // best hand (a self-drawn plain hand, 2) and seat 3 its best (capped at 8).
        #expect(r.payments == [10, -10, -16, 16])
        #expect(r.nextDealer == 0, "the deal stays put after a drawn hand")
    }

    // MARK: Matches and computer players

    @Test func theFirstWinnerDealsTheNextHand() throws {
        var match = Match(config: MatchConfig(rules: .sichuan, hands: 6), seed: 21)
        var rng = SeededRNG(seed: 21)
        for _ in 0..<5 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            match.recordResult()
            let expected = try #require(match.game.result?.nextDealer)
            #expect(expected == (match.game.wonSeats?.first ?? match.game.dealer))
            match.startNextHand()
            #expect(match.game.dealer == expected)
            #expect(match.scores.reduce(0, +) == 0)
        }
    }

    @Test func computerPlayersPlayHandsThroughWithSeveralWinners() throws {
        var winners = 0, drawn = 0
        for seed in 1...30 {
            var game = Game(rules: .sichuan, seed: UInt64(seed))
            var rng = SeededRNG(seed: UInt64(seed))
            var steps = 0
            while game.phase != .finished {
                steps += 1
                #expect(steps < 3000)
                let seat = try #require(game.seatsToAct.first)
                #expect(!game.hasWon(seat))
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
            }
            let r = try #require(game.result)
            #expect(r.payments.reduce(0, +) == 0)
            winners += game.wonSeats?.count ?? 0
            if game.wonSeats?.isEmpty ?? true { drawn += 1 }
            // Nobody who won still holds the suit they gave up.
            for seat in game.wonSeats ?? [] {
                let gone = try #require(game.voided?[seat] ?? nil)
                #expect(!game.players[seat].hand.contains { $0.face.suit == gone })
            }
        }
        #expect(winners >= 60, "most hands should see two or three winners, got \(winners) in 30 hands")
        print("SICHUAN winners \(winners) in 30 hands, \(drawn) with none")
    }
}
