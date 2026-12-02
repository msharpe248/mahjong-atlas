import Testing
@testable import MahjongCore

/// When more than one player calls for a discard, the game says whose call lost and to what.
@Suite struct OutrankedClaimTests {
    let filler = TileFace.parse("1m 9m 1p 9p 1s 9s E S W N C F P")

    @Test func aPungBeatsAChowAndTheGameSaysSo() throws {
        // West throws the 5 of Characters. North is next and can chow it; East can pung it.
        var hands = [TileFace.parse("55m 19p 19s ESWN CFP"), filler, TileFace.parse("5m 258p 369s ESWN CF"), TileFace.parse("46m 19p 19s ESWN CF 2s")]
        hands[1] = filler
        var game = Game(rules: .chinese, hands: hands, wall: TileFace.parse("2m 2m 2m 2m 3m 3m 3m 3m"), dealer: 2)
        let five = try #require(game.players[2].hand.first { $0.face == TileFace.parse("5m")[0] })
        try game.apply(.discard(five.id), by: 2)
        let chow = try #require(game.claimOptions(for: 3).first { if case .chow = $0 { true } else { false } })
        #expect(game.claimOptions(for: 0).contains(.pung))
        var events: [GameEvent] = []
        for seat in game.seatsToAct {
            events += try game.apply(.claim(seat == 3 ? chow : seat == 0 ? .pung : .pass), by: seat)
        }
        #expect(events.contains(.claimed(0, .pung)))
        #expect(events.contains(.outranked(3, chow, by: 0, .pung)))
        // The call that won is reported first, so the table can follow it with why the other lost.
        let won = try #require(events.firstIndex(of: .claimed(0, .pung)))
        let lost = try #require(events.firstIndex(of: .outranked(3, chow, by: 0, .pung)))
        #expect(won < lost)
        #expect(game.players[0].melds.count == 1 && game.players[3].melds.isEmpty)
    }

    @Test func twoCallsOfMahjongGoToThePlayerNearestInTurn() throws {
        // North throws the 9 of Bamboo, which both East and South are waiting for. East is next.
        let hands = [TileFace.parse("111m 222m 333p 444p 9s"), TileFace.parse("555m 666m 777p 888p 9s"), filler,
                     TileFace.parse("9s 147m 258p 36s ESWN")]
        var game = Game(rules: .british, hands: hands, wall: TileFace.parse("2222s 3333s 4444s 5555s 6666s 7777s 8888s 1111s"), dealer: 3)
        let nine = try #require(game.players[3].hand.first { $0.face == TileFace.parse("9s")[0] })
        try game.apply(.discard(nine.id), by: 3)
        #expect(game.claimOptions(for: 0).contains(.win) && game.claimOptions(for: 1).contains(.win))
        var events: [GameEvent] = []
        for seat in game.seatsToAct {
            events += try game.apply(.claim(seat == 2 ? .pass : .win), by: seat)
        }
        #expect(game.result?.winner == 0)
        #expect(game.result?.beaten == [BeatenClaim(seat: 1, claim: .win)])
        #expect(events.contains(.outranked(1, .win, by: 0, .win)))
    }

    @Test func aCallThatWinsWithNoRivalSaysNothing() throws {
        var hands = [TileFace.parse("55m 19p 19s ESWN CFP"), filler, TileFace.parse("5m 258p 369s ESWN CF"), filler]
        hands[1] = filler
        var game = Game(rules: .chinese, hands: hands, wall: TileFace.parse("2m 2m 2m 2m 3m 3m 3m 3m"), dealer: 2)
        let five = try #require(game.players[2].hand.first { $0.face == TileFace.parse("5m")[0] })
        try game.apply(.discard(five.id), by: 2)
        var events: [GameEvent] = []
        for seat in game.seatsToAct { events += try game.apply(.claim(seat == 0 ? .pung : .pass), by: seat) }
        #expect(events.contains(.claimed(0, .pung)))
        #expect(!events.contains { if case .outranked = $0 { true } else { false } })
    }
}
