import Foundation
import Testing
@testable import MahjongCore

@Suite struct IndianTests {
    // MARK: What makes a hand

    /// Whether these concealed tiles (`J` for a joker) finish a hand beside `melds` sets shown.
    private func wins(_ tiles: String, melds: Int = 0) -> Bool {
        let faces = TileFace.parse(tiles)
        return IndianScorer.isWinningShape(faces.counts34, melds: melds, jokers: faces.filter(\.isJoker).count)
    }

    private func kinds(_ tiles: String, melds: Int = 0) -> [IndianGroup]? {
        let faces = TileFace.parse(tiles)
        return IndianScorer.reading(faces.counts34, need: 4 - melds, jokers: faces.filter(\.isJoker).count)?.map(\.kind)
    }

    @Test func aHandIsFourSetsAndAPair() {
        #expect(wins("123s 456p 789m CCC EE"))
        #expect(!wins("123s 456p 789m CCC ES"), "four sets without a pair are not a hand")
        #expect(!wins("123s 456p 789m CCC E"))
        #expect(wins("456p EE", melds: 3))
        #expect(RuleSet.indian.handSize == 13 && RuleSet.indian.standardMinimum == 0 && !RuleSet.indian.dealerRepeats)
    }

    @Test func aMixedChowIsARunWithOneTileFromEachSuit() {
        #expect(kinds("2s 3p 4m 111m 999p EEE WW")?.contains(.mixedChow) == true)
        #expect(wins("2s 3p 4m 111m 999p EEE WW"))
        // Two of the three from one suit is neither a chow nor a mixed chow.
        #expect(!wins("2s 3s 4m 111m 999p EEE WW"))
        // It does not run round from 9 to 1.
        #expect(!wins("8s 9p 1m 111m 999p EEE WW"))
    }

    @Test func aCrochetIsTheSameNumberInAllThreeSuits() {
        #expect(kinds("6s 6p 6m 111m 999p EEE WW")?.contains(.crochet) == true)
        #expect(!wins("6s 6p 7m 111m 999p EEE WW"))
        // Winds and dragons are never part of a run or a crochet.
        #expect(!wins("ESW 111m 999p 123s CC"))
        #expect(!wins("CFP 111m 999p 123s EE"))
    }

    @Test func aKnitPairNeedsACrochetInTheHand() {
        #expect(wins("6s 6p 6m 111m 999p EEE 7s 7p"))
        #expect(kinds("6s 6p 6m 111m 999p EEE 7s 7p")?.last == .knitPair, "the pair is read last")
        #expect(!wins("123s 111m 999p EEE 7s 7p"), "no crochet, so the knit pair is not a pair")
        // A mixed chow is not a crochet.
        #expect(!wins("2s 3p 4m 111m 999p EEE 7s 7p"))
        // The knit pair need not be the crochet's number, but may be.
        #expect(wins("6s 6p 6m 6s 6p 111m 999p EEE"))
        // The crochet may be the last set the hand needs.
        #expect(wins("6s 6p 6m 7s 7p", melds: 3))
    }

    @Test func aJokerStandsForOneTileInASetOfThree() {
        #expect(wins("12s J 456p 789m CCC EE"), "a chow")
        #expect(wins("1s J 3s 456p 789m CCC EE"), "the middle of a chow")
        #expect(wins("89s J 456p 789m CCC EE"), "the joker below an eight and a nine")
        #expect(wins("123s 456p 789m CC J EE"), "a pung")
        #expect(wins("2s 3p J 111m 999p EEE WW"), "a mixed chow")
        #expect(wins("2s J 4m 111m 999p EEE WW"), "the middle of a mixed chow")
        #expect(wins("6s 6p J 111m 999p EEE WW"), "a crochet")
        // One in each of several sets is fine.
        #expect(wins("12s J 45p J 78m J CC J EE"))
    }

    @Test func aJokerIsNeverInAPairAndNeverTwoToASet() {
        #expect(!wins("123s 456p 789m CCC E J"), "a pair takes no joker")
        #expect(!wins("123s 456p 789m C JJ EE"), "two jokers in one set")
        #expect(!wins("123s 456p 789m 6s J 9p EE"), "a joker cannot join two tiles that are not two thirds of a set")
        #expect(wins("123s 456p 789m 6s J 7p EE"), "but a 6 and a 7 of different suits are two thirds of a mixed chow")
        // A crochet made with a joker is still a crochet, so the pair may be knit.
        #expect(wins("6s 6p J 111m 999p EEE 7s 7p"))
        // But a joker cannot make the knit pair itself.
        #expect(!wins("6s 6p 6m 111m 222p EEE 7s J"))
    }

    @Test func aFinishedHandSaysWhatItWasMadeOf() throws {
        var w = ChineseWin(concealed: TileFace.parse("6s 6p 6m 2s 3p 4m 7s 7p"), melds: [ChineseMeld(.pung, .dragon(.red)), ChineseMeld(.chow, .suited(.dots, 1))],
                           winningTile: .suited(.dots, 7), selfDrawn: false)
        var score = try #require(IndianScorer.score(w))
        #expect(score.points == 1)
        #expect(score.lines.map(\.name) == ["Mahjong", "Crochet", "Mixed chow", "Chow", "Pung", "Knit pair"])
        #expect(score.lines.dropFirst().allSatisfy { $0.points == 0 })
        w = ChineseWin(concealed: TileFace.parse("111m 222m 333m 444m 55m"), winningTile: .suited(.characters, 5), selfDrawn: true)
        score = try #require(IndianScorer.score(w))
        #expect(score.lines.map(\.name) == ["Mahjong", "Chow ×3", "Pung", "Pair"] || score.lines.map(\.name) == ["Mahjong", "Pung ×4", "Pair"])
        #expect(IndianScorer.score(ChineseWin(concealed: TileFace.parse("111m 222m 333m 444m 58m"), winningTile: .suited(.characters, 5), selfDrawn: true)) == nil)
    }

    @Test func tilesAwayCountsSetsAcrossTheSuitsAndJokers() {
        func away(_ tiles: String, melds: Int = 0) -> Int {
            let faces = TileFace.parse(tiles)
            return IndianScorer.distance(faces.counts34, need: 4 - melds, jokers: faces.filter(\.isJoker).count)
        }
        #expect(away("123s 456p 789m CCC EE") == 0)
        #expect(away("123s 456p 789m CCC E") == 1)
        #expect(away("6s 6p 6m 111m 999p EEE 7s 7p") == 0)
        #expect(away("6s 6p 6m 111m 999p EEE 7s") == 1)
        // Two thirds of a crochet and of a mixed chow each need one tile.
        #expect(away("6s 6p 2s 3p 111m 999p WW") == 2)
        // A joker is that tile.
        #expect(away("6s 6p J 2s 3p J 111m 999p WW") == 0)
        #expect(away("6s 6p J 2s 3p 111m 999p WW") == 1)
        // But it is no use to a lone tile or to the pair.
        #expect(away("123s 456p 789m CCC E J") == 1)
        // Nine tiles that look like nothing are three mixed chows.
        #expect(away("147m 258p 369s ESWN") == 3)
        #expect(away("159m 37p ESWN CFP 9p") >= 5)
        // Whatever is one tile from complete has a tile that completes it, and the other way round.
        for hand in ["123s 456p 789m CCC E", "6s 6p 111m 999p EEE WW", "2s 4m 111m 999p EEE WW", "12s J 45p J 78m J CC J E", "6s 6p 6m 111m 999p EEE 7s"] {
            let faces = TileFace.parse(hand)
            var counts = faces.counts34
            let jokers = faces.filter(\.isJoker).count
            var completes = false
            for t in 0..<34 {
                counts[t] += 1
                if IndianScorer.isWinningShape(counts, melds: 0, jokers: jokers) { completes = true }
                counts[t] -= 1
            }
            #expect(completes && away(hand) == 1, "\(hand)")
        }
    }

    // MARK: Play

    /// Thirteen tiles that make nothing, and nothing with each other across the suits.
    private let idle = "19m 19p 19s ESWN CFP"

    /// `draws` in the order they are drawn; `back` in the order kongs are replaced.
    private func game(_ hands: [String], back: String = "", draws: String, dealer: Seat = 0, rules: [HouseRule] = []) -> Game {
        Game(rules: .indian, hands: hands.map(TileFace.parse), wall: TileFace.parse(back) + TileFace.parse(draws).reversed(),
             dealer: dealer, houseRules: rules)
    }

    private func tile(_ g: Game, _ seat: Seat, _ face: String) throws -> Tile {
        try #require(g.players[seat].hand.first { $0.face == TileFace.parse(face)[0] })
    }

    private func throwDrawn(_ g: inout Game, _ seat: Seat) throws {
        #expect(g.phase == .turn && g.current == seat)
        try g.apply(.discard(try #require(g.lastDrawnID)), by: seat)
    }

    private func pass(_ g: inout Game) throws {
        while g.phase == .claims, let seat = g.seatsToAct.first { try g.apply(.claim(.pass), by: seat) }
    }

    @Test func theFlowersAreJokersAndStayInTheHand() throws {
        let g = Game(rules: .indian, seed: 11)
        #expect(g.tileCount == 144)
        #expect(g.players.map(\.hand.count) == (0..<4).map { $0 == g.dealer ? 14 : 13 })
        #expect(g.players.allSatisfy { $0.flowers.isEmpty })
        let flower = Tile(id: 900, face: .flower(2)), season = Tile(id: 901, face: .season(3))
        #expect(g.isWild(flower) && g.isWild(season) && !g.isBonusTile(flower.face))
        #expect(!g.isWild(Tile(id: 902, face: .suited(.dots, 5))))
        // Somewhere in a few deals a joker is dealt, and it is still in the hand.
        #expect((1...8).contains { seed in Game(rules: .indian, seed: UInt64(seed)).players.contains { $0.hand.contains { $0.face.isFlower } } })
        #expect(!Game(rules: .chinese, seed: 1).isWild(flower))
    }

    @Test func withoutJokersTheFlowersAreLeftOut() {
        let g = Game(rules: .indian, seed: 11, houseRules: [.indianNoJokers])
        #expect(g.tileCount == 136)
        #expect(!(g.wall + g.players.flatMap(\.hand)).contains { $0.face.isFlower })
        #expect(HouseRule.indianNoJokers.rules == .indian)
    }

    @Test func theFirstMahjongWinsTheHandAndCountsOne() throws {
        // Seat 1 is fishing for the 5 of Dots, which completes a crochet.
        var g = game([idle, "5s 5m 111m 999p EEE 7s 7p", idle, idle], draws: "5p 2m")
        // Or for the 7 of Characters, which would make the sevens the crochet and the fives the pair.
        #expect(g.waitingFaces(for: 1).map(\.description) == ["7m", "5p"])
        try throwDrawn(&g, 0)
        #expect(g.claimOptions(for: 1) == [.win], "a discard may finish a crochet when it wins the hand")
        try g.apply(.claim(.win), by: 1)
        let r = try #require(g.result)
        #expect(r.winner == 1 && r.loser == 0)
        #expect(r.points == 1 && r.payments == [0, 1, 0, 0])
        #expect(r.headline == "Mahjong")
        #expect(r.lines.map(\.name) == ["Mahjong", "Crochet", "Pung ×3", "Knit pair"])
        // The concealed tiles, set by set and then the pair.
        let faces = try #require(r.arrangement).map { ids in ids.compactMap { id in g.players[1].hand.first { $0.id == id }?.face.description } }
        #expect(faces.count == 5 && faces.last == ["7p", "7s"])
        #expect(faces.contains(["5m", "5p", "5s"]))
        #expect(faces.flatMap { $0 }.count == 14 && faces.dropLast().allSatisfy { $0.count == 3 })
    }

    @Test func aMatchCountsHandsWonAndTheDealPassesEveryHand() throws {
        var match = Match(config: MatchConfig(rules: .indian, hands: 4), seed: 3)
        let first = match.game.dealer
        // Whoever deals draws the tile that finishes their hand.
        var hands = [idle, idle, idle, idle]
        hands[first] = "123s 456p 789m CCC E"
        match.game = game(hands, draws: "E", dealer: first)
        try match.game.apply(.declareWin, by: first)
        match.recordResult()
        #expect(match.scores == (0..<4).map { $0 == first ? 1 : 0 })
        #expect(match.standings.first == first)
        match.startNextHand()
        #expect(match.game.dealer == (first + 1) % 4)
        #expect(match.game.rules == .indian && match.game.phase == .turn)
    }

    @Test func aMixedChowOrCrochetCannotBeClaimedOnlyDrawn() throws {
        // Seat 1 holds two thirds of a crochet and of a mixed chow with the 5 of Dots.
        var g = game(["5p " + idle.dropLast(1), "5s 5m 4s 6m 19m 19p 19s ESW", idle, idle], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        // Nobody can do anything with it, so the next player has simply drawn.
        #expect(g.phase == .turn && g.current == 1)
        #expect(g.players[1].melds.isEmpty)
    }

    @Test func aChowComesOnlyFromThePlayerBeforeAndAPungFromAnyone() throws {
        var g = game(["5p " + idle.dropLast(1), "4p 6p 19m 19p 19s ESWN C", "55p 19m 19p 19s ESWN C", idle], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        #expect(g.claimOptions(for: 1).count == 1)
        #expect(g.claimOptions(for: 2) == [.pung])
        #expect(g.claimOptions(for: 3).isEmpty)
        try g.apply(.claim(g.claimOptions(for: 1)[0]), by: 1)
        try g.apply(.claim(.pung), by: 2)
        // The pung outranks the chow.
        #expect(g.current == 2 && g.players[2].melds.map(\.kind) == [.pung] && g.players[1].melds.isEmpty)
    }

    @Test func aJokerHelpsClaimAPungOrAChowButNotAKong() throws {
        // A pung with one real tile and a joker; the kong needs three real ones.
        var g = game(["5p " + idle.dropLast(1), idle, "5p 1h 2h 19m 19p 19s ESWN", "555p 3h 19m 19p 19s ESW"], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        #expect(g.claimOptions(for: 2) == [.pung])
        #expect(g.claimOptions(for: 3) == [.pung, .kong])
        try g.apply(.claim(.pung), by: 2)
        try g.apply(.claim(.pass), by: 3)
        let pung = try #require(g.players[2].melds.first)
        #expect(pung.kind == .pung && pung.tiles.filter(g.isWild).count == 1, "one joker to a set")
        #expect(g.players[2].hand.filter(g.isWild).count == 1)

        // Two jokers and no real tile make no pung.
        g = game(["5p " + idle.dropLast(1), idle, "1h 2h 19m 19p 19s ESWN C", idle], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        #expect(g.phase == .turn && g.current == 1)

        // A chow with a joker for the missing tile, from the player before only.
        g = game(["5p " + idle.dropLast(1), "7p 1h 19m 19p 19s ESWN C", idle, "6p 2h 19m 19p 19s ESWN C"], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        #expect(g.claimOptions(for: 3).isEmpty)
        let chows = g.claimOptions(for: 1)
        #expect(chows.count == 1)
        try g.apply(.claim(chows[0]), by: 1)
        let chow = try #require(g.players[1].melds.first)
        #expect(chow.kind == .chow && chow.face == .suited(.dots, 5))
        #expect(chow.tiles.map { g.isWild($0) ? "J" : $0.face.description } == ["5p", "J", "7p"], "the joker sits where the 6 would")
    }

    @Test func aDiscardedJokerIsDead() throws {
        // Seat 1 would win on anything that pairs East; a joker is not that, and cannot be taken.
        var g = game(["1h " + idle.dropLast(1), "123s 456p 789m CCC E", idle, idle], draws: "2m 3m")
        try g.apply(.discard(try tile(g, 0, "1h").id), by: 0)
        #expect(g.phase == .turn && g.current == 1, "nobody was asked about the joker")
        #expect(g.players[0].discards.map(\.face) == [.flower(1)])
    }

    @Test func aKongIsFourRealTilesAndIsReplacedFromTheBackOfTheWall() throws {
        var g = game(["5555p 1h 19m 19s ESWN", idle, idle, idle], back: "7s", draws: "2m 3m")
        #expect(g.turnOptions(for: 0)?.concealedKongs == [.suited(.dots, 5)])
        try g.apply(.concealedKong(.suited(.dots, 5)), by: 0)
        #expect(g.players[0].melds.first?.kind == .kong && g.players[0].hand.count == 11)
        #expect(g.players[0].hand.contains { $0.face == .suited(.bamboo, 7) }, "the replacement comes from the back")

        // Three and a joker are not a kong to declare.
        g = game(["555p 1h 2h 19m 19s ESWN", idle, idle, idle], draws: "2m 3m")
        #expect(g.turnOptions(for: 0)?.concealedKongs.isEmpty == true)
    }

    @Test func aPungWithAJokerInItCannotGrowIntoAKong() throws {
        var g = game(["5p " + idle.dropLast(1), "5p 1h 19m 19p 19s ESWN C", idle, idle], draws: "2m 5p 3m 4m 5p")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(try tile(g, 1, "C").id), by: 1)
        try pass(&g)
        try throwDrawn(&g, 2); try pass(&g)
        try throwDrawn(&g, 3); try pass(&g)
        try throwDrawn(&g, 0); try pass(&g)
        // Seat 1 draws a real 5 of Dots: it could take the joker's place, but it cannot be added.
        #expect(g.current == 1 && g.players[1].hand.contains { $0.face == .suited(.dots, 5) })
        #expect(g.turnOptions(for: 1)?.addKongs.isEmpty == true)
    }

    @Test func aPlayerOneTileFromGoingOutIsMarkedAsFishing() throws {
        var g = game(["123s 456p 789m CCC E", idle, idle, idle], draws: "9p 2m 3m 4m 6m")
        #expect(g.calling == [false, false, false, false])
        let events = try g.apply(.discard(try tile(g, 0, "9p").id), by: 0)
        #expect(events.contains(.calling(0, true)))
        #expect(g.calling == [true, false, false, false])
        // Throwing a tile the hand needed ends it.
        try pass(&g)
        for seat in 1...3 { try throwDrawn(&g, seat); try pass(&g) }
        try g.apply(.discard(try tile(g, 0, "C").id), by: 0)
        #expect(g.calling?[0] == false)
    }

    @Test func aHandCanGoOutOnItsFirstDraw() throws {
        // The game marks fishing for the player, so the rule that you must be fishing first never stops a win.
        var g = game(["123s 456p 789m CCC E", idle, idle, idle], draws: "E")
        #expect(g.turnOptions(for: 0)?.canWin == true)
        try g.apply(.declareWin, by: 0)
        #expect(g.result?.winner == 0 && g.result?.selfDrawn == true && g.result?.payments == [1, 0, 0, 0])
    }

    @Test func aJokerCanBeTakenBackFromTheTableAndPutStraightDownAgain() throws {
        // Seat 1 pungs the 5 of Dots with a joker. Seat 2 then draws the real 5 of Dots, and
        // holds two 8s of Bamboo to put down with the joker.
        var g = game(["5p " + idle.dropLast(1), "5p 1h 19m 19p 19s ESWN C", "88s 3m 19m 19p 19s ESWN", idle], draws: "2m 5p")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(try tile(g, 1, "C").id), by: 1)
        try pass(&g)
        #expect(g.current == 2)
        let options = try #require(g.turnOptions(for: 2)?.jokerExchanges)
        // The 8s as a pung, the 8 and 9 of Bamboo as a chow, or the 1 and 3 of Characters as one.
        #expect(options.count == 3)
        #expect(options.allSatisfy { $0.owner == 1 && $0.meldIndex == 0 && $0.with.count == 2 })
        let x = try #require(options.first { o in o.with.allSatisfy { id in g.players[2].hand.contains { $0.id == id && $0.face == .suited(.bamboo, 8) } } })
        let events = try g.apply(.recoverJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex, with: x.with), by: 2)
        #expect(events == [.jokerExchanged(2)])
        // The pung on the table is now three real tiles, and the joker is in a new pung of 8s.
        #expect(g.players[1].melds[0].tiles.allSatisfy { $0.face == .suited(.dots, 5) })
        let mine = try #require(g.players[2].melds.first)
        #expect(mine.kind == .pung && mine.face == .suited(.bamboo, 8) && mine.tiles.filter(g.isWild).count == 1)
        #expect(g.players[2].hand.count == 11 && g.phase == .turn && g.current == 2)
        #expect(g.tileCount == 4 * 13 + 2)
        // It cannot be taken merely to hold: without two tiles to set down, there is no option.
        var h = game(["5p " + idle.dropLast(1), "5p 1h 19m 19p 19s ESWN C", idle, idle], draws: "2m 5p")
        try h.apply(.discard(try tile(h, 0, "5p").id), by: 0)
        try h.apply(.claim(.pung), by: 1)
        try h.apply(.discard(try tile(h, 1, "C").id), by: 1)
        try pass(&h)
        #expect(h.current == 2 && h.turnOptions(for: 2)?.jokerExchanges.isEmpty == true)
    }

    @Test func takingAJokerBackCanFinishTheHand() throws {
        // Seat 2 needs one more set and holds 7 and 8 of Bamboo: the joker makes them a chow.
        var g = game(["5p " + idle.dropLast(1), "5p 1h 19m 19p 19s ESWN C", "78s 123m 456m 777p WW", idle], draws: "2m 5p")
        try g.apply(.discard(try tile(g, 0, "5p").id), by: 0)
        try g.apply(.claim(.pung), by: 1)
        try g.apply(.discard(try tile(g, 1, "C").id), by: 1)
        try pass(&g)
        #expect(g.turnOptions(for: 2)?.canWin == false)
        let x = try #require(g.turnOptions(for: 2)?.jokerExchanges.first { o in
            o.with.allSatisfy { id in g.players[2].hand.contains { $0.id == id && $0.face.suit == .bamboo } }
        })
        try g.apply(.recoverJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex, with: x.with), by: 2)
        let chow = try #require(g.players[2].melds.first)
        #expect(chow.kind == .chow && chow.tiles.map { g.isWild($0) ? "J" : $0.face.description } == ["7s", "8s", "J"])
        #expect(g.turnOptions(for: 2)?.canWin == true)
        try g.apply(.declareWin, by: 2)
        #expect(g.result?.winner == 2 && g.result?.points == 1)
    }

    @Test func aDrawnHandScoresNothingAndTheDealPasses() throws {
        var g = game([idle, idle, idle, idle], draws: "2m")
        try throwDrawn(&g, 0)
        let r = try #require(g.result)
        #expect(r.winner == nil && r.payments == [0, 0, 0, 0] && r.dealerKeeps == nil)
    }

    // MARK: Computer players

    @Test(arguments: [[HouseRule](), [.indianNoJokers]])
    func theComputerPlayersFinishHandsLegally(options: [HouseRule]) throws {
        var wins = 0
        var slowest = 0.0
        for seed in 1...12 {
            var g = Game(rules: .indian, dealer: seed % 4, seed: UInt64(seed), houseRules: options)
            let total = g.tileCount
            var rng = SeededRNG(seed: UInt64(seed))
            var steps = 0
            while g.phase != .finished {
                steps += 1
                #expect(steps < 2000)
                guard steps < 2000, let seat = g.seatsToAct.first else { break }
                let level: BotLevel = [.expert, .intermediate, .beginner, .expert][seat]
                let start = Date()
                let action = Bot(level: level).decide(g, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(start))
                try g.apply(action, by: seat)
                #expect(g.tileCount == total)
                // No set on the table ever holds two jokers, and a kong holds none.
                for m in g.players.flatMap(\.melds) {
                    #expect(m.tiles.filter(g.isWild).count <= (m.kind == .kong ? 0 : 1))
                }
            }
            if let r = g.result, let winner = r.winner {
                wins += 1
                #expect(r.payments[winner] == 1 && r.payments.reduce(0, +) == 1)
                let p = g.players[winner]
                let counts = p.hand.filter { !g.isWild($0) }.map(\.face).counts34
                #expect(IndianScorer.isWinningShape(counts, melds: p.melds.count, jokers: p.hand.filter(g.isWild).count))
            }
        }
        #expect(wins >= 8, "most hands should be won before the wall runs out; \(wins) of 12 were")
        #expect(slowest < 2, "a computer player took \(slowest) seconds over one decision")
    }
}
