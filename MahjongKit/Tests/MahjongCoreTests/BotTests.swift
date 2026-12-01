import Foundation
import Testing
@testable import MahjongCore

/// Plays one hand with the given bots; returns the finished game and the slowest single decision.
func playHand(_ rules: RuleSet, levels: [BotLevel], seed: UInt64) throws -> (game: Game, slowest: Double) {
    var game = Game(rules: rules, dealer: Int(seed % 4), seed: seed)
    var rng = SeededRNG(seed: seed &* 13)
    var slowest = 0.0
    var steps = 0
    while game.phase != .finished {
        steps += 1
        guard steps < 3000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps)"); break }
        let t0 = Date()
        let action = Bot(level: levels[seat]).decide(game, seat: seat, rng: &rng)
        slowest = max(slowest, Date().timeIntervalSince(t0))
        try game.apply(action, by: seat)
    }
    return (game, slowest)
}

@Suite struct BotTests {
    @Test(arguments: [RuleSet.chinese, .american])
    func botsFinishHandsLegally(rules: RuleSet) throws {
        var wins = [0, 0, 0, 0], draws = 0, points = 0
        var slowest = 0.0
        let levels: [BotLevel] = [.expert, .intermediate, .beginner, .expert]
        let n = 24
        for seed in 1...n {
            let (g, slow) = try playHand(rules, levels: levels, seed: UInt64(seed))
            slowest = max(slowest, slow)
            let r = g.result!
            #expect(r.payments.reduce(0, +) == 0)
            if let w = r.winner { wins[w] += 1; points += r.points } else { draws += 1 }
        }
        print("BOTSTATS \(rules) wins by seat \(wins) (levels \(levels.map(\.rawValue))), draws \(draws)/\(n), avg points \(points / max(1, n - draws)), slowest decision \(Int(slowest * 1000)) ms")
        #expect(draws < n, "bots should win at least some hands")
    }

    @Test func shanten() {
        func away(_ t: String, need: Int = 4) -> Int { Shanten.standard(TileFace.parse(t).counts34, need: need) }
        #expect(away("123m 456p 789s 111m 22p") == 0)
        #expect(away("123m 456p 789s 111m 2p") == 1)
        #expect(away("123m 456p 789s 11m 2p 5s") == 2)
        #expect(away("19m 19p 19s ESWN CFP") == 9)   // 13 unconnected tiles: 8-shanten
        #expect(away("22p", need: 0) == 0 && away("2p", need: 0) == 1)
        #expect(Shanten.sevenPairs(TileFace.parse("11m 44m 88p 22s 77s EE C").counts34) == 1)
        #expect(Shanten.thirteenOrphans(TileFace.parse("19m 19p 19s ESWN CFP").counts34) == 1)
    }

    @Test func coachSuggestsWinning() throws {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        let g = Game(rules: .american, hands: [TileFace.parse("NNNN EEEE WWWW SS"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p"))
        #expect(Coach.suggestion(g, seat: 0) == .declareWin)
        #expect(Coach.cardProgress(g, seat: 0).first?.distance == 0)
    }
}
