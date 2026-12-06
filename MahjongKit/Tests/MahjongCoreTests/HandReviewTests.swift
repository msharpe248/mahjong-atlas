import Foundation
import Testing
@testable import MahjongCore

/// Going back over a finished hand: the play is kept with the match and can be played over.
@Suite struct HandReviewTests {
    /// Plays `hands` hands of a match with the computer players. `pause` is called before
    /// every action, and may swap the match for another (one read back from a save, say).
    private func played(_ rules: RuleSet, seed: UInt64, hands: Int = 6, pause: (inout Match, Int) throws -> Void = { _, _ in }) throws -> Match {
        var match = Match(config: MatchConfig(rules: rules, hands: hands), seed: seed)
        var rng = SeededRNG(seed: seed)
        var actions = 0
        for _ in 0..<hands {
            var steps = 0
            while match.game.phase != .finished {
                try pause(&match, actions)
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
                steps += 1
                actions += 1
                try #require(steps < 5000, "a hand that never ends")
            }
            match.recordResult()
            match.startNextHand()
        }
        return match
    }

    @Test(arguments: RuleSet.allCases)
    func everyHandCanBePlayedOverToTheSameResult(_ rules: RuleSet) throws {
        for seed: UInt64 in 1...2 {
            let match = try played(rules, seed: seed)
            #expect(match.history.count == 6)
            for record in match.history {
                let replay = try #require(record.replay, "\(rules) hand \(record.number)")
                let steps = try #require(record.review(), "\(rules) hand \(record.number)")
                let end = try #require(steps.last?.game)
                // The same end: the same payments and the same tiles in every hand.
                #expect(end.result?.payments == record.result.payments)
                #expect(end.result?.winner == record.result.winner)
                #expect(end.result?.sheets?.map(\.groups) == record.result.sheets?.map(\.groups))
                #expect(steps.map(\.id) == Array(0..<steps.count))
                // The deal, and anyone who was dealt a hand one tile from complete.
                #expect(steps[0].text.first == "The hands as they were dealt.")
                #expect(steps[0].text.dropFirst().allSatisfy { $0.contains("was dealt a ready hand") })
                #expect(steps[0].game.moves?.isEmpty == true)
                #expect(steps.count <= replay.moves.count + 1)
                for step in steps {
                    #expect(!step.text.isEmpty, "\(rules) step \(step.id)")
                    // A step is a moment of rest: nobody is being asked about a discard.
                    #expect(step.game.phase != .claims && step.game.phase != .robKong)
                    if let id = step.drawnID {
                        #expect(step.game.players[step.game.current].hand.contains { $0.id == id })
                    }
                    if let id = step.thrownID {
                        #expect(step.game.players.contains { $0.discards.contains { $0.id == id } })
                    }
                    for s in step.ready {
                        #expect(!step.game.hasWon(s))
                        #expect(step.game.players[s].hand.count % 3 != 2 || step.game.phase != .finished || step.game.result?.winner != s)
                    }
                }
                // Only the last step is the end of the hand.
                #expect(steps.dropLast().allSatisfy { $0.game.phase != .finished })
                // Every discard of the hand is told once.
                let told = steps.flatMap(\.text).filter { $0.contains(" discarded ") && !$0.contains("went out") }.count
                var thrown = replay.moves.filter { if case .discard = $0.action { true } else if case .riichi = $0.action { true } else { false } }.count
                // Singaporean: the last tile of the wall is never thrown. The hand ends instead.
                if rules == .singaporean, record.result.winner == nil, case .discard = replay.moves.last?.action { thrown -= 1 }
                #expect(told == thrown, "\(rules) hand \(record.number)")
            }
        }
    }

    @Test func aStepIsADiscardWhatWasCalledOnItAndTheNextDraw() throws {
        let filler = TileFace.parse("147m 258p 369p ESWN")
        var hands = [TileFace.parse("6678s 19m 19p ESWN C"), filler, filler, filler]
        hands[3] = TileFace.parse("6s 147m 258p 39p ESWN")
        let opening = Game(rules: .chinese, hands: hands, wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        var g = opening
        let six = try #require(g.players[3].hand.first { $0.face == TileFace.parse("6s")[0] })
        try g.apply(.discard(six.id), by: 3)
        try g.apply(.claim(.pung), by: 0)
        let red = try #require(g.players[0].hand.first { $0.face == TileFace.parse("C")[0] })
        try g.apply(.discard(red.id), by: 0)
        #expect(g.moves?.count == 3)

        let moves = try #require(g.moves)
        let steps = try #require(HandReplay(opening: opening, moves: moves).steps())
        #expect(steps.map(\.text) == [
            ["The hands as they were dealt."],
            ["@3 discarded 6 Bamboo.", "@0 called it for a pung."],
            ["@0 discarded Red Dragon.", "@1 drew 1 Dots."],
        ])
        // The 6 Bamboo left the table when it was called; the Red Dragon is still on it.
        #expect(steps[1].thrownID == nil && steps[1].drawnID == nil)
        #expect(steps[2].thrownID == red.id)
        #expect(steps[2].game.players[1].hand.first { $0.id == steps[2].drawnID }?.face == TileFace.parse("1p")[0])
        #expect(steps[1].game.players[0].melds.count == 1)
    }

    @Test func aPlayerBecomingReadyIsSaid() throws {
        // Seat 0 holds four sets and a red dragon, and draws an 8 of bamboo: throwing the
        // dragon leaves it waiting to pair the 8.
        let filler = TileFace.parse("147m 258p 369p ESWN")
        let opening = Game(rules: .chinese, hands: [TileFace.parse("123m 456m 789m 111p C"), filler, filler, filler],
                           wall: TileFace.parse("9s 9s 9s 9s 8s 8s 8s 8s"))
        var g = opening
        let red = try #require(g.players[0].hand.first { $0.face == TileFace.parse("C")[0] })
        try g.apply(.discard(red.id), by: 0)
        let moves = try #require(g.moves)
        let steps = try #require(HandReplay(opening: opening, moves: moves).steps())
        #expect(steps[0].ready.isEmpty)
        #expect(steps[1].ready == [0])
        #expect(steps[1].text.contains("@0 became ready: one tile from a complete hand."))
    }

    @Test func aRecordThatNoLongerPlaysOverHasNoReview() throws {
        let match = try played(.chinese, seed: 5, hands: 2)
        var record = match.history[0]
        #expect(record.review() != nil)
        // Cut short: the hand never ends.
        record.replay?.moves.removeLast()
        #expect(record.review() == nil)
        // An action that cannot be taken.
        record = match.history[0]
        record.replay?.moves[0] = Move(seat: (record.dealer + 1) % 4, action: .declareWin)
        #expect(record.replay?.steps() == nil)
        #expect(record.review() == nil)
        // A different hand's play does not come to this hand's result.
        record = match.history[0]
        record.replay = match.history[1].replay
        if record.result.payments != match.history[1].result.payments { #expect(record.review() == nil) }
    }

    @Test func thePlayIsKeptThroughASaveInTheMiddleOfAHand() throws {
        let match = try played(.hongKong, seed: 3, hands: 2) { match, actions in
            guard actions == 25 else { return }
            match = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        }
        for record in match.history { #expect(record.review() != nil) }
        // And through a save of the finished match.
        let again = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        #expect(again.history.map { $0.review()?.count } == match.history.map { $0.review()?.count })
    }

    @Test func aMatchSavedBeforeThePlayWasKeptStillLoadsAndPlaysOn() throws {
        // The first hand is saved part-way, as an earlier version would have written it:
        // without the hand as dealt, and without the actions so far.
        let match = try played(.chinese, seed: 2, hands: 2) { match, actions in
            guard actions == 25 else { return }
            var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(match)) as? [String: Any])
            var game = try #require(json["game"] as? [String: Any])
            #expect(json["opening"] != nil && game["moves"] != nil)
            json["opening"] = nil
            game["moves"] = nil
            json["game"] = game
            match = try JSONDecoder().decode(Match.self, from: JSONSerialization.data(withJSONObject: json))
            #expect(match.game.moves == nil)
        }
        #expect(match.history.count == 2)
        // The hand that was under way has no play to show; the next one, dealt afterwards, has.
        #expect(match.history[0].replay == nil && match.history[0].review() == nil)
        #expect(match.history[1].review() != nil)
    }

    @Test func aHandRecordedBeforeThePlayWasKeptStillReads() throws {
        let match = try played(.chinese, seed: 1, hands: 1)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(match.history[0])) as? [String: Any])
        #expect(json["replay"] != nil)
        json["replay"] = nil
        let old = try JSONDecoder().decode(HandRecord.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.replay == nil && old.review() == nil)
        #expect(old.result.payments == match.history[0].result.payments)
    }

    @Test func aHandPutInPlaceOfTheOneDealtIsTheOneGoneBackOver() throws {
        // A demo may swap the hand dealt for another before anything is played.
        var match = Match(config: MatchConfig(rules: .chinese, hands: 2), seed: 9)
        match.game = Game(rules: .chinese, dealer: match.game.dealer, seed: 77)
        var rng = SeededRNG(seed: 9)
        while match.game.phase != .finished {
            let seat = try #require(match.game.seatsToAct.first)
            _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
        }
        match.recordResult()
        #expect(match.history[0].review() != nil)

        // A hand put in place part-way through cannot be played over from its deal, so no
        // play is kept for it rather than one that fails.
        match.startNextHand()
        var scene = Game(rules: .chinese, dealer: match.game.dealer, seed: 78)
        for _ in 0..<6 {
            let seat = try #require(scene.seatsToAct.first)
            _ = try scene.apply(Bot(level: .expert).decide(scene, seat: seat, rng: &rng), by: seat)
        }
        match.game = scene
        while match.game.phase != .finished {
            let seat = try #require(match.game.seatsToAct.first)
            _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
        }
        match.recordResult()
        #expect(match.history[1].replay == nil)
    }

    @Test func goingBackOverAHandIsQuick() throws {
        // It is worked out when a hand ends and when the page opens, on the main thread.
        for rules in RuleSet.allCases {
            let match = try played(rules, seed: 11, hands: 2)
            let start = Date()
            for record in match.history { #expect(record.review() != nil) }
            let each = Date().timeIntervalSince(start) / 2
            // Measured alone, in a build for testing: under 0.15 seconds, and 0.35 for Australian.
            // The allowance is wide because the tests run side by side.
            #expect(each < 4, "\(rules): \(each) seconds to go back over one hand")
        }
    }

    @Test func thePlayOfAHandAddsLittleToASavedMatch() throws {
        // A full sixteen-hand match is written out after every action, so the play must stay small.
        for rules in [RuleSet.chinese, .american, .british] {
            let match = try played(rules, seed: 7, hands: 4)
            for record in match.history {
                let size = try JSONEncoder().encode(record.replay).count
                #expect(size < 16_000, "\(rules) hand \(record.number): \(size) bytes")
            }
        }
    }
}
