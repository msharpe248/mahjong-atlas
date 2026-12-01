import Foundation
import Testing
@testable import MahjongCore

@Suite struct RiichiGameTests {
    private let filler = TileFace.parse("147m 258p 369s ESWN")

    /// A wall for a built hand. From the back: four replacement tiles, the ten indicator tiles
    /// (the first is the dora indicator, the second the ura dora under it), then the live
    /// tiles, drawn from the end of `live`.
    private func wall(dora: String = "1p", ura: String = "1s", live: String) -> [TileFace] {
        TileFace.parse("9p 9p 9p 9p") + TileFace.parse(dora) + TileFace.parse(ura) + TileFace.parse("1m 1m 1m 9s 9s 9s 9m 9m")
            + TileFace.parse(live)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    // MARK: The deal

    @Test func theDeadWallIsSetAsideAndOneDoraIndicatorShows() {
        let g = Game(rules: .riichi, seed: 5)
        #expect(g.tileCount == 136)
        #expect(g.indicators?.count == 10)
        #expect(g.doraIndicators.count == 1 && g.uraIndicators.count == 1)
        // 136 tiles, less 53 dealt, less the ten indicators.
        #expect(g.wall.count == 73)
        #expect(!g.players.contains { !$0.flowers.isEmpty }, "there are no flowers")
        #expect(RuleSet.riichi.makeTiles().count == 136)
        #expect(RuleSet.riichi.standardMinimum == 1 && !RuleSet.riichi.allowsRelaxed && RuleSet.riichi.startingScore == 25_000)
    }

    // MARK: Riichi

    /// The dealer (seat 0) holds a ready concealed hand waiting on 5 or 8 of Bamboo, and has
    /// drawn a North Wind. Seat 1 holds an 8 of Bamboo.
    private func readyDealer(dora: String = "1p", ura: String = "1s") -> Game {
        Game(rules: .riichi,
             hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("8s 147m 258p 369s ES C"), filler, filler],
             wall: wall(dora: dora, ura: ura, live: "E E E S S S W W W N"), dealer: 0)
    }

    @Test func riichiCanBeDeclaredOnADiscardThatLeavesTheHandReady() throws {
        var g = readyDealer()
        let north = try tile(g, 0, "N")
        let options = try #require(g.turnOptions(for: 0))
        // Throwing the North keeps the two-sided wait; throwing a 5 of Bamboo would leave the
        // hand waiting on the North itself. Either leaves it ready.
        #expect(options.riichiDiscards.contains(north.id))
        #expect(Set(options.riichiDiscards.compactMap { id in g.players[0].hand.first { $0.id == id }?.face }) == Set(TileFace.parse("N 5s")))
        // Throwing a tile the hand needs is not a riichi discard.
        let two = try tile(g, 0, "2m")
        #expect(throws: GameError.self) { try g.apply(.riichi(two.id), by: 0) }
        let events = try g.apply(.riichi(north.id), by: 0)
        #expect(events.contains(.riichi(0)))
        #expect(g.hasDeclaredRiichi(0))
        #expect(g.riichi?[0].tileID == north.id)
        #expect(g.riichi?[0].double == true, "declared on the first turn before any call")
    }

    @Test func afterRiichiOnlyTheDrawnTileMayBeDiscarded() throws {
        var g = readyDealer()
        try g.apply(.riichi(try tile(g, 0, "N").id), by: 0)
        // Round the table: everyone draws and throws what they drew.
        for seat in 1...3 {
            #expect(g.current == seat && g.phase == .turn)
            try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
        }
        #expect(g.current == 0 && g.phase == .turn)
        let options = try #require(g.turnOptions(for: 0))
        let drawn = try #require(g.lastDrawnID)
        #expect(options.mustDiscard == drawn)
        #expect(options.riichiDiscards.isEmpty && options.concealedKongs.isEmpty)
        let other = try #require(g.players[0].hand.first { $0.id != drawn })
        #expect(throws: GameError.self) { try g.apply(.discard(other.id), by: 0) }
        try g.apply(.discard(drawn), by: 0)
        #expect(g.riichi?[0].ippatsu == false, "a turn has gone round")
    }

    @Test func winningWithinATurnOfRiichiScoresIppatsuAndTheStakeComesBack() throws {
        var g = readyDealer()
        try g.apply(.riichi(try tile(g, 0, "N").id), by: 0)
        #expect(g.current == 1)
        try g.apply(.discard(try tile(g, 1, "8s").id), by: 1)
        #expect(g.claimOptions(for: 0) == [.win], "a riichi hand can only win, not call")
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        let names = Set(r.lines.map(\.name))
        #expect(names == ["Double Riichi", "Ippatsu", "Pinfu", "All Simples"])
        // Five han is a mangan: 12,000 to a dealer. The 1,000 staked comes straight back.
        #expect(r.points == 5 && r.headline == "Mangan")
        #expect(r.payments == [12000, -12000, 0, 0])
        #expect(r.dealerKeeps == true && r.sticksLeft == 0)
    }

    @Test func uraDoraCountOnlyForAHandThatDeclaredRiichi() throws {
        // The ura indicator is the 4 of Dots, making the 5 of Dots a hidden dora.
        var reached = readyDealer(ura: "4p")
        try reached.apply(.riichi(try tile(reached, 0, "N").id), by: 0)
        // Double riichi 2, ippatsu 1, pinfu 1, all simples 1: five han. A sixth would mean
        // the hand value on show had peeked at the ura dora.
        #expect(reached.waits(for: 0).map(\.onDiscard) == [5, 5], "\(reached.waits(for: 0))")
        try reached.apply(.discard(try tile(reached, 1, "8s").id), by: 1)
        try reached.apply(.claim(.win), by: 0)
        #expect(reached.result?.lines.contains { $0.name == "Ura Dora" && $0.points == 1 } == true)
        #expect(reached.result?.points == 6)

        var quiet = readyDealer(ura: "4p")
        try quiet.apply(.discard(try tile(quiet, 0, "N").id), by: 0)
        try quiet.apply(.discard(try tile(quiet, 1, "8s").id), by: 1)
        try quiet.apply(.claim(.win), by: 0)
        #expect(quiet.result?.lines.contains { $0.name == "Ura Dora" } == false)
    }

    @Test func doraAddHanToAHandWithAYaku() throws {
        // The indicator is the 4 of Dots, so the 5 of Dots in the hand is a dora.
        var g = readyDealer(dora: "4p")
        #expect(g.doraIndicators == TileFace.parse("4p"))
        try g.apply(.discard(try tile(g, 0, "N").id), by: 0)
        try g.apply(.discard(try tile(g, 1, "8s").id), by: 1)
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(Set(r.lines.map(\.name)) == ["Pinfu", "All Simples", "Dora"])
        // Three han, thirty fu, to the dealer: 5,800.
        #expect(r.headline == "3 han 30 fu")
        #expect(r.payments == [5800, -5800, 0, 0])
    }

    // MARK: Furiten and yaku

    @Test func aHandWaitingOnItsOwnDiscardCannotWinFromAnotherPlayer() throws {
        // The dealer draws the 8 of Bamboo, which would win, and throws it away instead.
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("5s 147m 258p 369s ES C"), filler, filler],
                     wall: wall(live: "E E E S S S W W W 8s"), dealer: 0)
        #expect(g.turnOptions(for: 0)?.canWin == true, "drawn, it wins")
        try g.apply(.discard(try tile(g, 0, "8s").id), by: 0)
        #expect(g.isFuriten(0))
        try g.apply(.discard(try tile(g, 1, "5s").id), by: 1)
        // The 5 would complete the hand, but only a pung of it is on offer.
        #expect(g.waitingFaces(for: 0).contains(TileFace.parse("5s")[0]))
        #expect(g.claimOptions(for: 0) == [.pung])
    }

    @Test func lettingAWinningTileGoByBlocksWinningUntilYourNextDraw() throws {
        // Seat 2 deals. Seat 0 waits on 5 or 8 of Bamboo and passes the first one.
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("234m 456m 345p 67s 55s"), filler, TileFace.parse("147m 258p 369p ESWN"), TileFace.parse("5s 147m 258p 369p ES C")],
                     wall: wall(live: "E E E S S S W W W 8s"), dealer: 2)
        try g.apply(.discard(try tile(g, 2, "8s").id), by: 2)
        #expect(g.claimOptions(for: 0) == [.win])
        try g.apply(.claim(.pass), by: 0)
        #expect(g.isFuriten(0), "passed a winning tile")
        #expect(g.current == 3)
        try g.apply(.discard(try tile(g, 3, "5s").id), by: 3)
        #expect(!g.claimOptions(for: 0).contains(.win))
        try g.apply(.claim(.pass), by: 0)
        #expect(g.current == 0 && g.phase == .turn)
        #expect(!g.isFuriten(0), "drawing ends it")
    }

    @Test func anOpenHandWithoutAYakuCannotWin() throws {
        // Seat 0 has called a chow: with a terminal in the hand and no value pung it has no yaku.
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("23m 456m 345p 67s 99s E"), filler, filler, TileFace.parse("1m 8s 47m 258p 369p ES C")],
                     wall: wall(live: "E E S S S W W W N N"), dealer: 3)
        try g.apply(.discard(try tile(g, 3, "1m").id), by: 3)
        let chow = try #require(g.claimOptions(for: 0).first { if case .chow = $0 { true } else { false } })
        try g.apply(.claim(chow), by: 0)
        try g.apply(.discard(try tile(g, 0, "E").id), by: 0)
        #expect(g.waitingFaces(for: 0) == TileFace.parse("5s 8s"))
        #expect(g.waits(for: 0).allSatisfy { $0.onDiscard == 0 }, "no yaku either way")
        // Round to seat 3, who throws the 8 of Bamboo.
        for seat in 1...2 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        try g.apply(.discard(try tile(g, 3, "8s").id), by: 3)
        #expect(!(g.phase == .claims && g.claimOptions(for: 0).contains(.win)))
        #expect(g.turnOptions(for: 0)?.riichiDiscards.isEmpty ?? true, "and an open hand cannot declare riichi")
    }

    // MARK: Rules around calling and riichi

    @Test func aTileThatOnlySwapsWithTheOneJustCalledMayNotBeDiscarded() throws {
        // Seat 0 holds 4-5-6-7 of Characters and chows the 4 thrown by seat 3 with its 5 and 6.
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("4567m 345p 67s 99s EE"), filler, filler, TileFace.parse("4m 8s 17m 258p 369p ES C")],
                     wall: wall(live: "E E S S S W W W N N"), dealer: 3)
        try g.apply(.discard(try tile(g, 3, "4m").id), by: 3)
        let chow = try #require(g.claimOptions(for: 0).first {
            if case .chow(let ids) = $0 { Set(ids.compactMap { id in g.players[0].hand.first { $0.id == id }?.face }) == Set(TileFace.parse("5m 6m")) } else { false }
        })
        try g.apply(.claim(chow), by: 0)
        // The 4 itself and the 7 at the other end of the run are barred this turn.
        #expect(Set(g.turnOptions(for: 0)?.barredDiscards ?? []) == Set(TileFace.parse("4m 7m")))
        #expect(throws: GameError.self) { try g.apply(.discard(try tile(g, 0, "7m").id), by: 0) }
        #expect(throws: GameError.self) { try g.apply(.discard(try tile(g, 0, "4m").id), by: 0) }
        try g.apply(.discard(try tile(g, 0, "E").id), by: 0)
        #expect(g.players[0].discards.count == 1)
    }

    @Test func riichiNeedsAThousandPointsToStake() throws {
        var g = readyDealer()
        g.bank = [900, 25_000, 25_000, 25_000]
        #expect(g.turnOptions(for: 0)?.riichiDiscards.isEmpty == true)
        g.bank = [1000, 25_000, 25_000, 25_000]
        #expect(g.turnOptions(for: 0)?.riichiDiscards.isEmpty == false)
    }

    /// The dealer declares riichi with `hand`, the others throw what they draw, and the dealer
    /// then draws a 2 of Characters.
    private func riichiThenDrawTwoCharacters(_ hand: String) throws -> Game {
        var g = Game(rules: .riichi, hands: [TileFace.parse(hand), filler, TileFace.parse("147m 258p 369p ESWN"), filler],
                     wall: wall(live: "E E E S S 2m W W W N"), dealer: 0)
        try g.apply(.riichi(try tile(g, 0, "N").id), by: 0)
        for seat in 1...3 { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        #expect(g.current == 0 && g.phase == .turn)
        return g
    }

    @Test func aConcealedKongIsAllowedAfterRiichiIfTheWaitsStayTheSame() throws {
        var g = try riichiThenDrawTwoCharacters("222m 456m 345p 67s 55s")
        let options = try #require(g.turnOptions(for: 0))
        #expect(options.concealedKongs == TileFace.parse("2m"))
        #expect(options.mustDiscard == g.lastDrawnID)
        try g.apply(.concealedKong(TileFace.parse("2m")[0]), by: 0)
        #expect(g.players[0].melds.count == 1 && g.hasDeclaredRiichi(0))
        #expect(g.doraIndicators.count == 2, "a kong turns up another indicator")
        let replacement = try #require(g.lastDrawnID)
        #expect(g.turnOptions(for: 0)?.mustDiscard == replacement, "the replacement tile is the one to throw")
        try g.apply(.discard(replacement), by: 0)
        #expect(g.waitingFaces(for: 0) == TileFace.parse("5s 8s"), "still waiting for the same tiles")
    }

    @Test func aConcealedKongThatWouldChangeTheWaitsIsNotAllowedAfterRiichi() throws {
        // 2-2-2-3 of Characters waits on 1, 3 and 4. Konging the 2s would leave only the 3.
        let g = try riichiThenDrawTwoCharacters("2223m 456p 678s 555s")
        #expect(g.turnOptions(for: 0)?.concealedKongs.isEmpty == true)
    }

    // MARK: Red fives

    @Test func redFivesAreOneFiveInEachSuitAndOnlyWhenSwitchedOn() throws {
        #expect(RuleSet.riichi.makeTiles().filter(\.isRed).isEmpty)
        let red = RuleSet.riichi.makeTiles(redFives: true).filter(\.isRed)
        #expect(red.map(\.face) == TileFace.parse("5m 5p 5s"))
        #expect(RuleSet.riichi.makeTiles(redFives: true).count == 136)
        // A red tile survives saving, and a tile saved before red fives existed still loads.
        let saved = try JSONEncoder().encode(red[0])
        let copy = try JSONDecoder().decode(Tile.self, from: saved)
        #expect(copy.isRed && copy == red[0])
        let old = try JSONDecoder().decode(Tile.self, from: Data(#"{"id":7,"face":4}"#.utf8))
        #expect(!old.isRed && old.face == TileFace.parse("5m")[0])
        let plain = Game(rules: .riichi, seed: 3)
        func reds(_ g: Game) -> Int { (g.wall + g.players.flatMap(\.hand) + (g.indicators ?? [])).filter(\.isRed).count }
        #expect(reds(plain) == 0)
        #expect(reds(Game(rules: .riichi, seed: 3, houseRules: [.redFives])) == 3)
    }

    @Test func eachRedFiveInAWinningHandIsADora() throws {
        var checked = 0
        for seed in 1...60 {
            var game = Game(rules: .riichi, seed: UInt64(seed), houseRules: [.redFives])
            var rng = SeededRNG(seed: UInt64(seed))
            while game.phase != .finished {
                let seat = try #require(game.seatsToAct.first)
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
            }
            guard let r = game.result, let w = r.winner else { continue }
            let held = game.players[w].hand + game.players[w].melds.flatMap(\.tiles)
            let reds = held.filter(\.isRed).count
            guard reds > 0, !r.lines.contains(where: { $0.points == 13 }) else { continue }
            checked += 1
            let dora = r.lines.first { $0.name == "Dora" }?.points ?? 0
            #expect(dora >= reds, "seed \(seed): \(reds) red fives but \(dora) dora")
        }
        #expect(checked >= 3, "some winners should have held a red five, found \(checked)")
    }

    // MARK: Several winners on one discard

    @Test func everyoneWhoClaimsTheSameDiscardWins() throws {
        // Seats 0 and 2 both wait on the 8 of Bamboo, which the dealer (seat 1) throws.
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("8s 147m 258p 369s ES C"),
                             TileFace.parse("234p 456p 678m 67s 33s"), filler],
                     wall: wall(dora: "9s", live: "E E E S S S W W W N"), dealer: 1)
        try g.apply(.discard(try tile(g, 1, "8s").id), by: 1)
        // Seat 2 is next in turn, so could also chow; both can win.
        #expect(g.claimOptions(for: 0) == [.win] && g.claimOptions(for: 2).contains(.win))
        try g.apply(.claim(.win), by: 0)
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        #expect(r.winner == 2, "the nearest to the discarder in turn order is named first")
        #expect(r.otherWinners?.map(\.seat) == [0])
        #expect(r.otherWinners?.first?.headline == "2 han 30 fu")
        // Each hand is pinfu and all simples: 2,000 apiece from the discarder.
        #expect(r.payments == [2000, -4000, 2000, 0])
        #expect(r.dealerKeeps == false)
    }

    @Test func ifOnlyOneOfThemClaimsTheOtherIsFuritenUntilTheyDraw() throws {
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("8s 147m 258p 369s ES C"),
                             TileFace.parse("234p 456p 678m 67s 33s"), filler],
                     wall: wall(dora: "9s", live: "E E E S S S W W W N"), dealer: 1)
        try g.apply(.discard(try tile(g, 1, "8s").id), by: 1)
        try g.apply(.claim(.pass), by: 0)
        try g.apply(.claim(.win), by: 2)
        #expect(g.result?.winner == 2 && g.result?.otherWinners == nil)
        #expect(g.result?.payments == [0, -2000, 2000, 0])
    }

    @Test func otherRulesStillGiveADiscardToTheNearestClaimant() throws {
        let hk = TileFace.parse("147m 258p 369s SWN C")
        var g = Game(rules: .hongKong,
                     hands: [TileFace.parse("234m 456m 345p 67s 55s"), TileFace.parse("8s 147m 258p 369p SW F"),
                             TileFace.parse("234p 456p 678m 67s 33s"), hk],
                     wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1m E"), dealer: 3)
        g.minimumPoints = 0
        try g.apply(.discard(try #require(g.players[3].hand.first { $0.face == TileFace.parse("E")[0] }).id), by: 3)
        // Seat 0 draws and throws; seat 1 then throws the 8 of Bamboo.
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 0)
        try g.apply(.discard(try tile(g, 1, "8s").id), by: 1)
        try g.apply(.claim(.win), by: 0)
        try g.apply(.claim(.win), by: 2)
        #expect(g.result?.winner == 2)
        #expect(g.result?.otherWinners == nil)
        #expect(g.result?.payments[0] == 0)
    }

    // MARK: Abortive draws

    @Test func nineDifferentTerminalsAndHonorsCanCallTheHandOffWhenThatRuleIsPlayed() throws {
        let nine = TileFace.parse("19m 19p 19s ESW 234m 5p")
        var plain = Game(rules: .riichi, hands: [nine, filler, filler, filler], wall: wall(live: "E E E S S S W W W 6p"), dealer: 0)
        #expect(plain.turnOptions(for: 0)?.canAbort == false)
        #expect(throws: GameError.self) { try plain.apply(.abortHand, by: 0) }
        var g = Game(rules: .riichi, hands: [nine, filler, filler, filler], wall: wall(live: "E E E S S S W W W 6p"), dealer: 0,
                     houseRules: [.abortiveDraws])
        #expect(g.turnOptions(for: 0)?.canAbort == true)
        let events = try g.apply(.abortHand, by: 0)
        #expect(events.contains { if case .aborted = $0 { true } else { false } })
        let r = try #require(g.result)
        #expect(r.winner == nil && r.headline == "Abortive draw" && r.note == "Nine different terminals and honors were dealt to @0")
        #expect(r.payments == [0, 0, 0, 0] && r.dealerKeeps == true)
        // Eight kinds are not enough.
        let eight = Game(rules: .riichi, hands: [TileFace.parse("19m 19p 19s ES 2345m 5p"), filler, filler, filler],
                         wall: wall(live: "E E E S S S W W W 6p"), dealer: 0, houseRules: [.abortiveDraws])
        #expect(eight.turnOptions(for: 0)?.canAbort == false)
    }

    @Test func fourIdenticalFirstWindDiscardsCallTheHandOff() throws {
        let hand = TileFace.parse("147m 258p 369s 2m 5p 8s E")
        for rules in [[HouseRule](), [.abortiveDraws]] {
            var g = Game(rules: .riichi, hands: [hand, hand, hand, hand], wall: wall(live: "W W W S S S 3m 3p 3s 6m"), dealer: 0,
                         houseRules: rules)
            for seat in 0..<4 {
                #expect(g.current == seat && g.phase == .turn)
                try g.apply(.discard(try tile(g, seat, "E").id), by: seat)
            }
            if rules.isEmpty {
                #expect(g.phase == .turn, "without the rule play goes on")
            } else {
                #expect(g.phase == .finished)
                #expect(g.result?.note == "All four players discarded the East Wind first")
            }
        }
    }

    @Test func fourRiichiCallTheHandOffAndTheStakesStayOnTheTable() throws {
        let ready = TileFace.parse("234m 456m 345p 67s 55s")
        // Each draws a different wind, so this is not four identical first discards.
        var g = Game(rules: .riichi, hands: [ready, ready, ready, ready], wall: wall(live: "W W W S S S E S W N"), dealer: 0,
                     houseRules: [.abortiveDraws])
        for seat in 0..<4 {
            #expect(g.current == seat && g.phase == .turn)
            try g.apply(.riichi(try #require(g.lastDrawnID)), by: seat)
        }
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.note == "All four players declared riichi")
        #expect(r.payments == [-1000, -1000, -1000, -1000])
        #expect(r.sticksLeft == 4 && r.dealerKeeps == true)
    }

    @Test func fourKongsBetweenTwoPlayersCallTheHandOffAndAFifthIsNeverAllowed() throws {
        let twoKongs = TileFace.parse("1111m 2222m 345p 67s")
        let other = TileFace.parse("3333m 4444m 345p 67s")
        var g = Game(rules: .riichi, hands: [twoKongs, other, filler, filler],
                     wall: wall(live: "W W W S S S E E E 9s 9s N N"), dealer: 0, houseRules: [.abortiveDraws])
        for (seat, faces) in [(0, "1m 2m"), (1, "3m 4m")] {
            #expect(g.current == seat && g.phase == .turn)
            for face in TileFace.parse(faces) { try g.apply(.concealedKong(face), by: seat) }
            #expect(g.players[seat].melds.count == 2)
            #expect(g.turnOptions(for: seat)?.concealedKongs.isEmpty == true)
            if g.phase == .turn { try g.apply(.discard(try #require(g.lastDrawnID)), by: seat) }
        }
        #expect(g.doraIndicators.count == 5)
        #expect(g.phase == .finished)
        #expect(g.result?.note == "Four kongs were declared between the players")
    }

    // MARK: Drawn hands

    @Test func whenTheWallRunsOutReadyPlayersCollectAndAReadyDealerKeepsTheDeal() throws {
        // Too few tiles for a dead wall: four replacements and two live tiles.
        var g = Game(rules: .riichi, hands: [TileFace.parse("234m 456m 345p 67s 55s"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p 5p 5m"), dealer: 0)
        #expect(g.turnOptions(for: 0)?.riichiDiscards.isEmpty == true, "too late in the hand for riichi")
        try g.apply(.discard(try tile(g, 0, "5m").id), by: 0)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        #expect(g.phase == .finished)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.headline == "Exhaustive draw")
        #expect(r.readySeats == [0])
        #expect(r.payments == [3000, -1000, -1000, -1000])
        #expect(r.dealerKeeps == true)
        #expect(g.wall.count == 4, "the replacement tiles are left")
    }

    @Test func discardingOnlyTerminalsAndHonorsThroughADrawnHandIsPaidAsAMangan() throws {
        // The dealer throws a North Wind; seat 1 throws a 5 of Characters; then the wall is spent.
        var g = Game(rules: .riichi, hands: [TileFace.parse("234m 456m 345p 67s 55s"), filler, filler, filler],
                     wall: TileFace.parse("9p 9p 9p 9p 5m N"), dealer: 0)
        try g.apply(.discard(try tile(g, 0, "N").id), by: 0)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: 1)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.headline == "Exhaustive draw")
        #expect(r.note == "A mangan for discarding only terminals and honors, none of them called: @0")
        // A dealer's self-drawn mangan: 4,000 from everyone, in place of the ready-hand payments.
        #expect(r.payments == [12000, -4000, -4000, -4000])
    }

    // MARK: Paying for someone else's limit hand

    /// Seat 3 deals and feeds seat 0 all three dragon pungs. Seat 0 is left holding 1-2-3 and
    /// a single 5 of Characters, waiting on the 5.
    private func threeDragonsFedBySeatThree() throws -> Game {
        var g = Game(rules: .riichi,
                     hands: [TileFace.parse("CC FF PP 123m 5m 99s 8s"), TileFace.parse("5m 147m 258p 369s ESW"), filler,
                             TileFace.parse("C F P 147m 258p 369s E")],
                     wall: wall(dora: "9s", live: "5m N N N N N N N N N N"), dealer: 3)
        for (dragon, junk) in [("C", "9s"), ("F", "9s"), ("P", "8s")] {
            #expect(g.current == 3 && g.phase == .turn)
            try g.apply(.discard(try tile(g, 3, dragon).id), by: 3)
            try g.apply(.claim(.pung), by: 0)
            try g.apply(.discard(try tile(g, 0, junk).id), by: 0)
            if dragon != "P" {
                for seat in 1...2 {
                    try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
                    for other in g.seatsToAct where g.phase == .claims { try g.apply(.claim(.pass), by: other) }
                }
            }
        }
        #expect(g.players[0].melds.count == 3 && g.current == 1)
        return g
    }

    @Test func whoeverFedTheThirdDragonPaysForASelfDrawnBigThreeDragons() throws {
        var g = try threeDragonsFedBySeatThree()
        for seat in 1...3 {
            try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
            // Seat 3 has been keeping its North Winds, and lets these go by.
            for other in g.seatsToAct where g.phase == .claims { try g.apply(.claim(.pass), by: other) }
        }
        #expect(g.current == 0 && g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        #expect(r.lines.contains { $0.name == "Big Three Dragons" })
        // A yakuman drawn by a non-dealer is 32,000 in all, here from one player.
        #expect(r.payments == [32000, 0, 0, -32000])
    }

    @Test func andSharesItWithTheDiscarderWhenAnotherPlayerThrowsTheWinningTile() throws {
        var g = try threeDragonsFedBySeatThree()
        try g.apply(.discard(try tile(g, 1, "5m").id), by: 1)
        try g.apply(.claim(.win), by: 0)
        for other in g.seatsToAct where g.phase == .claims { try g.apply(.claim(.pass), by: other) }
        #expect(g.result?.payments == [32000, -16000, 0, -16000])
    }

    // MARK: Matches

    @Test func aMatchStartsAtTwentyFiveThousandAndKeepsEveryPointAccountedFor() throws {
        var match = Match(config: MatchConfig(rules: .riichi, hands: 10, minimumPoints: 0), seed: 11)
        #expect(match.scores == [25_000, 25_000, 25_000, 25_000])
        #expect(match.game.pointsToGoOut == 1, "relaxed scoring does not apply to riichi")
        var rng = SeededRNG(seed: 11)
        var kept = 0, passed = 0
        for _ in 0..<9 {
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
            }
            match.recordResult()
            let result = try #require(match.game.result)
            // Points on the table (unclaimed riichi stakes) plus the scores always make 100,000.
            #expect(match.scores.reduce(0, +) + 1000 * (result.sticksLeft ?? 0) == 100_000)
            let dealer = match.game.dealer, honba = match.game.honba ?? 0
            match.startNextHand()
            if result.dealerKeeps == true { kept += 1 } else { passed += 1 }
            #expect(match.game.dealer == (result.dealerKeeps == true ? dealer : (dealer + 1) % 4))
            let counted = result.dealerKeeps == true || result.winner == nil
            #expect(match.game.honba == (counted ? honba + 1 : 0))
            #expect(match.game.sticks == (result.sticksLeft ?? 0))
        }
        #expect(kept + passed == 9)
    }

    @Test func computerPlayersDeclareRiichiAndWinRegularly() throws {
        var wins = 0, han = 0, reached = 0, drawn = 0
        for seed in 1...40 {
            var game = Game(rules: .riichi, seed: UInt64(seed))
            var rng = SeededRNG(seed: UInt64(seed))
            var steps = 0
            while game.phase != .finished {
                steps += 1
                #expect(steps < 2000)
                let seat = try #require(game.seatsToAct.first)
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
            }
            reached += (0..<4).filter { game.hasDeclaredRiichi($0) }.count
            if let r = game.result, let w = r.winner {
                wins += 1
                han += r.points
                #expect(r.points >= 1)
                #expect(r.payments.reduce(0, +) == 0)
                #expect(r.payments[w] > 0)
            } else {
                drawn += 1
            }
        }
        #expect(wins >= 16, "expert players should win a fair share of hands, got \(wins) of 40")
        #expect(reached >= 10, "and declare riichi often, got \(reached) declarations")
        print("RIICHI wins \(wins)/40, drawn \(drawn), riichi declared \(reached), average han \(wins == 0 ? 0 : Double(han) / Double(wins))")
    }
}
