import Foundation
import Testing
@testable import MahjongCore

/// Playing a Vietnamese hand: the opening, the jokers and flowers, the calls and the payments.
@Suite struct VietnameseGameTests {
    private func faces(_ text: String) -> [TileFace] { TileFace.parse(text) }

    /// Hands with nothing in them: no pair, no two tiles of a run, and one of each wind.
    private let junk = ["147m 258p 369s ESWN", "147m 258p 369s ESWN", "147m 258p 369s ESWN", "147m 258p 369s ESWN"]

    /// A hand set up tile by tile. `draws` are taken in order, the dealer's fourteenth tile
    /// first; `replacements` come from the back of the wall in order.
    private func game(_ hands: [String], draws: String, replacements: String = "", dealer: Seat = 0, round: Wind = .east,
                      options: [HouseRule] = [], setup: VietnameseSetup? = nil, spare: Int = 40) -> Game {
        let wall = faces(replacements) + [TileFace](repeating: .suited(.characters, 9), count: spare) + faces(draws).reversed()
        return Game(rules: .vietnamese, hands: hands.map(faces), wall: wall, dealer: dealer, prevalentWind: round,
                    houseRules: options, vietnamese: setup)
    }

    private func id(_ g: Game, _ seat: Seat, _ face: String) -> Int {
        g.players[seat].hand.first { $0.face == faces(face)[0] }!.id
    }

    /// Everyone asked about the discard lets it go.
    private func passAll(_ g: inout Game) throws {
        while g.phase == .claims || g.phase == .robKong, let seat = g.seatsToAct.first {
            try g.apply(.claim(.pass), by: seat)
        }
    }

    /// The player to move throws the tile just drawn, and nobody calls it.
    private func throwDrawn(_ g: inout Game) throws {
        let seat = g.current
        try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
        try passAll(&g)
    }

    // MARK: The tiles

    @Test func theClassicSetHas160TilesAndTheModernUpTo184() {
        let classic = Game(rules: .vietnamese, seed: 3)
        #expect(classic.tileCount == 160)
        var setup = VietnameseSetup()
        for sets in 2...4 {
            setup.jokerSets = sets
            let g = Game(rules: .vietnamese, seed: 3, vietnamese: setup)
            #expect(g.tileCount == 152 + 8 * sets)
            let all = g.wall + g.players.flatMap { $0.hand + $0.flowers }
            // Each copy of a joker has its own frame.
            for joker in LimitedJoker.allCases where joker != .honor {
                #expect(Set(all.filter { $0.face == .joker(joker) }.compactMap(\.frame)) == Set(0..<sets))
            }
            #expect(all.filter(\.face.isBigFlower).count == sets)
        }
        // The Honor Joker is played in place of the Wind or the Dragon Joker.
        setup.jokerSets = 3
        setup.honorFor = .wind
        let honor = Game(rules: .vietnamese, seed: 3, vietnamese: setup)
        let tiles = honor.wall + honor.players.flatMap { $0.hand + $0.flowers }
        #expect(tiles.filter { $0.face == .joker(.honor) }.count == 3 && !tiles.contains { $0.face == .joker(.wind) })
        #expect(tiles.filter { $0.face == .joker(.dragon) }.count == 3)
        // It is a Modern tile: one set of jokers has none.
        setup.jokerSets = 1
        #expect(!Game(rules: .vietnamese, seed: 3, vietnamese: setup).wall.contains { $0.face == .joker(.honor) })
    }

    @Test func kingsAndQueensAreFlowersAndTheBigFlowerIsABonusTile() {
        #expect(TileFace.king(2).isFlower && TileFace.queen(4).isFlower && TileFace.king(2).flowerNumber == 2 && TileFace.queen(4).flowerNumber == 4)
        #expect(TileFace.bigFlower.isBonus && !TileFace.bigFlower.isFlower && !TileFace.bigFlower.isLimitedJoker)
        #expect(faces("1k 4q 1j 5j 9j") == [.king(1), .queen(4), .joker(.anything), .bigFlower, .joker(.honor)])
        #expect(faces("1k 4q 1j 5j 9j").map(\.description) == ["K1", "Q4", "V1", "V5", "V9"])
        #expect(LimitedJoker.allCases.allSatisfy { !$0.name.isEmpty && !$0.glyph.isEmpty })
    }

    // MARK: The opening

    @Test func theDealerHasFourteenTilesAndFlowersAreReplacedBeforePlay() {
        var hands = junk
        hands[1] = "147m 258p 369s ES 1h 2k"
        let g = game(hands, draws: "9s", replacements: "5m 5p")
        #expect(g.phase == .turn && g.current == 0)
        #expect(g.players.map(\.hand.count) == [14, 13, 13, 13])
        // Both of South's flowers were set aside and replaced from the back of the wall.
        #expect(g.players[1].flowers.map(\.face) == faces("1h 2k"))
        #expect(g.players[1].hand.map(\.face).contains(.suited(.characters, 5)) && g.players[1].hand.map(\.face).contains(.suited(.dots, 5)))
        #expect(!g.mayThrowSpecial(1) && g.mayThrowSpecial(0))
    }

    @Test func aPlayerDealtAJokerSaysWhetherToSetItAside() throws {
        var hands = junk
        hands[2] = "147m 258p 369s ES 1j 8j"
        var g = game(hands, draws: "9s", replacements: "5m 5p")
        // The dealer and South have nothing to decide; West is asked.
        #expect(g.phase == .opening && g.seatsToAct == [2])
        #expect(throws: GameError.self) { try g.apply(.setAside([id(g, 2, "1m")]), by: 2) }
        try g.apply(.setAside([id(g, 2, "1j"), id(g, 2, "8j")]), by: 2)
        // Both were set aside in one move, before play, and replaced.
        #expect(g.phase == .turn && g.current == 0)
        #expect(g.asideJokers?[2].map(\.atStart) == [true, true])
        #expect(Set(g.asideJokers?[2].map(\.batch) ?? []).count == 1)
        #expect(g.players[2].flowers.count == 2 && g.players[2].hand.count == 13)
    }

    @Test func jokersMayBeKeptToPlayWith() throws {
        var hands = junk
        hands[3] = "147m 258p 369s ESW 2j"
        var g = game(hands, draws: "9s")
        #expect(g.phase == .opening && g.seatsToAct == [3])
        try g.apply(.setAside([]), by: 3)
        #expect(g.phase == .turn && g.asideJokers?[3].isEmpty == true && g.mayThrowSpecial(3))
    }

    @Test func aDealerDealtOneFlowerMayKeepItToThrow() throws {
        var hands = junk
        hands[0] = "147m 258p 369s ESW 3h"
        var g = game(hands, draws: "9s", replacements: "5m")
        #expect(g.phase == .opening && g.seatsToAct == [0] && g.players[0].flowers.isEmpty)
        try g.apply(.setAside([]), by: 0)
        let flower = id(g, 0, "3h")
        let o = try #require(g.turnOptions(for: 0))
        // It cannot stay in the hand: it is thrown, or set aside after all.
        #expect(o.heldFlower == flower && o.setAside == [flower] && !o.canWin)
        #expect(throws: GameError.self) { try g.apply(.discard(id(g, 0, "1m")), by: 0) }
        var aside = g
        try aside.apply(.setAside([flower]), by: 0)
        #expect(aside.players[0].flowers.map(\.id) == [flower] && aside.players[0].hand.count == 14 && !aside.mayThrowSpecial(0))
        try g.apply(.discard(flower), by: 0)
        try passAll(&g)
        #expect(g.thrownSpecial?[0] == faces("3h") && g.mayThrowSpecial(0))
        // With two flowers dealt there is nothing to decide: both are set aside.
        hands[0] = "147m 258p 369s ES 3h 4h"
        let two = game(hands, draws: "9s", replacements: "5m 5p")
        #expect(two.phase == .turn && two.players[0].flowers.count == 2)
    }

    // MARK: Flowers and jokers in play

    @Test func aFlowerDrawnIsSetAsideUnlessThePlayerMayThrowIt() throws {
        var hands = junk
        hands[2] = "147m 258p 369s ES 1h 2k"
        var g = game(hands, draws: "9s 3h 4h", replacements: "5m 5p 6m")
        try throwDrawn(&g)
        // South has laid nothing down, so the flower comes into the hand to be thrown or set aside.
        #expect(g.current == 1 && g.players[1].hand.count == 14 && g.turnOptions(for: 1)?.heldFlower != nil)
        try g.apply(.setAside([id(g, 1, "3h")]), by: 1)
        #expect(g.players[1].flowers.map(\.face) == faces("3h") && g.drewReplacement)
        try throwDrawn(&g)
        // West set two aside at the deal, so the next is set aside without asking.
        #expect(g.current == 2 && g.players[2].flowers.count == 3 && g.players[2].hand.count == 14)
        #expect(g.turnOptions(for: 2)?.heldFlower == nil)
    }

    @Test func aJokerHeldMayBeSetAsideAfterADraw() throws {
        var hands = junk
        hands[0] = "147m 258p 369s ESW 6j"
        var g = game(hands, draws: "9s", replacements: "5m")
        try g.apply(.setAside([]), by: 0)
        let joker = id(g, 0, "6j")
        #expect(g.turnOptions(for: 0)?.setAside == [joker])
        try g.apply(.setAside([joker]), by: 0)
        #expect(g.asideJokers?[0].map(\.atStart) == [false] && g.players[0].hand.count == 14 && g.drewReplacement)
        #expect(g.players[0].hand.contains { $0.id == g.lastDrawnID && $0.face == .suited(.characters, 5) })
    }

    @Test func aJokerCannotBeThrownOnceSomethingIsLaidDown() throws {
        var hands = junk
        hands[0] = "147m 258p 369s ES 2j 3h 4h"
        var g = game(hands, draws: "9s", replacements: "5m 5p")
        try g.apply(.setAside([]), by: 0)
        #expect(!g.mayThrowSpecial(0))
        #expect(g.turnOptions(for: 0)?.barredDiscards == faces("2j"))
        #expect(throws: GameError.self) { try g.apply(.discard(id(g, 0, "2j")), by: 0) }
        // With nothing laid down it may be.
        hands[0] = "147m 258p 369s ESWN 2j"
        var free = game(hands, draws: "9s")
        try free.apply(.setAside([]), by: 0)
        try free.apply(.discard(id(free, 0, "2j")), by: 0)
        try passAll(&free)
        #expect(free.thrownSpecial?[0] == faces("2j"))
    }

    // MARK: Calls

    @Test func aPungMayBeMadeWithJokersAndTheFewerJokersHaveTheBetterClaim() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 5p"
        hands[1] = "147m 258s 369s ES 5p 2j"
        hands[2] = "147m 258s 369s ES 5p 5p"
        var g = game(hands, draws: "9s")
        try g.apply(.setAside([]), by: 1)
        try g.apply(.discard(id(g, 0, "5p")), by: 0)
        let withJoker = Claim.expose([id(g, 1, "5p"), id(g, 1, "2j")])
        #expect(g.claimOptions(for: 1) == [withJoker])
        #expect(g.claimOptions(for: 2) == [.pung])
        try g.apply(.claim(withJoker), by: 1)
        let events = try g.apply(.claim(.pung), by: 2)
        // West's pung of real tiles beats South's, though South is nearer in turn.
        #expect(g.current == 2 && g.players[2].melds.first?.face == .suited(.dots, 5))
        #expect(events.contains(.outranked(1, withJoker, by: 2, .pung)))
        #expect(g.turnOptions(for: 2)?.setAside.isEmpty == true)
    }

    @Test func aKongNeedsFourRealTilesAndBeatsAPung() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 5p"
        hands[1] = "147m 258s 369s E 5p 5p 1j"
        hands[2] = "147m 258s 36s ES 5p 5p 5p"
        var g = game(hands, draws: "9s", replacements: "6m")
        try g.apply(.setAside([]), by: 1)
        try g.apply(.discard(id(g, 0, "5p")), by: 0)
        // Two real tiles and a joker are a pung, not a kong.
        #expect(g.claimOptions(for: 1) == [.pung])
        #expect(Set(g.claimOptions(for: 2)) == [.kong, .pung])
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.claim(.kong), by: 2)
        #expect(g.current == 2 && g.players[2].melds.first?.kind == .kong && g.drewReplacement)
    }

    @Test func aRunMayBeCalledWithAJokerFromThePlayerOnTheLeft() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 5p"
        hands[1] = "147m 258s 369s ES 6p 8j"
        hands[2] = "147m 258s 369s ES 6p 8j"
        var g = game(hands, draws: "9s")
        try g.apply(.setAside([]), by: 1)
        try g.apply(.setAside([]), by: 2)
        try g.apply(.discard(id(g, 0, "5p")), by: 0)
        // South sits after the dealer and may chow; West may not. Neither has a pair for a pung... but a joker and a 5 would not do either.
        let chows = g.claimOptions(for: 1)
        #expect(!chows.isEmpty && chows.allSatisfy { if case .chow = $0 { true } else { false } })
        #expect(g.claimOptions(for: 2).isEmpty)
        try g.apply(.claim(chows[0]), by: 1)
        let run = try #require(g.players[1].melds.first)
        #expect(run.kind == .chow && run.tiles.count == 3 && run.tiles.filter { $0.face.isLimitedJoker }.count == 1)
        // The joker lies where the missing tile would be, and the run is named for its lowest tile.
        #expect(run.face.suit == .dots && (run.face.rank == 4 || run.face.rank == 5))
        #expect(!g.mayThrowSpecial(1))
    }

    @Test func aJokerThrownIsTakenForWhatItIs() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESWN 2j"
        hands[1] = "147m 258s 369s ES 4p 5p"
        hands[2] = "147m 258s 369s ES 7p 7p"
        hands[3] = "147m 258s 369s ES 2s 2s"
        var g = game(hands, draws: "9s")
        try g.apply(.setAside([]), by: 0)
        try g.apply(.discard(id(g, 0, "2j")), by: 0)
        // The Dot Joker makes a run with South's dots and a pung with West's. North's pair of bamboo is no use.
        #expect(g.claimOptions(for: 1) == [.chow([id(g, 1, "4p"), id(g, 1, "5p")])])
        #expect(g.claimOptions(for: 2) == [.expose(g.players[2].hand.filter { $0.face == .suited(.dots, 7) }.map(\.id))])
        #expect(g.claimOptions(for: 3).isEmpty)
        try g.apply(.claim(.pass), by: 1)
        try g.apply(.claim(g.claimOptions(for: 2)[0]), by: 2)
        // The set is a pung of sevens, with the joker in it.
        let pung = try #require(g.players[2].melds.first)
        #expect(pung.kind == .pung && pung.face == .suited(.dots, 7) && pung.tiles.contains { $0.face == .joker(.dot) })
        // It was not gone out on, so it counts as thrown safely.
        #expect(g.thrownSpecial?[0] == faces("2j"))
    }

    @Test func aPungLetGoCannotBeCalledUntilThePlayerHasDrawnAndDiscarded() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 5p"
        hands[1] = "147m 258s 369s ESW 5p"
        hands[2] = "147m 258s 369s ES 5p 5p"
        hands[3] = "147m 258s 369s ESW 5p"
        var g = game(hands, draws: "9s 9s 9s 9s")
        try g.apply(.discard(id(g, 0, "5p")), by: 0)
        #expect(g.claimOptions(for: 2) == [.pung])
        try g.apply(.claim(.pass), by: 2)
        #expect(g.missedPung(.suited(.dots, 5), for: 2))
        // South throws another: West is not even asked.
        try g.apply(.discard(id(g, 1, "5p")), by: 1)
        #expect(g.phase == .turn && g.current == 2)
        // Having drawn and discarded, West may call the next one.
        try throwDrawn(&g)
        #expect(!g.missedPung(.suited(.dots, 5), for: 2))
        try g.apply(.discard(id(g, 3, "5p")), by: 3)
        #expect(g.claimOptions(for: 2) == [.pung])
    }

    @Test func aWinLetGoCannotBeCalledAgainButCanBeDrawn() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 3p"
        hands[1] = "147m 258s 369s ESW 3p"
        hands[2] = "123m 456m 789m 12p WW"
        var g = game(hands, draws: "9s 9s 3p")
        try g.apply(.discard(id(g, 0, "3p")), by: 0)
        #expect(g.claimOptions(for: 2).contains(.win))
        try g.apply(.claim(.pass), by: 2)
        try g.apply(.discard(id(g, 1, "3p")), by: 1)
        // The second one may be called for a run, but not to go out.
        #expect(g.missedWin(.suited(.dots, 3), for: 2))
        #expect(g.claimOptions(for: 2) == [.chow([id(g, 2, "1p"), id(g, 2, "2p")])])
        try g.apply(.claim(.pass), by: 2)
        // West may still draw the tile and go out.
        #expect(g.phase == .turn && g.current == 2 && g.turnOptions(for: 2)?.canWin == true)
    }

    // MARK: Pushing a joker out

    @Test func theRealTilePushesAJokerOutOfAPung() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 5p"
        hands[1] = "147m 258s 369s E 5p 2j 9p"
        var g = game(hands, draws: "9s 9s 9s 9s 5p 9s 9s 9s 5p", replacements: "6m 7m")
        try g.apply(.setAside([]), by: 1)
        try g.apply(.discard(id(g, 0, "5p")), by: 0)
        try g.apply(.claim(g.claimOptions(for: 1)[0]), by: 1)
        // No draw, so nothing may be set aside or pushed out this turn.
        #expect(g.turnOptions(for: 1)?.bounces.isEmpty == true)
        try g.apply(.discard(id(g, 1, "9p")), by: 1)
        try passAll(&g)
        for _ in 0..<3 { try throwDrawn(&g) }
        // South draws the real five: the joker can come out, but the pung cannot yet become a kong.
        let o = try #require(g.turnOptions(for: 1))
        #expect(o.bounces.count == 1 && o.addKongs.isEmpty)
        let events = try g.apply(.bounce(handTileID: o.bounces[0].handTileID, meldIndex: 0), by: 1)
        #expect(events.contains(.bounced(1, .joker(.dot))))
        #expect(g.players[1].melds[0].tiles.allSatisfy { $0.face == .suited(.dots, 5) })
        #expect(g.players[1].flowers.map(\.face) == faces("2j") && g.asideJokers?[1].map(\.atStart) == [false])
        #expect(g.players[1].hand.count == 11 && g.drewReplacement)
        try throwDrawn(&g)
        for _ in 0..<3 { try throwDrawn(&g) }
        // With every tile real, the fourth makes a kong.
        #expect(g.turnOptions(for: 1)?.addKongs == faces("5p"))
    }

    // MARK: Winning and paying

    @Test func theDealerGoingOutAtOnceIsPaidDoubleByEveryone() throws {
        var hands = junk
        hands[0] = "123m 456m 789m 12p EE"
        var g = game(hands, draws: "3p")
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        let r = try #require(g.result)
        // Blessing of Heaven (2 mủn), Single Wait and Fully Closed: 2 mủn 2 phán, which is 140 doubled.
        #expect(r.points == 14 && r.headline == "2 mủn 2 phán" && r.selfDrawn)
        #expect(r.payments == [420, -140, -140, -140])
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
    }

    @Test func theDiscarderPaysDoubleAndTheOthersOnce() throws {
        var hands = junk
        hands[2] = "123m 456m 789m 12p CC"
        var g = game(hands, draws: "9s 3p")
        try throwDrawn(&g)
        try g.apply(.discard(id(g, 1, "3p")), by: 1)
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        // A hand worth nothing, with no joker in it: 1 mủn.
        #expect(r.points == 6 && r.lines.map(\.name) == ["No Jokers Mosquito Hand"])
        #expect(r.payments == [-32, -64, 128, -32])
    }

    @Test func goingOutOnTheDealersFirstDiscardIsTheBlessingOfEarth() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 3p"
        hands[2] = "123m 456m 789m 12p CC"
        var g = game(hands, draws: "9s")
        try g.apply(.discard(id(g, 0, "3p")), by: 0)
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        #expect(r.points == 12 && r.lines.map(\.name) == ["Blessing of Earth"])
        #expect(r.payments == [-128, -64, 256, -64])
    }

    @Test func aFlowerThrownCanBeGoneOutOnAndWhoeverThrewItPaysForEveryone() throws {
        var hands = junk
        hands[2] = "123m 456m 789m 12p NN"
        hands[3] = "147m 258s 369s ES 7p 7p"
        var g = game(hands, draws: "9s 3h")
        try throwDrawn(&g)
        // South has laid nothing down, so may throw the flower just drawn.
        try g.apply(.discard(id(g, 1, "3h")), by: 1)
        // A flower can only be gone out on: North's pair has no call on it.
        #expect(g.claimOptions(for: 2) == [.win] && g.claimOptions(for: 3).isEmpty)
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        // All Runs with the flower as an Anything Joker (1 phán), and a mủn more for the thrower:
        // 1 mủn 1 phán is 70 doubled and 38 twice, all from South.
        #expect(r.winner == 2 && r.loser == 1 && r.points == 7)
        #expect(r.payments == [0, -146, 146, 0])
        #expect(r.lines.contains { $0.name == "Paid for by @1" && $0.points == 6 })
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
        let sheet = try #require(r.sheets?[2])
        // The flower is shown in the run it finished.
        #expect(sheet.groups.contains { $0.kind == .chow && $0.tiles.contains { $0.face == .flower(3) } })
    }

    @Test func aKongRobbedIsPaidForByThePlayerWhoseItWas() throws {
        var hands = junk
        hands[3] = "147m 258s 369s ESW 5p"
        hands[0] = "147m 258s 369s ES 5p 5p"
        hands[1] = "123m 456m 789m 4p NN E"
        var g = game(hands, draws: "1s 6p 2s 3s 5p", dealer: 3)
        try g.apply(.discard(id(g, 3, "5p")), by: 3)
        try g.apply(.claim(.pung), by: 0)
        try g.apply(.discard(id(g, 0, "9s")), by: 0)
        try passAll(&g)
        // West draws into a wait on the five of dots, and throws the East.
        try g.apply(.discard(id(g, 1, "E")), by: 1)
        try passAll(&g)
        try throwDrawn(&g)
        try throwDrawn(&g)
        #expect(g.current == 0 && g.turnOptions(for: 0)?.addKongs == faces("5p"))
        try g.apply(.addKong(.suited(.dots, 5)), by: 0)
        #expect(g.phase == .robKong && g.claimOptions(for: 1) == [.win])
        try g.apply(.claim(.win), by: 1)
        let r = try #require(g.result)
        // All Runs and Robbing a Kong: 2 phán, paid as on a discard (4 + 2 + 2). The others pay
        // what 1 phán would have cost them, and the robbed player the rest.
        #expect(r.points == 2 && Set(r.lines.map(\.name)) == ["All Runs", "Robbing a Kong"])
        #expect(r.payments == [-6, 8, -1, -1])
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
    }

    // MARK: Paying for everyone

    @Test func throwingIntoThreeSetsOfOneSuitPaysTheWholeFlush() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW 1p"
        hands[1] = "11p 33p 55p 77p 99p ESW"
        hands[2] = "147m 258s 369s N 3p 5p 7p"
        var g = game(hands, draws: "9s 2m 2m 2m")
        try g.apply(.discard(id(g, 0, "1p")), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(id(g, 1, "E")), by: 1)
        for (feed, away) in [("3p", "S"), ("5p", "W")] {
            try g.apply(.discard(id(g, 2, feed)), by: 2)
            try g.apply(.claim(.pung), by: 1)
            try g.apply(.discard(id(g, 1, away)), by: 1)
        }
        // Three sets of dots are showing, and West throws another dot.
        try g.apply(.discard(id(g, 2, "7p")), by: 2)
        try g.apply(.claim(.win), by: 1)
        let r = try #require(g.result)
        #expect(r.lines.contains { $0.name == "Full Flush" } && r.lines.contains { $0.name == "Paid for by @2" && $0.points == 0 })
        let whole = VietnameseScorer.payment(r.points)
        #expect(r.payments == [0, whole.double + 2 * whole.single, -(whole.double + 2 * whole.single), 0])
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
    }

    @Test func throwingTheThirdDragonPaysForBigThreeDragons() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW C"
        hands[1] = "CC FF PP 123m 99m ES"
        hands[2] = "147m 258s 369s N F P 5p"
        var g = game(hands, draws: "9s 2m 2m")
        try g.apply(.discard(id(g, 0, "C")), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(id(g, 1, "E")), by: 1)
        try g.apply(.discard(id(g, 2, "F")), by: 2)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(id(g, 1, "S")), by: 1)
        // Two dragon sets are showing, and West throws the third dragon: South goes out on it.
        try g.apply(.discard(id(g, 2, "P")), by: 2)
        try g.apply(.claim(.win), by: 1)
        let r = try #require(g.result)
        // Big Three Dragons, Half Flush and the No Jokers Bonus: 3 mủn, all from West.
        #expect(r.points == 18 && r.payments == [0, 384, -384, 0])
        #expect(r.lines.contains { $0.name == "Paid for by @2" })
    }

    @Test func feedingTheThirdDragonSetPaysWhenTheHandIsThenDrawn() throws {
        var hands = junk
        hands[0] = "147m 258s 369s ESW C"
        hands[1] = "CC FF PP 123m 99m ES"
        hands[2] = "147m 258s 369s N F P 5p"
        var g = game(hands, draws: "9s 2m 2m 2m 2m 2m 9m")
        try g.apply(.discard(id(g, 0, "C")), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(id(g, 1, "E")), by: 1)
        for (feed, away) in [("F", "S"), ("P", "9m")] {
            try g.apply(.discard(id(g, 2, feed)), by: 2)
            try g.apply(.claim(.pung), by: 1)
            try g.apply(.discard(id(g, 1, away)), by: 1)
            try passAll(&g)
        }
        for _ in 0..<3 { try throwDrawn(&g) }
        #expect(g.current == 1 && g.turnOptions(for: 1)?.canWin == true)
        try g.apply(.declareWin, by: 1)
        let r = try #require(g.result)
        // Big Three Dragons, Half Flush, Pair Wait and the No Jokers Bonus: 3 mủn 1 phán,
        // 198 doubled from each, and West pays it all for feeding the third set.
        #expect(r.points == 19 && r.selfDrawn && r.payments == [0, 594, -594, 0])
        #expect(r.lines.contains { $0.name == "Paid for by @2" })
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
    }

    @Test func aNewTileThrownWithFewerThanFourLeftPaysForEveryone() throws {
        var hands = junk
        hands[2] = "123m 456m 789m 12p CC"
        var g = game(hands, draws: "9s 3p", spare: 26)
        try throwDrawn(&g)
        #expect(g.tilesToDraw == 0)
        // Nobody has thrown a three of dots, and South holds a nine of bamboo, which is safe.
        try g.apply(.discard(id(g, 1, "3p")), by: 1)
        try g.apply(.claim(.win), by: 2)
        let r = try #require(g.result)
        #expect(r.points == 6 && r.payments == [0, -128, 128, 0])
        #expect(r.lines.contains { $0.name == "Paid for by @1" })
        // With more of the wall left, everyone pays their own share.
        var early = game(hands, draws: "9s 3p")
        try throwDrawn(&early)
        try early.apply(.discard(id(early, 1, "3p")), by: 1)
        try early.apply(.claim(.win), by: 2)
        #expect(early.result?.payments == [-32, -64, 128, -32])
    }

    // MARK: No Flowers, No Leaves

    @Test func threeBlueJokersThrownSafelyWinAtOnce() throws {
        var hands = junk
        hands[0] = "147m 258p 369s E 2j 3j 4j"
        var g = game(hands, draws: "9s E E E 8s S S S 7s")
        try g.apply(.setAside([]), by: 0)
        for joker in ["2j", "3j"] {
            try g.apply(.discard(id(g, 0, joker)), by: 0)
            try passAll(&g)
            for _ in 0..<3 { try throwDrawn(&g) }
        }
        #expect(g.current == 0 && g.thrownSpecial?[0] == faces("2j 3j"))
        try g.apply(.discard(id(g, 0, "4j")), by: 0)
        // The third: the player is asked about their own discard.
        #expect(g.phase == .claims && g.seatsToAct.contains(0) && g.claimOptions(for: 0) == [.win])
        for seat in g.seatsToAct where seat != 0 { try g.apply(.claim(.pass), by: seat) }
        let events = try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(events.contains(.won(0)) && r.winner == 0 && r.loser == nil && r.selfDrawn)
        // A mủn, paid as for a tile drawn: 64 from each.
        #expect(r.points == 6 && r.lines.map(\.name) == ["Discarding Blue Jokers"] && r.payments == [192, -64, -64, -64])
        #expect(Transfer.net(try #require(r.transfers)) == r.payments)
        #expect(r.sheets?.count == 4)
    }

    @Test func theWinAtOnceMayBeLeftToThrowAFourth() throws {
        var hands = junk
        hands[0] = "147m 258p 369s 2j 3j 4j 1j"
        var g = game(hands, draws: "9s E E E 8s S S S 7s W W W 6s")
        try g.apply(.setAside([]), by: 0)
        for joker in ["2j", "3j", "4j"] {
            try g.apply(.discard(id(g, 0, joker)), by: 0)
            try passAll(&g)
            for _ in 0..<3 { try throwDrawn(&g) }
        }
        #expect(g.phase == .turn && g.current == 0 && g.thrownSpecial?[0].count == 3)
        try g.apply(.discard(id(g, 0, "1j")), by: 0)
        for seat in g.seatsToAct where seat != 0 { try g.apply(.claim(.pass), by: seat) }
        try g.apply(.claim(.win), by: 0)
        // Each blue joker after the third adds a mủn.
        #expect(g.result?.points == 12 && g.result?.payments == [384, -128, -128, -128])
    }

    @Test func threeThrownSafelyAndTheNextSuitTileWins() throws {
        var hands = junk
        hands[0] = "147m 258p 369s 2s 2j 6j 3h"
        var g = game(hands, draws: "9s E E E 8s S S S 7s 5s")
        try g.apply(.setAside([]), by: 0)
        for special in ["3h", "2j", "6j"] {
            #expect(!g.canWinByDiscarding(0))
            try g.apply(.discard(id(g, 0, special)), by: 0)
            // A flower, a blue joker and a red one: nothing to win at once.
            #expect(!g.seatsToAct.contains(0) || g.phase == .turn)
            try passAll(&g)
            if special != "6j" { for _ in 0..<3 { try throwDrawn(&g) } }
        }
        // Nothing laid down, three thrown, and only suit tiles left: any suit tile wins.
        #expect(g.canWinByDiscarding(0) && g.waitingFaces(for: 0).count == 27)
        try g.apply(.discard(id(g, 1, "5s")), by: 1)
        #expect(g.claimOptions(for: 0) == [.win])
        try g.apply(.claim(.win), by: 0)
        let r = try #require(g.result)
        #expect(r.winner == 0 && r.loser == 1 && r.lines.map(\.name) == ["Discarding Flowers and Jokers"] && r.points == 6)
        #expect(r.payments == [128, -64, -32, -32])
    }

    // MARK: The end of the hand

    @Test func theLastTwentySixTilesAreNotDrawn() throws {
        var g = game(junk, draws: "9s 8s", spare: 26)
        try throwDrawn(&g)
        // South has drawn the last tile: nothing more may be set aside or declared.
        #expect(g.current == 1 && g.wallIsSpent && g.tilesToDraw == 0)
        try throwDrawn(&g)
        let r = try #require(g.result)
        #expect(g.phase == .finished && r.winner == nil && r.payments == [0, 0, 0, 0])
    }

    @Test func aDiscardCanStillBePungedOnceTheWallIsSpentButNotKonged() throws {
        var hands = junk
        hands[1] = "147m 258s 369s ESW 5p"
        hands[3] = "147m 258s 36s ES 5p 5p 5p"
        var g = game(hands, draws: "9s 8s", spare: 26)
        try throwDrawn(&g)
        try g.apply(.discard(id(g, 1, "5p")), by: 1)
        // A kong would need a replacement tile, and there is none.
        #expect(g.claimOptions(for: 3) == [.pung])
        try g.apply(.claim(.pung), by: 3)
        // North throws, and with nothing for the next player to draw the hand is a draw.
        try g.apply(.discard(id(g, 3, "E")), by: 3)
        try passAll(&g)
        #expect(g.phase == .finished && g.result?.winner == nil)
    }

    @Test func theDealerStaysAfterWinningOrADrawAndARunOfWinsIsCounted() throws {
        var match = Match(config: MatchConfig(rules: .vietnamese, hands: 12), seed: 5)
        var rng = SeededRNG(seed: 5)
        var streaks = [0, 0, 0, 0]
        for _ in 0..<12 {
            let dealer = match.game.dealer
            #expect(match.game.winStreaks ?? [0, 0, 0, 0] == streaks)
            var steps = 0
            while match.game.phase != .finished {
                let seat = try #require(match.game.seatsToAct.first)
                try match.game.apply(Bot(level: .intermediate).decide(match.game, seat: seat, rng: &rng), by: seat)
                steps += 1
                try #require(steps < 5000)
            }
            let r = try #require(match.game.result)
            #expect(r.payments.reduce(0, +) == 0)
            if let w = r.winner { streaks = (0..<4).map { $0 == w ? streaks[$0] + 1 : 0 } }
            match.recordResult()
            guard !match.isOver else { break }
            match.startNextHand()
            let kept = r.winner == nil || r.winner == dealer
            #expect(match.game.dealer == (kept ? dealer : (dealer + 1) % 4))
        }
    }

    @Test func wholeMatchesPlayOutUnderEveryOption() throws {
        var setup = VietnameseSetup()
        setup.jokerSets = 3
        setup.honorFor = .dragon
        setup.munBonus = 10
        setup.quadBonus = 5
        let all = HouseRule.allCases.filter { $0.rules == .vietnamese }
        for (seed, config) in [MatchConfig(rules: .vietnamese, hands: 6, houseRules: all),
                               MatchConfig(rules: .vietnamese, hands: 6, houseRules: all, vietnamese: setup)].enumerated() {
            var match = Match(config: config, seed: UInt64(seed + 11))
            var rng = SeededRNG(seed: UInt64(seed))
            for _ in 0..<6 {
                var steps = 0
                while match.game.phase != .finished {
                    let seat = try #require(match.game.seatsToAct.first)
                    let level: BotLevel = [.beginner, .intermediate, .expert, .expert][seat]
                    try match.game.apply(Bot(level: level).decide(match.game, seat: seat, rng: &rng), by: seat)
                    #expect(match.game.tileCount == (config.vietnamese?.tileCount ?? 160))
                    steps += 1
                    try #require(steps < 5000)
                }
                let r = try #require(match.game.result)
                #expect(r.payments.reduce(0, +) == 0)
                #expect(Transfer.net(try #require(r.transfers)) == r.payments)
                #expect(r.sheets?.count == 4)
                match.recordResult()
                // The hand can be gone back over move by move.
                #expect(match.history.last?.review() != nil)
                match.startNextHand()
            }
        }
    }

    // MARK: The levels of the computer players

    /// Sixty hands with every seat at one level: how many discards a hand lasts, and how many
    /// were over within six rounds of the table.
    private func pace(_ levels: [BotLevel]) -> (discards: Double, early: Int, wins: [Int]) {
        var total = 0, early = 0, wins = [0, 0, 0, 0]
        for n in 0..<60 {
            var g = Game(rules: .vietnamese, dealer: n % 4, seed: UInt64(1000 + n * 31))
            var rng = SeededRNG(seed: UInt64(77 + n))
            var discards = 0, steps = 0
            while g.phase != .finished, steps < 3000, let seat = g.seatsToAct.first {
                steps += 1
                let action = Bot(level: levels[seat]).decide(g, seat: seat, rng: &rng)
                if case .discard = action { discards += 1 }
                guard (try? g.apply(action, by: seat)) != nil else { break }
            }
            total += discards
            if let winner = g.result?.winner {
                wins[winner] += 1
                if discards <= 24 { early += 1 }
            }
        }
        return (Double(total) / 60, early, wins)
    }

    @Test func theLowerLevelsGiveMoreRoom() {
        // Hands are quick under these rules, so the level has to be felt in how long one
        // lasts: an expert table is the quickest, a beginner one the slowest by a good way.
        let beginner = pace([.beginner, .beginner, .beginner, .beginner])
        let intermediate = pace([.intermediate, .intermediate, .intermediate, .intermediate])
        let expert = pace([.expert, .expert, .expert, .expert])
        print("PROBE vietnamese pace: beginner \(beginner.discards) discards (\(beginner.early) early), intermediate \(intermediate.discards) (\(intermediate.early)), expert \(expert.discards) (\(expert.early))")
        #expect(beginner.discards >= expert.discards + 6, "\(beginner.discards) against \(expert.discards)")
        #expect(intermediate.discards >= expert.discards + 2, "\(intermediate.discards) against \(expert.discards)")
        #expect(beginner.discards > intermediate.discards)
        #expect(beginner.early < expert.early)
        // And an expert among beginners wins more of the hands than one among experts.
        let amongBeginners = pace([.expert, .beginner, .beginner, .beginner]).wins[0]
        let amongExperts = pace([.expert, .expert, .expert, .expert]).wins[0]
        print("PROBE vietnamese: an expert wins \(amongBeginners) of 60 among beginners, \(amongExperts) among experts")
        #expect(amongBeginners > amongExperts)
    }

    @Test func aBeginnerSetsEveryJokerAsideAndAnIntermediateKeepsOne() throws {
        // Two jokers that stand for anything, dealt to the first seat, and nothing else special.
        let hands = [TileFace.parse("123m 456p 789s EE") + [TileFace.joker(.anything), TileFace.joker(.anything)],
                     TileFace.parse("147m 258p 369s ESWN"), TileFace.parse("147m 258p 369s ESWN"), TileFace.parse("147m 258p 369s ESWN")]
        let game = Game(rules: .vietnamese, hands: hands, wall: [TileFace](repeating: TileFace.parse("9s")[0], count: 40))
        #expect(game.phase == .opening)
        func aside(_ level: BotLevel) -> Int {
            var rng = SeededRNG(seed: 1)
            if case .setAside(let ids) = Bot(level: level).decide(game, seat: 0, rng: &rng) { return ids.count }
            return -1
        }
        // Before play a beginner and an intermediate player lay down both; an expert, whose
        // hand is nearly made, keeps them to finish it.
        #expect(aside(.beginner) == 2 && aside(.intermediate) == 2 && aside(.expert) == 0)
    }
}
