import Foundation
import Testing
@testable import MahjongCore

/// The count of a hand that did not go out: its finished sets and its bonus tiles.
@Suite struct HeldScoreTests {
    private func hand(_ concealed: String, melds: [ChineseMeld] = [], flowers: String = "", seat: Wind = .east, round: Wind = .east,
                      sets: Int = 4) -> HeldHand {
        HeldHand(concealed: TileFace.parse(concealed), melds: melds, seatWind: seat, prevalentWind: round,
                 flowerTiles: TileFace.parse(flowers), setsInHand: sets)
    }

    private func pung(_ face: String, kong: Bool = false, concealed: Bool = false) -> ChineseMeld {
        ChineseMeld(kong ? .kong : .pung, TileFace.parse(face)[0], concealed: concealed)
    }

    private func chow(_ face: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(face)[0]) }

    private func named(_ score: HandScore) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: score.lines.map { ($0.name, $0.points) })
    }

    // MARK: Chinese Official

    @Test func aPungOfTerminalsOnTheTableAndTwoFlowersCountThree() {
        let score = HeldScorer.chinese(hand("2m 4m 7m 3p 5p 8p 2s 6s E S", melds: [pung("1p")], flowers: "13h", seat: .south))
        #expect(named(score) == ["Pung of Terminals or Honors": 1, "Flower Tiles ×2": 2])
        #expect(score.points == 1)
        #expect(score.total == 3)
    }

    @Test func aHandWithNothingFinishedCountsNothing() {
        // One suit and honors, and not one finished set: a half flush needs the whole hand.
        let score = HeldScorer.chinese(hand("1m 2m 4m 5m 7m 8m E S W N C F P"))
        #expect(score.lines.isEmpty)
        #expect(score.total == 0)
        #expect(score.reading == [])
    }

    @Test func aSetFinishedInTheHandCountsAsOneOnTheTableDoes() {
        let score = HeldScorer.chinese(hand("CCC 2m 4m 7m 3p 5p 8p 2s 6s E S", seat: .south))
        #expect(named(score) == ["Dragon Pung": 2])
        #expect(score.reading?.map(\.kind) == [.pung])
        #expect(score.reading?.first?.melded == false)
    }

    @Test func twoFinishedSetsThatGoTogetherCount() {
        // The same chow in two suits: one on the table, one in the hand.
        let score = HeldScorer.chinese(hand("345p 1m 9m 2s 6s 8s E S", melds: [chow("3m")], seat: .south))
        #expect(named(score) == ["Mixed Double Chow": 1])
    }

    @Test func nothingCountsThatNeedsThePairOrTheWholeHand() {
        // Four pungs and a single tile: no All Pungs. Two dragon pungs with the third dragon
        // paired would be Little Three Dragons in a finished hand; here they are two pungs.
        let score = HeldScorer.chinese(hand("CCC PP 5s", melds: [pung("F"), pung("2m"), pung("8p")], seat: .south, round: .west))
        let lines = named(score)
        #expect(lines["Two Dragon Pungs"] == 6)
        #expect(lines["All Pungs"] == nil)
        #expect(lines["Little Three Dragons"] == nil)
        #expect(lines["All Types"] == nil && lines["Half Flush"] == nil && lines["One Voided Suit"] == nil)
        #expect(lines["Self-Drawn"] == nil && lines["Concealed Hand"] == nil && lines["Single Wait"] == nil)
    }

    @Test func tilesThatReadTwoWaysAreReadTheWayThatCountsForMost() {
        // 111222333 of characters: three pungs, or the same chow three times.
        let score = HeldScorer.chinese(hand("111222333m 5p 7s E S", seat: .south, round: .west))
        let asPungs = ChineseScorer.total([.pureShiftedPungs: 1, .threeConcealedPungs: 1, .pungOfTerminalsOrHonors: 1])
        #expect(score.points >= asPungs)
        #expect(score.reading?.count == 3)
        // The reading shown is the one counted.
        #expect(Set(score.reading?.map(\.kind) ?? []) == [.pung])
    }

    @Test func amongReadingsThatCountTheSameTheOneWithMoreSetsIsShown() {
        // No chow here scores anything, but the two that are finished are still set out.
        let score = HeldScorer.chinese(hand("234m 678p 1s 5s 9s E S W N"))
        #expect(score.lines.isEmpty)
        #expect(score.reading?.map(\.kind) == [.chow, .chow])
    }

    @Test func aKongOnTheTableAndTheWindsCountByWhoseTheyAre() {
        let melds = [pung("9s", kong: true, concealed: true), pung("S"), pung("W")]
        let score = HeldScorer.chinese(hand("2m 4m 7m 3p", melds: melds, seat: .south, round: .east))
        // South is the seat's own wind; West is neither the seat's nor the round's.
        #expect(named(score) == ["Concealed Kong": 2, "Seat Wind": 2, "Pung of Terminals or Honors ×2": 2])
    }

    // MARK: Hong Kong

    @Test func hongKongCountsDragonsWindsAndTheSeatsOwnFlower() {
        let score = HeldScorer.hongKong(hand("2m 4m 7m 3p 5p 8p 2s EEE", melds: [pung("C")], flowers: "2h 7h", seat: .south, round: .east))
        // Flower 2 is South's; season 7 is West's. East is the round's wind.
        #expect(named(score) == ["Red Dragon": 1, "Prevailing Wind": 1, "Flower of Own Wind": 1])
        #expect(score.total == 3)
    }

    @Test func hongKongGivesNothingForHavingNoFlowersOrForNotHavingClaimed() {
        let score = HeldScorer.hongKong(hand("123m 456m 789m 2p 4p 6p 8p"))
        #expect(score.lines.isEmpty)
        #expect(score.reading?.count == 3)
    }

    @Test func hongKongStopsAtTheLimit() {
        let melds = [pung("C"), pung("F"), pung("P")]
        let score = HeldScorer.hongKong(hand("2m 4m 7m 3p", melds: melds, flowers: "1234h", seat: .east))
        // Great Dragons 8, three dragons 3, all flowers 2: thirteen, counted as ten.
        #expect(score.total == HongKongScorer.limit)
        #expect(score.lines.last?.name == "Limit")
        #expect(score.lines.reduce(0) { $0 + $1.points } == score.total)
    }

    // MARK: Taiwanese

    @Test func taiwaneseCountsConcealedPungsDragonsAndOwnFlowers() {
        let score = HeldScorer.taiwanese(hand("222m 555p 888s FFF 1m 9m 3s E", flowers: "3h 7h 1h", seat: .west, round: .east, sets: 5))
        #expect(named(score) == ["Four Concealed Triplets": 5, "Dragon": 1, "Own Flower ×2": 2])
        #expect(score.total == 8)
    }

    @Test func taiwaneseDoesNotCountTheDealerOrAnAllPungsHand() {
        let melds = [pung("2m"), pung("5p"), pung("8s"), pung("3m"), pung("7p")]
        let score = HeldScorer.taiwanese(hand("E", melds: melds, seat: .east, round: .east, sets: 5))
        #expect(score.lines.isEmpty)
    }

    // MARK: Singaporean

    @Test func singaporeanCountsBonusTilesAndScoringPungs() {
        let score = HeldScorer.singaporean(hand("2m 4m 7m 3p 5p 8p 2s NNN", melds: [pung("P")], flowers: "1a 3a 4h 8h 1h", seat: .north, round: .north))
        // Seven in all, counted as five.
        #expect(named(score) == ["Animal ×2": 2, "Own Flower ×2": 2, "Dragon": 1, "Prevailing Wind": 1, "Seat Wind": 1, "Limit": -2])
        #expect(score.total == SingaporeScorer.limit)
        #expect(score.lines.last?.name == "Limit")
    }

    // MARK: Readings

    @Test func everyWayOfTakingSetsIsListedOnceAndFitsTheTiles() {
        var rng = SeededRNG(seed: 7)
        for _ in 0..<200 {
            var pool = (0..<34).flatMap { [Int](repeating: $0, count: 4) }
            pool.shuffle(using: &rng)
            var counts = [Int](repeating: 0, count: 34)
            for t in pool.prefix(13) { counts[t] += 1 }
            // Crowd one suit now and then, so that there are sets to find.
            if Bool.random(using: &rng) { counts = Array(counts[0..<9]) + [Int](repeating: 0, count: 25); counts[3] = min(4, counts[3] + 2) }
            let all = HeldScorer.selections(counts, limit: 4)
            #expect(all.first?.isEmpty == true)
            var seen = Set<[Int]>()
            for sets in all {
                #expect(sets.count <= 4)
                var left = counts
                for s in sets {
                    for t in s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face, s.face, s.face] { left[t] -= 1 }
                    if s.chow { #expect(s.face < 27 && s.face % 9 <= 6) }
                }
                #expect(left.allSatisfy { $0 >= 0 })
                #expect(seen.insert(sets.map { $0.face * 2 + ($0.chow ? 1 : 0) }.sorted()).inserted)
            }
        }
        // 111222333 of one suit: nothing, one to three pungs, one to three chows, and the mixes.
        var nine = [Int](repeating: 0, count: 34)
        for t in 0..<3 { nine[t] = 3 }
        let ways = HeldScorer.selections(nine, limit: 4)
        #expect(ways.contains { $0.count == 3 && $0.allSatisfy { !$0.chow } })
        #expect(ways.contains { $0.count == 3 && $0.allSatisfy(\.chow) })
        #expect(ways.contains { $0.count == 3 && $0.filter(\.chow).count == 2 } == false)
    }

    // MARK: Riichi

    @Test func riichiCountsValuePungsADeclaredRiichiAndDoraInFinishedSets() {
        // A pung of red dragons on the table, 4-5-6 dots in the hand with the 5 a dora, and
        // a 9 of characters that is a dora too but belongs to no set.
        var h = hand("456p 9m 2s 4s 7s E S W", melds: [pung("C")], seat: .south)
        h.dora = TileFace.parse("5p 9m")
        var score = HeldScorer.riichi(h)
        #expect(named(score) == ["Red Dragon": 1, "Dora": 1])
        #expect(score.points == 1 && score.total == 2)
        // The hand is open, so no riichi; a concealed one that declared it counts the riichi.
        h = hand("111m 456p 2s 4s 7s 9s E S W", seat: .south)
        h.riichi = 1
        score = HeldScorer.riichi(h)
        #expect(named(score) == ["Riichi": 1])
        h.riichi = 2
        #expect(named(HeldScorer.riichi(h)) == ["Double Riichi": 2])
    }

    @Test func riichiCountsTheSeatAndRoundWindSeparately() {
        let score = HeldScorer.riichi(hand("EEE 2m 5m 8m 2p 5p 8p 2s 5s 8s N", seat: .east, round: .east))
        #expect(named(score) == ["Seat Wind": 1, "Round Wind": 1])
    }

    @Test func riichiPatternsOfSeveralSetsCountMoreInAConcealedHand() {
        // 1-2-3, 4-5-6 and 7-8-9 of characters: a straight, two han concealed and one open.
        #expect(named(HeldScorer.riichi(hand("123456789m 2p 5p 8p N"))) == ["Straight": 2])
        #expect(named(HeldScorer.riichi(hand("456789m 2p 5p 8p N", melds: [chow("1m")]))) == ["Straight": 1])
        // Twin chows need a concealed hand.
        #expect(named(HeldScorer.riichi(hand("223344m 2p 5p 8p 2s 5s 8s N"))) == ["Twin Chows": 1])
        #expect(named(HeldScorer.riichi(hand("223344m 2p 5p 8p", melds: [pung("9s")]))).isEmpty)
        // Three concealed pungs.
        #expect(named(HeldScorer.riichi(hand("111m 444p 777s 2m 5m 8m N"))) == ["Three Concealed Pungs": 2])
    }

    @Test func aRiichiYakumanMadeOfSetsStandsAlone() {
        var h = hand("PPP 2m 5m 8m N", melds: [pung("C"), pung("F")])
        h.dora = TileFace.parse("C")
        let score = HeldScorer.riichi(h)
        #expect(named(score) == ["Big Three Dragons": 13])
        #expect(score.total == 13 && score.yakuman == 1)
    }

    @Test func aRedFiveCountsOnlyInAFinishedSet() {
        var h = hand("456p 5m 2s 4s 7s 9s E S W N C")
        h.redInHand = TileFace.parse("5p 5m")
        #expect(named(HeldScorer.riichi(h)) == ["Dora": 1])
        h = hand("5m 2s 4s 7s 9s E S W N C", melds: [chow("4p")])
        h.redMelded = 1
        #expect(named(HeldScorer.riichi(h)) == ["Dora": 1])
    }

    // MARK: Sichuan and Filipino

    @Test func sichuanCountsARootForFourOfATileInFinishedSets() {
        #expect(named(HeldScorer.sichuan(hand("2m 5m 8m 2p 5p 8p 9p 9s 4s 7s", melds: [pung("1m", kong: true)]))) == ["Root": 1])
        // A pung and the fourth tile in a finished chow.
        #expect(named(HeldScorer.sichuan(hand("333m 345m 8m 2p 5p 8p 9p 9s 4s"))) == ["Root": 1])
        // Four of a tile with the fourth loose is not in finished sets.
        let none = HeldScorer.sichuan(hand("3333m 7m 8m 2p 5p 8p 9p 9s 4s 1s"))
        #expect(none.lines.isEmpty && none.total == 0)
    }

    @Test func filipinoCountsAPureStraight() {
        let score = HeldScorer.filipino(hand("456789m 2p 5p 8p 2s 5s 8s 9s", melds: [chow("1m")], sets: 5))
        #expect(named(score) == ["Pure Straight": 2])
        #expect(score.total == 2)
        let none = HeldScorer.filipino(hand("123m 456p 789s 2p 5p 8p 2s 5s 8s 9s", melds: [pung("9m")], sets: 5))
        #expect(none.lines.isEmpty)
    }

    // MARK: How near a hand was

    @Test(arguments: RuleSet.allCases)
    func everyHandThatDidNotGoOutSaysHowNearItWas(_ rules: RuleSet) throws {
        var seen = 0
        try play(rules, seeds: 1...2, hands: 6) { game, result in
            for sheet in try #require(result.sheets) {
                guard !sheet.won else {
                    #expect(sheet.away == nil && sheet.nearest == nil)
                    continue
                }
                let near = Coach.closest(game, seat: sheet.seat)
                #expect(sheet.away == near?.away, "\(rules) seat \(sheet.seat)")
                #expect(sheet.nearest == near?.nearest)
                guard let away = sheet.away, let nearest = sheet.nearest else { continue }
                seen += 1
                #expect(away >= 0)
                #expect(!nearest.isEmpty && nearest.count <= 3)
                // Nothing named is nearer than the nearest hand of any kind.
                #expect(nearest.allSatisfy { $0.away >= away })
                #expect(Set(nearest.map(\.name)).count == nearest.count || rules == .american)
                // A hand shown as waiting is one tile away, and the other way about.
                if rules.isClassic && rules != .australian && !sheet.waiting.isEmpty { #expect(away <= 1) }
                if rules == .american { #expect(nearest.allSatisfy { $0.card != nil }) }
            }
        }
        #expect(seen > 0)
    }

    @Test func aWaitingHandIsOneTileAway() throws {
        let filler = TileFace.parse("147m 258p 369p ESWN")
        // Seat 1 waits on the 5 of bamboo; seat 0 goes out on its own first tile... no: seat 3
        // throws a tile that completes seat 0's hand, and seat 1 is left one tile short.
        let g0 = Game(rules: .chinese, hands: [TileFace.parse("123m 456m 789m 111p C"), TileFace.parse("123m 456m 789m 222p 5s"), filler,
                                             TileFace.parse("C 147m 258p 369p ESW")],
                      wall: TileFace.parse("9s 9s 9s 9s 8s 8s 8s 8s"), dealer: 3)
        var g = g0
        g.minimumPoints = 0
        let red = try #require(g.players[3].hand.first { $0.face == TileFace.parse("C")[0] })
        try g.apply(.discard(red.id), by: 3)
        try g.apply(.claim(.win), by: 0)
        let sheets = try #require(g.result?.sheets)
        #expect(sheets[0].won && sheets[0].away == nil)
        #expect(sheets[1].away == 1)
        #expect(sheets[1].waiting == TileFace.parse("5s"))
        #expect(sheets[1].nearest?.first?.away == 1)
        #expect((sheets[2].away ?? 0) > 1)
    }

    // MARK: In a game

    /// Plays whole matches with the computer players and hands each finished hand to `look`.
    private func play(_ rules: RuleSet, seeds: ClosedRange<UInt64>, hands: Int = 8, look: (Game, HandResult) throws -> Void) throws {
        for seed in seeds {
            var match = Match(config: MatchConfig(rules: rules, hands: hands), seed: seed)
            var rng = SeededRNG(seed: seed)
            for _ in 0..<hands {
                var steps = 0
                while match.game.phase != .finished {
                    let seat = try #require(match.game.seatsToAct.first)
                    _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
                    steps += 1
                    try #require(steps < 5000, "a hand that never ends")
                }
                try look(match.game, try #require(match.game.result))
                match.recordResult()
                match.startNextHand()
            }
        }
    }

    @Test(arguments: RuleSet.allCases)
    func everyHandThatDidNotGoOutIsCountedWhereTheRulesAllow(_ rules: RuleSet) throws {
        var counted = 0, scoring = 0
        try play(rules, seeds: 1...3) { game, result in
            for sheet in try #require(result.sheets) {
                guard RuleSet.countsHeld.contains(rules), !sheet.won else {
                    #expect(sheet.held == nil && sheet.heldValue == nil, "\(rules) seat \(sheet.seat)")
                    continue
                }
                let held = try #require(sheet.held, "\(rules) seat \(sheet.seat)")
                let value = try #require(sheet.heldValue)
                counted += 1
                if value > 0 { scoring += 1 }
                // The lines add up to the count, and it is kept apart from a real score.
                #expect(held.reduce(0) { $0 + $1.points } == value)
                #expect(value >= 0)
                #expect(sheet.lines.isEmpty && sheet.value == nil)
                // It is the count the game gives for the hand as it stands.
                let again = try #require(game.heldScore(for: sheet.seat))
                #expect(again.lines == held && again.total == value)
                // A set counted in the hand is set out as a set; nothing is called a pair.
                #expect(sheet.groups.allSatisfy { $0.kind != .pair })
                #expect(sheet.groups.filter { $0.kind == .loose }.count <= 1)
            }
        }
        if RuleSet.countsHeld.contains(rules) {
            #expect(counted > 0)
            // Sichuan counts only a root and Filipino only a pure straight, which are rare.
            if rules != .sichuan && rules != .filipino {
                #expect(scoring > 0, "\(rules): some unfinished hand in three matches should hold something that counts")
            }
        } else {
            #expect(counted == 0)
        }
    }

    @Test func aHandKeptBeforeTheCountWasAddedStillReads() throws {
        var sheet = HandSheet(seat: 1, wind: .south, groups: [], flowers: [], won: false)
        sheet.held = [ScoreLine(name: "Dragon Pung", detail: "箭刻", points: 2)]
        sheet.heldValue = 2
        let data = try JSONEncoder().encode(sheet)
        #expect(try JSONDecoder().decode(HandSheet.self, from: data) == sheet)
        // The same sheet as an earlier version of the app wrote it.
        var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old["held"] = nil
        old["heldValue"] = nil
        let read = try JSONDecoder().decode(HandSheet.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(read.held == nil && read.heldValue == nil)
        #expect(read.seat == 1)
    }
}
