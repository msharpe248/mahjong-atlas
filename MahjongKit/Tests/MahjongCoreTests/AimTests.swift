import Foundation
import Testing
@testable import MahjongCore

/// Aiming for one hand out of the closest-hands strip: the tiles in its order, the ones it has
/// no use for, the advice that follows it, and what a call would do to it.
@Suite struct AimTests {
    /// Plays a hand with the computer players, calling `look` on some turns with every hand in
    /// the strip of the player whose turn it is.
    func play(_ rules: RuleSet, seed: UInt64, look: (Game, Seat, Aim) -> Void) {
        let match = Match(config: MatchConfig(rules: rules, hands: 2), seed: seed)
        var rng = SeededRNG(seed: seed)
        var game = match.game
        var steps = 0
        while game.phase != .finished && steps < 1500 {
            steps += 1
            guard let seat = game.seatsToAct.first else { break }
            if game.phase == .turn && steps % 4 == 0 {
                let aims = Coach.chinesePlans(game, seat: seat).map { Aim.named($0.name) }
                    + Coach.cardProgress(game, seat: seat).map { Aim.card($0.hand.id) }
                for aim in aims { look(game, seat, aim) }
            }
            let action = Bot(level: .expert).decide(game, seat: seat, rng: &rng)
            _ = try? game.apply(action, by: seat)
        }
    }

    @Test(arguments: RuleSet.allCases)
    func everyTileHasItsPlaceInTheHandsOrder(_ rules: RuleSet) {
        var looked = 0
        for seed in UInt64(1)...2 {
            play(rules, seed: seed) { game, seat, aim in
                looked += 1
                guard let aimed = game.aimed(aim, for: seat) else {
                    Issue.record("\(rules) \(aim): a hand in the strip cannot be aimed for")
                    return
                }
                let hand = game.players[seat].hand
                let face = Dictionary(uniqueKeysWithValues: hand.map { ($0.id, $0.face) })
                #expect(aimed.order.sorted() == hand.map(\.id).sorted(), "\(rules) \(aim): every tile once")
                // The spare tiles are the ones the layout says the hand has no use for, and they come last.
                #expect(aimed.spare.compactMap { face[$0]?.index }.sorted() == aimed.layout.spare.map(\.index).sorted(), "\(rules) \(aim)")
                #expect(Set(aimed.order.suffix(aimed.spare.count)) == aimed.spare, "\(rules) \(aim): spare tiles at the end")
                // The rest are in the order of the parts of the hand.
                let parts = aimed.layout.groups.filter { !$0.onTable }
                    .flatMap { $0.slots.compactMap { if case .held(let f) = $0 { f } else { nil } } }
                #expect(aimed.order.dropLast(aimed.spare.count).compactMap { face[$0] } == parts, "\(rules) \(aim)")
                // Nothing wanted is listed twice, and no count is out of range.
                #expect(Set(aimed.wanted.map(\.face)).count == aimed.wanted.count)
                #expect(aimed.wanted.allSatisfy { (0...8).contains($0.unseen) })
            }
        }
        #expect(looked > 0, "\(rules): nothing was looked at")
    }

    @Test(arguments: RuleSet.allCases)
    func theAdviceIsToThrowATileTheHandHasNoUseFor(_ rules: RuleSet) {
        var advised = 0
        play(rules, seed: 3) { game, seat, aim in
            guard let aimed = game.aimed(aim, for: seat), !aimed.spare.isEmpty,
                  let options = game.turnOptions(for: seat), options.mustDiscard == nil,
                  case .discard(let id)? = Coach.suggestion(game, seat: seat, aim: aim) else { return }
            // A tile that may not be thrown this turn is the one exception.
            let barred = Set(options.barredDiscards)
            let free = game.players[seat].hand.filter { aimed.spare.contains($0.id) && !barred.contains($0.face) }
            guard !free.isEmpty else { return }
            advised += 1
            #expect(aimed.spare.contains(id), "\(rules) \(aim): advised to throw a tile the hand uses")
        }
        #expect(advised > 0, "\(rules): no advice was looked at")
    }

    /// The human holds two pungs, a pair of 3 Bamboo and 4 5 6 of Bamboo, and the player before
    /// them throws a 3 of Bamboo: it can be taken for a pung or for a chow.
    func threeBambooOffered() throws -> Game {
        let filler = TileFace.parse("147m 258p 369p ESWN")
        var hands = [TileFace.parse("111m 222p 33s 456s 79m"), filler, filler, filler]
        hands[3] = TileFace.parse("3s 147m 258p 39p ESWN")
        var game = Game(rules: .chinese, hands: hands, wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        let three = try #require(game.players[3].hand.first { $0.face == TileFace.parse("3s")[0] })
        try game.apply(.discard(three.id), by: 3)
        return game
    }

    @Test func aCallIsWeighedAgainstTheHandAimedFor() throws {
        let game = try threeBambooOffered()
        let options = game.claimOptions(for: 0)
        let chow = try #require(options.first { if case .chow = $0 { true } else { false } })
        #expect(options.contains(.pung))
        let pungs = Aim.named("All Pungs")
        #expect(Coach.effect(of: .pung, on: pungs, game: game, seat: 0) == .nearer)
        #expect(Coach.effect(of: chow, on: pungs, game: game, seat: 0) == .rulesOut)
        #expect(Coach.effect(of: .pass, on: pungs, game: game, seat: 0) == nil)
        // The advice follows the hand: an expert left to itself may do otherwise.
        #expect(Coach.suggestion(game, seat: 0, aim: pungs) == .claim(.pung))
    }

    @Test func aHandRuledOutCannotBeAimedFor() throws {
        var game = try threeBambooOffered()
        let chow = try #require(game.claimOptions(for: 0).first { if case .chow = $0 { true } else { false } })
        #expect(game.aimed(.named("All Pungs"), for: 0) != nil)
        try game.apply(.claim(chow), by: 0)
        #expect(game.players[0].melds.count == 1)
        #expect(game.aimed(.named("All Pungs"), for: 0) == nil)
    }

    /// The human holds six pairs and East. Each of the others throws an East, and then the
    /// human draws West: two singles, either of which could make the seventh pair.
    func sixPairsAndTwoSingles() throws -> Game {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .chinese, hands: [TileFace.parse("1199m 3399p 2288s E"), filler, filler, filler],
                        wall: TileFace.parse("9p 9p 9p 9p W 1p 1p 1p"), dealer: 1)
        let east = TileFace.parse("E")[0]
        for seat in 1...3 {
            let tile = try #require(game.players[seat].hand.first { $0.face == east })
            try game.apply(.discard(tile.id), by: seat)
            while game.phase == .claims, let asked = game.seatsToAct.first { try game.apply(.claim(.pass), by: asked) }
        }
        #expect(game.phase == .turn && game.current == 0)
        return game
    }

    @Test func ofTwoTilesThatWouldDoTheOneStillToBeFoundIsKept() throws {
        let game = try sixPairsAndTwoSingles()
        let hand = game.players[0].hand
        let east = try #require(hand.first { $0.face == TileFace.parse("E")[0] })
        let west = try #require(hand.first { $0.face == TileFace.parse("W")[0] })
        #expect(game.lastDrawnID == west.id)
        let aimed = try #require(game.aimed(.named("Seven Pairs"), for: 0))
        #expect(aimed.layout.away == 1)
        // Every other East has been thrown, so East can never be paired. West still can.
        #expect(aimed.spare == [east.id], "the single with no copies left is the one to let go")
        #expect(aimed.wanted == [AimedHand.Wanted(face: west.face, unseen: 3)])
        #expect(Coach.suggestion(game, seat: 0, aim: .named("Seven Pairs")) == .discard(east.id))
    }

    @Test func theAimIsSavedWithTheMatchAndEndsWithTheHand() throws {
        var match = Match(config: MatchConfig(rules: .chinese, hands: 2), seed: 5)
        // A match saved before a hand could be aimed for.
        let old = try JSONEncoder().encode(match)
        #expect(String(decoding: old, as: UTF8.self).contains("\"aim\"") == false)
        #expect(try JSONDecoder().decode(Match.self, from: old).aim == nil)
        for aim in [Aim.named("Half Flush"), .card(12)] {
            match.aim = aim
            let loaded = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
            #expect(loaded.aim == aim)
        }
        var rng = SeededRNG(seed: 5)
        var steps = 0
        while match.game.phase != .finished && steps < 2000 {
            steps += 1
            guard let seat = match.game.seatsToAct.first else { break }
            _ = try? match.game.apply(Bot(level: .intermediate).decide(match.game, seat: seat, rng: &rng), by: seat)
        }
        match.recordResult()
        #expect(match.aim != nil)
        match.startNextHand()
        #expect(match.handNumber == 2)
        #expect(match.aim == nil)
    }
}
