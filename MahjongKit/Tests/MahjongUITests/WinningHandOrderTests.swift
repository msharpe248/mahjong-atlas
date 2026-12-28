import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

/// The winner's tiles on the result card, in the order of the hand that was made.
@MainActor @Suite struct WinningHandOrderTests {
    private static let filler = TileFace.parse("147m 258p 369s ESWN")

    /// The groups shown for the winner, as the notation of each.
    private func shown(_ game: Game) throws -> [[TileFace]] {
        let result = try #require(game.result)
        let winner = try #require(result.winner)
        let groups = ResultView.winningGroups(game.players[winner], result: result)
        // Every tile of the winner's, each once.
        let held = game.players[winner].melds.flatMap(\.tiles) + game.players[winner].hand
        #expect(groups.flatMap { $0 }.map(\.id).sorted() == held.map(\.id).sorted())
        return groups.map { $0.map(\.face) }
    }

    @Test func anOrdinaryHandIsShownSetBySet() throws {
        // Dealt out of order, as tiles sit in a hand that has not been sorted.
        var game = Game(rules: .hongKong, hands: [TileFace.parse("9m 1p 2m 5s 8m 1p 3m 7m 1p 1m 4m 6m 5m"), Self.filler, Self.filler, Self.filler],
                        wall: [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse("5s"))
        try game.apply(.declareWin, by: 0)
        let groups = try shown(game)
        #expect(groups.map(\.count).sorted() == [2, 3, 3, 3, 3], "\(groups)")
        // Each group is a set or the pair: three in a row, three alike, or two alike.
        for g in groups {
            let idx = g.map(\.index).sorted()
            #expect(Set(idx).count == 1 || idx == Array(idx[0]...idx[0] + 2), "\(g)")
        }
    }

    @Test func aSheetHandIsShownPartByPart() throws {
        // Run, Pung and a Pair: the run from 1 to 9, then the pung, then the pair.
        var game = Game(rules: .australian, hands: [TileFace.parse("5m 5m 1m 9m 2m 8m 3m 7m 4m 6m 5m 5m 2m"), Self.filler, Self.filler, Self.filler],
                        wall: [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse("2m"))
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.lines.first?.name == "Run, Pung and a Pair")
        let groups = try shown(game)
        #expect(groups.map(\.count) == [9, 3, 2], "\(groups)")
        #expect(groups[0].map(\.index) == Array(0...8))
    }

    @Test func aLineOfTheCardIsShownInTheCardsOrder() throws {
        // NNNN EEEE WWWW SS: north first, as the card writes it, though east sorts first.
        var game = Game(rules: .american, hands: [TileFace.parse("EEEE SS WWW NNNN") + [.joker], Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 7s"))
        try game.apply(.declareWin, by: 0)
        let groups = try shown(game)
        #expect(groups.map(\.count) == [4, 4, 4, 2], "\(groups)")
        #expect(groups[0].allSatisfy { $0.index == 30 } && groups[1].allSatisfy { $0.index == 27 }, "\(groups)")
        // The joker stands in the kong of West, where it was needed.
        #expect(groups[2].filter { $0 == .joker }.count == 1 && groups[2].filter { $0.index == 29 }.count == 3)
        #expect(groups[3].allSatisfy { $0.index == 28 })
    }

    @Test func anAddedHandIsShownPartByPartWhereTheGameHasNoSheet() throws {
        let knitting = SetHand(name: "Knitting", tiles: ["7 knitted pairs A B"], scores: ["hongKong": HandValue(value: 20)])
        var game = Game(rules: .hongKong, hands: [TileFace.parse("1m 3m 5m 7m 1p 3p 5p 7p 2m 2p 4m 4p 6m"), Self.filler, Self.filler, Self.filler],
                        wall: [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse("6p"),
                        added: HandChoice(sets: [HandSet(name: "Club", hands: [knitting])], ownHandsAfter: 0))
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.lines.first?.name == "Knitting")
        let groups = try shown(game)
        // Seven pairs, each the same number in the two suits.
        #expect(groups.count == 7 && groups.allSatisfy { $0.count == 2 && $0[0].index % 9 == $0[1].index % 9 && $0[0].index != $0[1].index }, "\(groups)")
    }

    @Test func aHandWithSetsOnTheTableShowsThemFirst() throws {
        var game = Game(rules: .hongKong, hands: [TileFace.parse("1m 2m 3m 5s 5s 5s 7p 8p 9p EE 4p 4p"), Self.filler, TileFace.parse("147m 258p 369s SWN 4p"), Self.filler],
                        wall: [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse("9s"))
        // East throws the tile drawn; the player opposite throws a 4 of Dots, which East pungs.
        try game.apply(.discard(try #require(game.lastDrawnID)), by: 0)
        while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
        try game.apply(.discard(try #require(game.lastDrawnID)), by: 1)
        while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
        let four = try #require(game.players[2].hand.first { $0.face == TileFace.parse("4p")[0] })
        try game.apply(.discard(four.id), by: 2)
        let pung = try #require(game.claimOptions(for: 0).first { if case .pung = $0 { true } else { false } })
        try game.apply(.claim(pung), by: 0)
        while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
        #expect(game.players[0].melds.count == 1)
        // East now needs the pair: throw nothing more, and check the layout of a hand not yet won.
        let result = HandResult(winner: 0, selfDrawn: false, headline: "", lines: [], points: 0, payments: [0, 0, 0, 0], cardHandID: nil)
        let groups = ResultView.winningGroups(game.players[0], result: result)
        #expect(groups.first?.count == 3 && groups.first?.allSatisfy { $0.face == TileFace.parse("4p")[0] } == true, "the set on the table leads")
        #expect(groups.flatMap { $0 }.count == game.players[0].hand.count + 3)
    }
}
