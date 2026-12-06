import Foundation
import Testing
@testable import MahjongCore

/// Scoring a Vietnamese hand. The values are those of Bridget Young, "How to Play Vietnamese
/// Mahjong" (Revised and Expanded Edition): its scoring references and its payment table.
@Suite struct VietnameseScorerTests {
    private func faces(_ text: String) -> [TileFace] { TileFace.parse(text) }

    /// Scores a hand. `concealed` includes the winning tile, and any jokers held.
    private func score(_ concealed: String, melds: [ChineseMeld] = [], on winning: String, selfDrawn: Bool = false,
                       seat: Wind = .east, round: Wind = .east, flowers: String = "",
                       _ configure: (inout ChineseWin, inout VietnameseHand) -> Void = { _, _ in }) -> HandScore? {
        var w = ChineseWin(concealed: faces(concealed), melds: melds, winningTile: faces(winning)[0], selfDrawn: selfDrawn,
                           seatWind: seat, prevalentWind: round)
        let bonus = faces(flowers)
        w.flowerTiles = bonus.filter(\.isFlower)
        var v = VietnameseHand()
        v.bigFlowers = bonus.filter(\.isBigFlower).map { _ in 0 }
        v.held = w.concealed.filter(\.isLimitedJoker).map { JokerTile($0) }
        configure(&w, &v)
        w.flowers = bonus.count + v.aside.count
        w.vietnamese = v
        return VietnameseScorer.score(w)
    }

    private func names(_ score: HandScore?) -> [String] { score?.lines.map(\.name) ?? [] }

    // MARK: Payments

    @Test func paymentsFollowTheBooksTable() {
        // Phán, single payment, double payment: rows of the full payment table.
        let rows: [(Int, Int, Int)] = [
            (0, 1, 1), (1, 1, 2), (2, 2, 4), (3, 4, 8), (4, 8, 16), (5, 16, 32), (6, 32, 64), (7, 38, 70), (11, 62, 94),
            (12, 64, 128), (17, 94, 158), (18, 96, 192), (24, 128, 256), (29, 158, 286), (48, 256, 512), (108, 576, 1152),
        ]
        for (phan, single, double) in rows {
            let pay = VietnameseScorer.payment(phan)
            #expect(pay.single == single && pay.double == double, "\(phan) phán")
        }
        // On a discard one player pays double; drawn, all three do.
        let mun = VietnameseScorer.payment(6)
        #expect(mun.double + 2 * mun.single == 128)
        #expect(3 * mun.double == 192)
    }

    @Test func theExtrasAreAddedAfterTheDoubling() {
        var setup = VietnameseSetup()
        setup.extraPhan = 2
        #expect(VietnameseScorer.payment(8, setup: setup).single == 32 + 4)
        #expect(VietnameseScorer.payment(8, setup: setup).double == 64 + 4)
        setup.munBonus = 10
        #expect(VietnameseScorer.payment(13, setup: setup).single == 64 + 2 + 20)
        setup.quadBonus = 5
        #expect(VietnameseScorer.payment(2, quads: 2, setup: setup).double == 4 + 10)
        #expect(VietnameseScorer.payment(0, quads: 1, setup: setup).single == 1 + 5)
    }

    @Test func amountsAreWrittenInMunAndPhan() {
        #expect(VietnameseScorer.amount(0) == "0 phán")
        #expect(VietnameseScorer.amount(5) == "5 phán")
        #expect(VietnameseScorer.amount(6) == "1 mủn")
        #expect(VietnameseScorer.amount(15) == "2 mủn 3 phán")
        #expect(RuleSet.vietnamese.amount(13) == "2 mủn 1 phán")
    }

    // MARK: Jokers in the hand

    @Test func eachJokerStandsOnlyForItsOwnKindOfTile() {
        func complete(_ text: String) -> Bool {
            let all = faces(text)
            return VietnameseScorer.isWinningShape(all.counts34, melds: 0, wild: all.compactMap(\.limitedJoker))
        }
        // A Dot Joker finishes a run of dots, and a pair of dots.
        #expect(complete("123m 456m 789m 12p 2j EE"))
        #expect(complete("123m 456m 789m 123p 9p 2j"))
        // It cannot finish a run of bamboo, or a pung of winds.
        #expect(!complete("123m 456m 789m 12s 2j EE"))
        #expect(!complete("123m 456m 789m 123p EE 2j W"))
        // The Wind and Dragon Jokers stand for winds and dragons only; the Honor Joker for both.
        #expect(complete("123m 456m 789m 99p EE 6j"))
        #expect(!complete("123m 456m 789m 99p CC 6j"))
        #expect(complete("123m 456m 789m 99p CC 7j"))
        #expect(complete("123m 456m 789m 99p CC 9j") && complete("123m 456m 789m 99p EE 9j"))
        // The Number Joker stands for any suit tile but no wind or dragon; the Anything Joker for all.
        #expect(complete("123m 456m 789m 12s 8j EE") && !complete("123m 456m 789m 123s E 8j W"))
        #expect(complete("123m 456m 789m 123s E 1j") && complete("123m 456m 78m 1j 99p EEE"))
        // Any number of jokers may make up a set or the pair.
        #expect(complete("123m 456m 789m 99p E 1j 9j"))
        #expect(complete("123m 456m 789m 99p 1j 8j 2j"))
        #expect(complete("123m 456m 789m 111p 1j 9j"))
        // The Big Flower stands for nothing.
        #expect(!complete("123m 456m 789m 12p 5j EE"))
    }

    @Test func theJokerThatStandsForLeastIsUsedFirst() {
        // The Anything Joker has to be the wind; the Dot Joker can only be the dot.
        let all = faces("123m 456m 789m 12p EE N N 1j 2j")
        #expect(all.count == 17)
        let hand = faces("123m 456m 12p EE NN 1j 2j")
        #expect(VietnameseScorer.isWinningShape(hand.counts34, melds: 0, wild: hand.compactMap(\.limitedJoker)))
    }

    @Test func waitsAreCountedWithTheJokersHeld() {
        let hand = faces("123m 456m 789m 45p E 6j")
        // The Wind Joker pairs the East, so the hand waits on both ends of the run.
        #expect(VietnameseScorer.waits(hand.counts34, melds: 0, wild: [.wind]) == [9 + 2, 9 + 5])
        #expect(VietnameseScorer.distance(hand.counts34, need: 4, wild: [.wind]) == 1)
        // A joker with nothing to stand beside leaves the hand further off.
        let loose = faces("123m 456m 789m 45p 9s")
        #expect(VietnameseScorer.distance(loose.counts34, need: 4, wild: [.wind]) == 2)
        #expect(VietnameseScorer.distance(faces("123m 456m 789m 456p EE").counts34, need: 4, wild: []) == 0)
    }

    // MARK: Patterns

    @Test func aHandThatScoresNothingIsAMosquitoHandOrAMunWithoutJokers() {
        // East's pair of East rules out All Runs, and a discard rules out the self-drawn patterns.
        let plain = score("123m 456p 789s 345s EE", on: "5s")
        #expect(plain?.points == 6 && names(plain) == ["No Jokers Mosquito Hand"])
        let joker = score("123m 456p 789s 34s 3j EE", on: "4s")
        #expect(joker?.points == 0 && names(joker) == ["Mosquito Hand"])
        // One phán from anywhere and it is neither.
        let flower = score("123m 456p 789s 345s EE", on: "5s", flowers: "1h")
        #expect(flower?.points == 1 && names(flower) == ["Seat Flower"])
    }

    @Test func thePatternsWorthOnePhan() {
        // All Runs: the pair may not be dragons, the seat wind or the round wind.
        #expect(score("123m 456p 789s 345s WW", on: "5s")?.points == 1)
        #expect(names(score("123m 456p 789s 345s WW", on: "5s")) == ["All Runs"])
        #expect(!names(score("123m 456p 789s 345s CC", on: "5s", flowers: "1h")).contains("All Runs"))
        #expect(!names(score("123m 456p 789s 345s SS", on: "5s", seat: .south, round: .east, flowers: "2h")).contains("All Runs"))
        // Fully Closed and two-sided wait: one phán each beside All Runs.
        let open = score("123m 456p 789s 456s WW", on: "6s", selfDrawn: true)
        #expect(open?.points == 2 && Set(names(open)) == ["All Runs", "Fully Closed"])
        // A concealed kong leaves the hand closed; a called set does not.
        let kong = score("123m 456p 456s WW", melds: [ChineseMeld(.kong, .dragon(.red), concealed: true)], on: "6s", selfDrawn: true)
        #expect(Set(names(kong)) == ["Fully Closed", "Dragon Set", "Kong"] && kong?.points == 3)
        let called = score("123m 456p 456s WW", melds: [ChineseMeld(.pung, .dragon(.red))], on: "6s", selfDrawn: true)
        #expect(names(called) == ["Dragon Set"])
        // Seat and round wind sets, which both count for the same set.
        let winds = score("123m 456p 22s", melds: [ChineseMeld(.pung, .wind(.east)), ChineseMeld(.pung, .wind(.south))], on: "2s", seat: .east, round: .east)
        #expect(Set(names(winds)) == ["Seat Wind Set", "Round Wind Set"] && winds?.points == 2)
    }

    @Test func oneTileToWaitForScoresOnlyWhenDrawn() {
        // A closed wait, drawn, with a closed hand of runs: the three together are one pattern of three phán.
        let middle = score("123m 456p 789s 465s WW", on: "5s", selfDrawn: true)
        #expect(middle?.points == 3 && names(middle) == ["Single Wait, All Runs, Fully Closed"])
        let pair = score("123m 456p 789s 345s WW", on: "W", selfDrawn: true)
        #expect(pair?.points == 3 && names(pair) == ["Pair Wait, All Runs, Fully Closed"])
        // On a discard neither the wait nor the closed hand scores.
        #expect(names(score("123m 456p 789s 465s WW", on: "5s")) == ["All Runs"])
        // A joker drawn counts as the one tile the hand was waiting for.
        let joker = score("123m 456p 789s 46s 3j WW", on: "3j", selfDrawn: true)
        #expect(names(joker) == ["Single Wait, All Runs, Fully Closed"])
        // With an open set the wait and All Runs stand alone.
        let open = score("456p 789s 465s WW", melds: [ChineseMeld(.chow, .suited(.characters, 1))], on: "5s", selfDrawn: true)
        #expect(Set(names(open)) == ["Single Wait", "All Runs"] && open?.points == 2)
    }

    @Test func thePatternsWorthThreePhan() {
        // (A flower set aside keeps these from being No Flowers, No Leaves as well.)
        let sets = score("111m 222p 333s 444m 55p", on: "5p", flowers: "3h")
        #expect(Set(names(sets)) == ["All Sets", "Small No Jokers Bonus"] && sets?.points == 4)
        #expect(score("111m 222p 333s 444m 5p 2j", on: "5p")?.points == 3)
        let half = score("123p 456p 789p 22p EE 1j", on: "2p", seat: .south, round: .south)
        #expect(names(half) == ["Half Flush"] && half?.points == 3)
        let melds = [ChineseMeld(.chow, .suited(.characters, 1)), ChineseMeld(.pung, .suited(.dots, 2)),
                     ChineseMeld(.chow, .suited(.bamboo, 3)), ChineseMeld(.pung, .suited(.characters, 9))]
        let called = score("WW", melds: melds, on: "W")
        #expect(names(called) == ["All Called"] && called?.points == 3)
        // Not when the last tile was drawn, or a set was a concealed kong.
        #expect(!names(score("WW", melds: melds, on: "W", selfDrawn: true)).contains("All Called"))
    }

    @Test func thePatternsWorthAMunOrMore() {
        func has(_ s: HandScore?, _ name: String, _ phan: Int) -> Bool { s?.lines.contains { $0.name == name && $0.points == phan } == true }
        #expect(has(score("123p 456p 789p 222p 99p", on: "9p"), "Full Flush", 6))
        #expect(has(score("111m 999p EEE CCC 99s", on: "9s", seat: .south, round: .south), "All Terminals and Honors", 6))
        #expect(has(score("CCC FFF PP 123m 456m", on: "6m"), "Little Three Dragons", 6))
        #expect(has(score("CCC FFF PP 123m 456m", on: "6m"), "Dragon Set ×2", 2))
        let big = score("CCC FFF PPP 123m 99p", on: "9p")
        #expect(has(big, "Big Three Dragons", 9) && !names(big).contains { $0.hasPrefix("Dragon Set") })
        #expect(has(score("19m 19p 19s ESWN CFP 1m", on: "1m"), "Thirteen Orphans", 13))
        let gates = score("1112345678999p 5p", on: "5p", selfDrawn: true)
        #expect(has(gates, "Nine Gates", 18) && !names(gates).contains("Full Flush"))
        #expect(!names(score("2345678999p 5p", melds: [ChineseMeld(.pung, .suited(.dots, 1))], on: "5p", selfDrawn: true)).contains("Nine Gates"))
        let closed = score("111m 222p 333s 444m 55p", on: "5p", selfDrawn: true)
        #expect(has(closed, "Four Closed Sets", 18) && !names(closed).contains("All Sets"))
        #expect(has(score("111m 999m 111p 999p 11s", on: "1s"), "All Terminals", 24))
        #expect(has(score("EEE SSS CCC FFF PP", on: "P"), "All Honors", 24))
        let little = score("EEE SSS WWW NN 123m", on: "3m")
        #expect(has(little, "Little Four Winds", 24) && !names(little).contains("Seat Wind Set"))
        let winds = score("EEE SSS WWW NNN 11m", on: "1m")
        #expect(has(winds, "Big Four Winds", 48) && !names(winds).contains("Half Flush") && !names(winds).contains("All Sets"))
        let kongs = (1...4).map { ChineseMeld(.kong, .suited(.characters, $0 * 2), concealed: $0 > 2) }
        let four = score("5p 5p", melds: kongs, on: "5p")
        #expect(has(four, "Four Kongs", 24) && !names(four).contains { $0.hasPrefix("Kong") } && !names(four).contains("All Sets"))
        let hidden = score("5p 5p", melds: (1...4).map { ChineseMeld(.kong, .suited(.characters, $0 * 2), concealed: true) }, on: "5p", selfDrawn: true)
        #expect(has(hidden, "Four Concealed Kongs", 30) && !names(hidden).contains("Four Kongs") && !names(hidden).contains("Four Closed Sets"))
    }

    @Test func sevenPairsAreAHandOnlyWhereTheyArePlayed() {
        let pairs = "11m 33m 55p 77p 99s EE CC"
        #expect(score(pairs, on: "C", selfDrawn: true) == nil)
        let on = score(pairs, on: "C", selfDrawn: true) { _, v in v.options = [.vietnameseSevenPairs] }
        #expect(on?.lines.contains { $0.name == "Seven Pairs" && $0.points == 6 } == true)
        // It has to be drawn, and it is not played with more than one set of jokers.
        #expect(score(pairs, on: "C") { _, v in v.options = [.vietnameseSevenPairs] } == nil)
        #expect(score(pairs, on: "C", selfDrawn: true) { _, v in
            v.options = [.vietnameseSevenPairs]
            v.setup.jokerSets = 3
        } == nil)
        // A joker makes up a pair that is short.
        #expect(score("11m 33m 55p 77p 99s EE C 7j", on: "C", selfDrawn: true) { _, v in v.options = [.vietnameseSevenPairs] } != nil)
    }

    // MARK: Bonuses and Progressive Counting

    @Test func theNoJokersBonusNeedsAPatternWorthAMun() {
        // Full Flush without a joker: a mủn more. With one in the hand: nothing more.
        #expect(score("123p 456p 789p 222p 99p", on: "9p", flowers: "3h")?.points == 12)
        #expect(score("123p 456p 789p 222p 9p 2j", on: "9p")?.points == 6)
        // A joker set aside is not among the hand's tiles.
        let aside = score("123p 456p 789p 222p 99p", on: "9p", seat: .west) { _, v in v.aside = [AsideJoker(JokerTile(.joker(.wind)))] }
        #expect(aside?.points == 13)
        // Once a hand: two such patterns earn it once.
        let two = score("111p 999p 111m 999m 11s", on: "1s")
        #expect(two?.lines.filter { $0.name == "No Jokers Bonus" }.count == 1)
    }

    @Test func aBigHandDrawnOnOneWaitWithNothingCalledEarnsAMunForIt() {
        // Four Closed Sets (3 mủn), the bonus for the wait and the closed hand (1 mủn in place
        // of their two phán), and the No Jokers Bonus (1 mủn).
        let s = score("111m 222p 333s 444m 55p", on: "5p", selfDrawn: true, flowers: "3h")
        #expect(s?.points == 30)
        #expect(Set(names(s)) == ["Four Closed Sets", "Single Wait-Fully Closed Bonus", "No Jokers Bonus"])
    }

    @Test func progressiveCountingAsTheBookWorksItOut() {
        func total(_ s: HandScore?) -> Int { s?.points ?? -1 }
        let dots = [ChineseMeld(.pung, .suited(.dots, 1)), ChineseMeld(.pung, .suited(.dots, 3)), ChineseMeld(.pung, .suited(.dots, 5))]
        // Two patterns of three phán make a mủn between them.
        #expect(total(score("EEE 9p 2j", melds: dots, on: "9p", seat: .south, round: .south)) == 6)
        // A third is a mủn by itself: 2 mủn. Here all four sets are called and the pair is finished on a discard.
        let three = score("9p 2j", melds: dots + [ChineseMeld(.pung, .wind(.east))], on: "9p", seat: .south, round: .south)
        #expect(total(three) == 12)
        #expect(three?.lines.contains { $0.name == "All Called" && $0.points == 6 } == true)
        // Beside a pattern worth a mủn, every three-phán pattern is a mủn: Full Flush and All Sets, 2 mủn.
        #expect(total(score("111p 333p 555p 777p 9p 2j", on: "9p")) == 12)
        // Big Three Dragons, 9 phán: with one three-phán pattern the total is already 2 mủn,
        // and a second one adds a mủn. 3 mủn.
        #expect(total(score("CCC FFF PPP 123m 2m 4j", on: "2m")) == 12)
        #expect(total(score("CCC FFF PPP 555m 2m 4j", on: "2m")) == 18)
        // Little Three Dragons never raises the others: with two of them, 2 mủn (and the two
        // dragon sets, a phán each); a third is then a mủn. 3 mủn.
        #expect(total(score("CCC FFF PP 555m 66m 4j", on: "6m")) == 12 + 2)
        let called = [ChineseMeld(.pung, .dragon(.red)), ChineseMeld(.pung, .dragon(.green)), ChineseMeld(.pung, .suited(.characters, 5)),
                      ChineseMeld(.pung, .suited(.characters, 6))]
        #expect(total(score("P 7j", melds: called, on: "P")) == 18 + 2)
    }

    @Test func noFlowersNoLeavesRaisesThreePhanPatternsToo() {
        // All Sets beside True No Flowers, No Leaves: a mủn each. No pattern of the hand's own
        // is worth a mủn, so there is no bonus for having no jokers.
        let s = score("111m 222p 333s 444m 55p", on: "5p")
        #expect(Set(names(s)) == ["True No Flowers, No Leaves", "All Sets"] && s?.points == 12)
    }

    @Test func theSmallBonusForAllSetsIsLostOnceItIsRaised() {
        // All Sets and Half Flush without a joker: 3 + 3, and the phán for no jokers.
        let two = score("111p 333p 555p EEE 99p", on: "9p", seat: .south, round: .south)
        #expect(two?.points == 7)
        // Raised to a mủn beside Full Flush, All Sets brings no small bonus: the hand has the big one.
        let flush = score("111p 333p 555p 777p 99p", on: "9p", flowers: "3h")
        #expect(flush?.points == 18 && !names(flush).contains("Small No Jokers Bonus"))
    }

    // MARK: How the hand was won

    @Test func theWayTheHandWasWon() {
        func extra(_ configure: (inout ChineseWin, inout VietnameseHand) -> Void, selfDrawn: Bool = false) -> [String] {
            names(score("123m 456p 789s 34s 3j WW", on: "4s", selfDrawn: selfDrawn, configure)).filter { $0 != "All Runs" && $0 != "Fully Closed" }
        }
        #expect(extra({ w, _ in w.isRobbingKong = true }) == ["Robbing a Kong"])
        #expect(extra({ w, _ in w.isReplacement = true }, selfDrawn: true) == ["Win on Replacement Tile"])
        #expect(extra({ w, _ in w.isFlowerReplacement = true }, selfDrawn: true) == ["Win on Replacement Tile"])
        #expect(extra({ w, _ in w.isLastTile = true }, selfDrawn: true) == ["Win on Last Tile"])
        // The last tile counts only for the player who draws it.
        #expect(extra({ w, _ in w.isLastTile = true }) == [])
        #expect(extra({ w, _ in w.isHeavenly = true }, selfDrawn: true) == ["Blessing of Heaven"])
        #expect(extra({ w, _ in w.isEarthly = true }) == ["Blessing of Earth"])
        // The two that are played only by agreement.
        #expect(extra({ _, v in v.isManly = true }, selfDrawn: true) == [])
        #expect(extra({ _, v in v.isManly = true; v.options = [.vietnameseBlessingOfMan] }, selfDrawn: true) == ["Blessing of Man"])
        #expect(extra({ _, v in v.winStreak = 5 }) == [])
        #expect(extra({ _, v in v.winStreak = 5; v.options = [.vietnameseSixWins] }) == ["Six Consecutive Wins"])
        #expect(extra({ _, v in v.winStreak = 4; v.options = [.vietnameseSixWins] }) == [])
    }

    // MARK: Flowers and jokers set aside

    @Test func flowersScoreForTheirOwnSeat() {
        func lines(_ flowers: String, seat: Wind, options: Set<HouseRule> = []) -> [String: Int] {
            let all = faces(flowers)
            let out = VietnameseScorer.flowerLines(all.filter(\.isFlower), bigFlowers: all.filter(\.isBigFlower).count, seat: seat, options: options)
            return Dictionary(uniqueKeysWithValues: out.map { ($0.name, $0.points) })
        }
        // Flower 1, season 1, king 1 and queen 1 are East's.
        #expect(lines("1h 5h 1k 2q", seat: .east) == ["Seat Flower ×3": 3])
        #expect(lines("1h 5h 1k 2q", seat: .south) == ["Seat Flower": 1])
        #expect(lines("1h 5h 1k 1q", seat: .east) == ["All Seat Flowers": 12])
        // A bouquet is the four of one kind; the seat flower in it is not added.
        #expect(lines("1h 2h 3h 4h 1k", seat: .east) == ["Bouquet of flowers": 6, "Seat Flower": 1])
        #expect(lines("1k 2k 3k 4k 1q 2q 3q 4q", seat: .north) == ["Bouquet of kings": 6, "Bouquet of queens": 6])
        // The Big Flower is worth two to anyone.
        #expect(lines("5j 3h", seat: .north) == ["Big Flower": 2])
        // By agreement: the four of one number, and eight flowers or more.
        #expect(lines("2h 6h 2k 2q", seat: .east) == [:])
        #expect(lines("2h 6h 2k 2q", seat: .east, options: [.vietnameseNumberBouquet]) == ["Bouquet of 2s": 6])
        #expect(lines("1h 2h 3h 5h 6h 1k 2q 5j", seat: .west, options: [.vietnameseEightFlowers])["Eight Flowers"] == 6)
        #expect(lines("1h 2h 3h 5h 6h 1k 2q 3q 4q 5j", seat: .west, options: [.vietnameseEightFlowers])["Eight Flowers"] == 12)
    }

    @Test func jokersSetAsideScoreByTheSeatTheyBelongTo() {
        func value(_ j: LimitedJoker, _ seat: Wind, atStart: Bool = false) -> Int {
            VietnameseScorer.jokerValue(j, seat: seat, atStart: atStart, setup: VietnameseSetup())
        }
        // The book's table, seat by seat: East, South, West, North.
        let table: [(LimitedJoker, [Int])] = [
            (.anything, [3, 2, 2, 2]), (.dot, [1, 2, 1, 1]), (.bamboo, [1, 1, 2, 1]), (.character, [1, 1, 1, 2]),
            (.wind, [1, 2, 1, 1]), (.dragon, [1, 1, 2, 1]), (.number, [2, 2, 2, 3]),
        ]
        for (joker, row) in table {
            #expect(Wind.allCases.map { value(joker, $0) } == row, "\(joker)")
        }
        // Before play begins the Anything and Number Jokers are worth three to anyone.
        #expect(Wind.allCases.allSatisfy { value(.anything, $0, atStart: true) == 3 && value(.number, $0, atStart: true) == 3 })
        #expect(value(.dot, .east, atStart: true) == 1)
    }

    @Test func anAnythingAndANumberJokerTogetherAreWorthMore() {
        func total(_ aside: [AsideJoker], seat: Wind = .south, setup: VietnameseSetup = VietnameseSetup()) -> Int {
            VietnameseScorer.jokerLines(aside: aside, held: [], bigFlowers: [], seat: seat, setup: setup).reduce(0) { $0 + $1.points }
        }
        let any = JokerTile(.joker(.anything)), number = JokerTile(.joker(.number))
        // Classic: a mủn together, nine phán before play, and their own values apart.
        #expect(total([AsideJoker(any, batch: 1), AsideJoker(number, batch: 1)]) == 6)
        #expect(total([AsideJoker(any, atStart: true, batch: 1), AsideJoker(number, atStart: true, batch: 1)]) == 9)
        #expect(total([AsideJoker(any, batch: 1), AsideJoker(number, batch: 2)]) == 4)
        // Modern: matching frames are nine phán, or two mủn before play; mixed frames and two alike a mủn, or nine phán.
        var modern = VietnameseSetup()
        modern.jokerSets = 3
        let other = JokerTile(.joker(.number), frame: 1), second = JokerTile(.joker(.anything), frame: 2)
        #expect(total([AsideJoker(any, batch: 1), AsideJoker(number, batch: 1)], setup: modern) == 9)
        #expect(total([AsideJoker(any, atStart: true, batch: 1), AsideJoker(number, atStart: true, batch: 1)], setup: modern) == 12)
        #expect(total([AsideJoker(any, batch: 1), AsideJoker(other, batch: 1)], setup: modern) == 6)
        #expect(total([AsideJoker(any, atStart: true, batch: 1), AsideJoker(other, atStart: true, batch: 1)], setup: modern) == 9)
        #expect(total([AsideJoker(any, batch: 1), AsideJoker(second, batch: 1)], setup: modern) == 6)
    }

    @Test func aWholeSetOfJokersScoresWhereverItsTilesAre() {
        let blue: [TileFace] = [.joker(.anything), .joker(.dot), .joker(.bamboo), .joker(.character)]
        func total(aside: [TileFace], held: [TileFace], big: [Int] = []) -> Int {
            VietnameseScorer.jokerLines(aside: aside.enumerated().map { AsideJoker(JokerTile($1), batch: $0) }, held: held.map { JokerTile($0) },
                                        bigFlowers: big, seat: .west, setup: VietnameseSetup()).reduce(0) { $0 + $1.points }
        }
        // All four set aside: two mủn, and nothing for each.
        #expect(total(aside: blue, held: []) == 12)
        // Two set aside and two in the hand: a mủn, and what the two set aside score (2 and 1, for West).
        #expect(total(aside: [.joker(.anything), .joker(.dot)], held: [.joker(.bamboo), .joker(.character)]) == 6 + 3)
        // The red set is the Big Flower with the Wind, Dragon and Number Jokers.
        let red: [TileFace] = [.joker(.wind), .joker(.dragon), .joker(.number)]
        #expect(total(aside: [], held: red) == 0)
        #expect(total(aside: [], held: red, big: [0]) == 6)
        #expect(total(aside: red, held: [], big: [0]) == 12)
    }

    // MARK: No Flowers, No Leaves

    @Test func aHandWithNoFlowerJokerOrHonorIsTrueNoFlowersNoLeaves() {
        // A mủn in the Classic game, two in the Modern, on top of the hand's own patterns.
        let classic = score("123m 456p 789s 345s 22m", on: "2m")
        #expect(Set(names(classic)) == ["True No Flowers, No Leaves", "All Runs"] && classic?.points == 7)
        let modern = score("123m 456p 789s 345s 22m", on: "2m") { _, v in v.setup.jokerSets = 2 }
        #expect(modern?.points == 13)
        // A flower set aside, a joker in the hand or an honor tile, and it is an ordinary hand.
        #expect(!names(score("123m 456p 789s 345s 22m", on: "2m", flowers: "3h")).contains("True No Flowers, No Leaves"))
        #expect(!names(score("123m 456p 789s 345s 2m 4j", on: "2m")).contains("True No Flowers, No Leaves"))
        #expect(!names(score("123m 456p 789s 345s WW", on: "5s")).contains("True No Flowers, No Leaves"))
        // The No Jokers Bonus comes only with a pattern worth a mủn itself.
        #expect(score("123p 456p 789p 345p 22p", on: "2p")?.points == 6 + 6 + 6 + 1)
    }

    @Test func jokersThrownBeforeTheThirdCountAsIfSetAside() {
        let two = score("123m 456p 789s 345s 22m", on: "2m", seat: .south) { _, v in v.thrown = [.joker(.dot), .flower(3)] }
        // The Dot Joker is South's, so two phán; the flower thrown scores nothing.
        #expect(two?.points == 7 + 2)
        // After three, both forms of the hand are scored and the jokers thrown are not.
        let three = score("123m 456p 789s 345s 22m", on: "2m", seat: .south) { _, v in v.thrown = [.joker(.dot), .flower(3), .king(1)] }
        #expect(Set(names(three)) == ["True No Flowers, No Leaves", "Discarding Flowers and Jokers", "All Runs"] && three?.points == 13)
    }

    @Test func threeThrownSafelyWinOnAnySuitTile() {
        // No hand is needed: only suit tiles, and nothing laid down.
        let any = "147m 258p 369s 1358m"
        let win = score(any + " 9p", on: "9p") { _, v in v.thrown = [.flower(1), .joker(.wind), .bigFlower] }
        #expect(names(win) == ["Discarding Flowers and Jokers"] && win?.points == 6)
        #expect(score(any + " 9p", on: "9p") { _, v in v.thrown = [.flower(1), .joker(.wind)] } == nil)
        // Five thrown make it two mủn.
        #expect(score(any + " 9p", on: "9p") { _, v in v.thrown = [.flower(1), .joker(.wind), .bigFlower, .king(2), .queen(2)] }?.points == 12)
        // Not with a wind or dragon, or a joker, still in the hand, and not on one.
        #expect(score("147m 258p 369s 135m E 9p", on: "9p") { _, v in v.thrown = [.flower(1), .joker(.wind), .bigFlower] } == nil)
        #expect(score("147m 258p 369s 135m 2j 9p", on: "9p") { _, v in v.thrown = [.flower(1), .joker(.wind), .bigFlower] } == nil)
        // Nor with a flower set aside.
        #expect(score(any + " 9p", on: "9p", flowers: "2h") { _, v in v.thrown = [.flower(1), .joker(.wind), .bigFlower] } == nil)
    }

    @Test func enoughThrownWinsAtOnce() {
        func worth(_ thrown: [TileFace], _ options: Set<HouseRule> = []) -> Int? {
            VietnameseScorer.immediateWin(thrown: thrown, options: options).map { $0.reduce(0) { $0 + $1.points } }
        }
        let dot = TileFace.joker(.dot), bam = TileFace.joker(.bamboo), crak = TileFace.joker(.character)
        // Three blue jokers and nothing else: a mủn. Each one after that, a mủn more.
        #expect(worth([dot, bam]) == nil)
        #expect(worth([dot, bam, crak]) == 6)
        #expect(worth([dot, bam, crak, .joker(.anything)]) == 12)
        // Here the Number Joker counts as blue; a red joker or a flower among them ends it.
        #expect(worth([dot, bam, .joker(.number)]) == 6)
        #expect(worth([dot, bam, .joker(.wind)]) == nil)
        #expect(worth([dot, bam, crak, .flower(1)]) == nil)
        // Three flowers alone win only where that is played.
        #expect(worth([.flower(1), .king(2), .bigFlower]) == nil)
        #expect(worth([.flower(1), .king(2), .bigFlower], [.vietnameseDiscardingFlowers]) == 6)
        #expect(worth([.flower(1), .king(2), .bigFlower, .season(1)], [.vietnameseDiscardingFlowers]) == 12)
        // The sixth of any kind wins at once, for two mủn.
        #expect(worth([.flower(1), .king(2), dot, .joker(.wind), .queen(3)]) == nil)
        #expect(worth([.flower(1), .king(2), dot, .joker(.wind), .queen(3), .season(2)]) == 12)
    }
}

/// What an unfinished Vietnamese hand's finished parts would have counted for.
@Suite struct VietnameseHeldTests {
    @Test func theSetsThatScoreAloneAndTheBonusTilesAreCounted() {
        var hand = HeldHand(concealed: TileFace.parse("CCC 2m 4m 7m 3p 5p 8p 2s"), melds: [ChineseMeld(.kong, .wind(.south))],
                            seatWind: .south, prevalentWind: .east, flowerTiles: TileFace.parse("2h 3h"))
        hand.asideJokers = [AsideJoker(JokerTile(.joker(.dot)))]
        hand.bigFlowers = [0]
        let score = HeldScorer.vietnamese(hand)
        // A dragon set, the seat wind, a kong, South's own flower, the Big Flower, and the Dot Joker, which is South's.
        #expect(Dictionary(uniqueKeysWithValues: score.lines.map { ($0.name, $0.points) })
                == ["Dragon Set": 1, "Seat Wind Set": 1, "Kong": 1, "Seat Flower": 1, "Big Flower": 2, "Dot Joker": 2])
        #expect(score.points == 8)
        #expect(score.reading?.count == 2)
    }

    @Test func aHandWithNothingFinishedCountsForNothing() {
        let score = HeldScorer.vietnamese(HeldHand(concealed: TileFace.parse("147m 258p 369s ESWN")))
        #expect(score.points == 0 && score.lines.isEmpty)
    }

    @Test func threeDragonSetsAreCountedAsBigThreeDragons() {
        let melds = [ChineseMeld(.pung, .dragon(.red)), ChineseMeld(.pung, .dragon(.green))]
        let score = HeldScorer.vietnamese(HeldHand(concealed: TileFace.parse("PPP 2m 4m 7m 3p"), melds: melds))
        #expect(score.lines.map(\.name) == ["Big Three Dragons"] && score.points == 9)
    }
}
