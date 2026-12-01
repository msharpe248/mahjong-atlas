import Foundation
import Testing
@testable import MahjongCore

@Suite struct RiichiScorerTests {
    private func win(_ concealed: String, melds: [ChineseMeld] = [], on tile: String, selfDrawn: Bool = false,
                     seat: Wind = .south, round: Wind = .east, riichi: Bool = false, dora: Int = 0) -> ChineseWin {
        var w = ChineseWin(concealed: TileFace.parse(concealed), melds: melds, winningTile: TileFace.parse(tile)[0],
                           selfDrawn: selfDrawn, seatWind: seat, prevalentWind: round)
        w.isRiichi = riichi
        w.dora = dora
        return w
    }

    private func pung(_ tile: String) -> ChineseMeld { ChineseMeld(.pung, TileFace.parse(tile)[0]) }
    private func chow(_ tile: String) -> ChineseMeld { ChineseMeld(.chow, TileFace.parse(tile)[0]) }
    private func kong(_ tile: String, concealed: Bool = false) -> ChineseMeld { ChineseMeld(.kong, TileFace.parse(tile)[0], concealed: concealed) }

    private func yaku(_ w: ChineseWin) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (RiichiScorer.score(w)?.lines ?? []).map { ($0.name, $0.points) })
    }

    /// What the discarder pays a non-dealer for a hand of this size.
    private func ron(_ han: Int, _ fu: Int, dealer: Bool = false) -> Int {
        let basic = RiichiScorer.basicPoints(han: han, fu: fu)
        return RiichiScorer.payments(basic: basic, winner: 1, dealer: dealer ? 1 : 0, loser: 2)[1]
    }

    // MARK: The points table

    @Test func thePointsTableMatchesTheStandardOne() {
        #expect(ron(1, 30) == 1000 && ron(2, 30) == 2000 && ron(3, 30) == 3900 && ron(4, 30) == 7700)
        #expect(ron(1, 40) == 1300 && ron(2, 40) == 2600 && ron(3, 40) == 5200 && ron(4, 40) == 8000)
        #expect(ron(2, 25) == 1600 && ron(3, 25) == 3200 && ron(4, 25) == 6400)
        #expect(ron(1, 110) == 3600 && ron(3, 70) == 8000, "big fu reach mangan early")
        #expect(ron(5, 30) == 8000 && ron(6, 30) == 12000 && ron(8, 30) == 16000 && ron(11, 30) == 24000 && ron(13, 30) == 32000)
        #expect(ron(1, 30, dealer: true) == 1500 && ron(4, 30, dealer: true) == 11600 && ron(5, 30, dealer: true) == 12000)
        #expect(RiichiScorer.payments(basic: 8000, winner: 1, dealer: 1, loser: 2)[1] == 48000, "a dealer's yakuman")
    }

    @Test func aSelfDrawnHandIsSplitWithTheDealerPayingDouble() {
        // Thirty fu, one han, won by a non-dealer: 300 from each, 500 from the dealer (seat 0).
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 1, fu: 30), winner: 1, dealer: 0, loser: nil) == [-500, 1100, -300, -300])
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 2, fu: 20), winner: 1, dealer: 0, loser: nil) == [-700, 1500, -400, -400])
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 3, fu: 30), winner: 2, dealer: 0, loser: nil) == [-2000, -1000, 4000, -1000])
        // The dealer winning: everyone pays double.
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 2, fu: 30), winner: 0, dealer: 0, loser: nil) == [3000, -1000, -1000, -1000])
        #expect(RiichiScorer.payments(basic: 2000, winner: 3, dealer: 0, loser: nil) == [-4000, -2000, -2000, 8000], "mangan")
    }

    @Test func eachCounterAddsThreeHundred() {
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 1, fu: 30), winner: 1, dealer: 0, loser: 2, honba: 2) == [0, 1600, -1600, 0])
        #expect(RiichiScorer.payments(basic: RiichiScorer.basicPoints(han: 1, fu: 30), winner: 1, dealer: 0, loser: nil, honba: 2) == [-700, 1700, -500, -500])
    }

    @Test func limitHandsAreNamed() {
        #expect(RiichiScorer.limitName(han: 3, fu: 30) == nil)
        #expect(RiichiScorer.limitName(han: 4, fu: 40) == "Mangan" && RiichiScorer.limitName(han: 5, fu: 30) == "Mangan")
        #expect(RiichiScorer.limitName(han: 6, fu: 30) == "Haneman" && RiichiScorer.limitName(han: 9, fu: 30) == "Baiman")
        #expect(RiichiScorer.limitName(han: 12, fu: 30) == "Sanbaiman" && RiichiScorer.limitName(han: 13, fu: 30, yakuman: 1) == "Yakuman")
    }

    @Test func doraPointToTheNextTile() {
        func next(_ t: String) -> String { RiichiScorer.dora(for: TileFace.parse(t)[0]).description }
        #expect(next("1m") == "2m" && next("9m") == "1m" && next("9s") == "1s")
        #expect(next("E") == "S" && next("N") == "E")
        #expect(next("P") == "F" && next("F") == "C" && next("C") == "P", "white, green, red and round again")
    }

    // MARK: Yaku

    @Test func pinfuAndAllSimplesOnATwoSidedWait() {
        let w = win("234m 456m 345p 67s 55s 8s", on: "8s")
        #expect(yaku(w) == ["Pinfu": 1, "All Simples": 1])
        #expect(RiichiScorer.score(w)?.fu == 30, "pinfu won on a discard is thirty fu")
        let drawn = win("234m 456m 345p 67s 55s 8s", on: "8s", selfDrawn: true)
        #expect(yaku(drawn) == ["Pinfu": 1, "All Simples": 1, "Concealed Self-Draw": 1])
        #expect(RiichiScorer.score(drawn)?.fu == 20, "and twenty when drawn")
    }

    @Test func aMiddleWaitIsNotPinfu() {
        let w = win("234m 456m 345p 68s 55s 7s", on: "7s")
        #expect(yaku(w) == ["All Simples": 1])
        #expect(RiichiScorer.score(w)?.fu == 40, "20 + 10 concealed on a discard + 2 for the wait, rounded up")
    }

    @Test func riichiIsAYakuAndDoraOnlyCountWithOne() {
        // A concealed hand with a terminal: no yaku of its own.
        let plain = win("123m 456m 345p 67s 55s 8s", on: "8s", dora: 2)
        #expect(yaku(plain) == ["Pinfu": 1, "Dora": 2])
        let none = win("123m 456m 345p 68s 99s 7s", on: "7s", dora: 2)
        #expect(RiichiScorer.score(none)?.points == 0, "no yaku")
        #expect(RiichiScorer.score(none)?.extra == 0, "so the dora do not count")
        let reached = win("123m 456m 345p 68s 99s 7s", on: "7s", riichi: true, dora: 2)
        #expect(yaku(reached) == ["Riichi": 1, "Dora": 2])
        #expect(RiichiScorer.score(reached)?.total == 3)
    }

    @Test func anOpenHandNeedsAYakuOfItsOwn() {
        let open = win("123m 456p 99s 78s 9s", melds: [chow("2p")], on: "9s")
        #expect(RiichiScorer.score(open)?.points == 0)
        let dragon = win("123m 456p 99s 78s 6s", melds: [pung("C")], on: "6s")
        #expect(yaku(dragon) == ["Red Dragon": 1])
        // 20 + 4 for an open pung of dragons = 24, rounded up to 30.
        #expect(RiichiScorer.score(dragon)?.fu == 30)
    }

    @Test func seatAndRoundWindsAreValueTiles() {
        let w = win("123m 456p 99s 78s 6s", melds: [pung("E")], on: "6s", seat: .east, round: .east)
        #expect(yaku(w) == ["Seat Wind": 1, "Round Wind": 1])
        #expect(yaku(win("123m 456p 99s 78s 6s", melds: [pung("W")], on: "6s", seat: .south, round: .east)).isEmpty)
    }

    @Test func sevenPairsAreTwoHanAndTwentyFiveFu() {
        let w = win("1133m 5577p 2244s EE", on: "E")
        #expect(yaku(w) == ["Seven Pairs": 2])
        #expect(RiichiScorer.score(w)?.fu == 25)
        #expect(!RiichiScorer.isSevenPairs(TileFace.parse("1111m 5577p 2244s EE").counts34), "four of a kind are not two pairs")
    }

    @Test func chowPatternsAreWorthLessWhenOpen() {
        #expect(yaku(win("234m 234p 234s 678s 55m", on: "5m"))["Three-Colour Chows"] == 2)
        #expect(yaku(win("234p 234s 678s 55m", melds: [chow("2m")], on: "5m"))["Three-Colour Chows"] == 1)
        #expect(yaku(win("123s 456s 789s 234m 55p", on: "5p"))["Straight"] == 2)
        #expect(yaku(win("223344m 567p 678s 55p", on: "5p"))["Twin Chows"] == 1)
        #expect(yaku(win("223344m 667788p 55s", on: "5s"))["Two Sets of Twin Chows"] == 3)
    }

    @Test func flushesAndOutsideHands() {
        #expect(yaku(win("123s 456s 789s 222s EE", on: "E"))["Half Flush"] == 3)
        #expect(yaku(win("123s 456s 222s EE", melds: [chow("7s")], on: "E"))["Half Flush"] == 2)
        #expect(yaku(win("123s 456s 789s 22s 345s", on: "5s"))["Full Flush"] == 6)
        #expect(yaku(win("123s 456s 22s 345s", melds: [chow("7s")], on: "5s"))["Full Flush"] == 5)
        #expect(yaku(win("123m 789m 123p 99s EEE", on: "E"))["Outside Hand"] == 2)
        #expect(yaku(win("123m 789m 123p 99s 789s", on: "9s"))["Terminals in Every Set"] == 3)
    }

    @Test func pungPatterns() {
        let all = yaku(win("999p EE", melds: [pung("2m"), pung("5p"), pung("7s")], on: "E"))
        #expect(all["All Pungs"] == 2)
        // Three concealed pungs: a discard that completes one of them opens it.
        #expect(yaku(win("222m 555p 999p 345s EE", on: "E"))["Three Concealed Pungs"] == 2)
        #expect(yaku(win("222m 555p 99p 345s EE 9p", on: "9p"))["Three Concealed Pungs"] == nil)
        #expect(yaku(win("222m 555p 99p 345s EE 9p", on: "9p", selfDrawn: true))["Three Concealed Pungs"] == 2)
        let little = yaku(win("123m 999s PP", melds: [pung("C"), pung("F")], on: "P"))
        #expect(little["Little Three Dragons"] == 2 && little["Red Dragon"] == 1 && little["Green Dragon"] == 1)
    }

    @Test func fuForPungsKongsAndWaits() {
        // Concealed pung of ones (8), concealed kong of dragons (32), pair wait (2), concealed
        // on a discard (10): 20 + 52 = 72, rounded up to 80.
        let w = win("111m 234p 678s 5s 5s", melds: [kong("C", concealed: true)], on: "5s")
        #expect(RiichiScorer.score(w)?.fu == 80)
        #expect(yaku(w) == ["Red Dragon": 1])
    }

    // MARK: Yakuman

    @Test func yakumanStandAlone() {
        let orphans = win("19m 19p 19s ESWN CFP 1m", on: "1m", riichi: true, dora: 3)
        #expect(yaku(orphans) == ["Thirteen Orphans": 13])
        #expect(RiichiScorer.score(orphans)?.yakuman == 1)
        let dragons = yaku(win("123m 55m", melds: [pung("C"), pung("F"), pung("P")], on: "5m"))
        #expect(dragons == ["Big Three Dragons": 13])
        let four = win("222m 555p 999p 777s EE", on: "7s", selfDrawn: true)
        #expect(yaku(four) == ["Four Concealed Pungs": 13])
        // The same tiles on a discard that completes a pung: three concealed pungs and all pungs.
        let three = yaku(win("222m 555p 999p 777s EE", on: "7s"))
        #expect(three["Four Concealed Pungs"] == nil && three["Three Concealed Pungs"] == 2 && three["All Pungs"] == 2)
        #expect(yaku(win("234s 666s 888s 22s FFF", on: "F"))["All Green"] == 13)
        #expect(yaku(win("1112345678999s 5s", on: "5s"))["Nine Gates"] == 13)
    }

    @Test func everyYakuHasNamesAndASensibleValue() {
        for y in RiichiYaku.allCases {
            #expect(!y.name.isEmpty && !y.japaneseName.isEmpty && !y.summary.isEmpty)
            #expect(y.openHan <= y.closedHan)
        }
        #expect(RiichiYaku.allCases.filter(\.isYakuman).count == 12)
        #expect(Set(RiichiYaku.allCases.map(\.name)).count == RiichiYaku.allCases.count)
    }
}
