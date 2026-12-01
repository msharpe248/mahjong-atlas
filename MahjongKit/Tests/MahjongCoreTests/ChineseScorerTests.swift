import Testing
@testable import MahjongCore

private func win(_ concealed: String, on tile: String, melds: [ChineseMeld] = [], selfDrawn: Bool = false,
                 seat: Wind = .south, round: Wind = .east) -> ChineseScore? {
    ChineseScorer.score(ChineseWin(concealed: TileFace.parse(concealed), melds: melds,
                                   winningTile: TileFace.parse(tile)[0], selfDrawn: selfDrawn,
                                   seatWind: seat, prevalentWind: round))
}

private func names(_ s: ChineseScore?) -> [String] { (s?.fans ?? []).map { "\($0.fan)x\($0.count)" }.sorted() }
private func f(_ t: String) -> TileFace { TileFace.parse(t)[0] }

@Suite struct ChineseScorerTests {
    @Test func everyFanHasDistinctData() {
        #expect(Fan.allCases.count == 81)
        #expect(Set(Fan.allCases.map(\.name)).count == 81)
        #expect(Fan.allCases.map(\.points).reduce(0, +) > 0)
        #expect(Fan.bigFourWinds.points == 88 && Fan.twoConcealedKongs.points == 8 && Fan.allPungs.points == 6)
        #expect(Fan.lastTile.points == 4 && Fan.allSimples.points == 2 && Fan.flowerTiles.points == 1)
    }

    /// Each 14-tile example in the reference data must actually score the pattern it illustrates.
    @Test func examplesScoreTheirOwnFan() {
        let needsMelds: Set<Fan> = [.pureTripleChow, .allPungs, .meldedHand]
        for fan in Fan.allCases {
            guard let ex = fan.example, !needsMelds.contains(fan) else { continue }
            let tiles = TileFace.parse(ex)
            guard tiles.count == 14 else { continue }
            let s = ChineseScorer.score(ChineseWin(concealed: tiles, winningTile: tiles[13], selfDrawn: false,
                                                   seatWind: .north, prevalentWind: .north))
            #expect(s != nil, "\(fan) example is not a winning hand")
            #expect(s?.fans.contains { $0.fan == fan } == true, "\(fan): got \(names(s))")
        }
    }

    @Test func pureStraight() {
        let s = win("123456789m 222p 55s", on: "5s")
        #expect(names(s) == ["concealedHandx1", "noHonorsx1", "pureStraightx1", "singleWaitx1"])
        #expect(s?.points == 20)
    }

    @Test func mixedTripleChow() {
        let s = win("345m 345p 345s 111p 99s", on: "9s")
        #expect(s?.points == 8 + 2 + 1 + 1 + 1, "\(names(s))")
    }

    @Test func sevenPairsAllTypes() {
        let s = win("11m 44m 88p 22s 77s EE CC", on: "C")
        #expect(names(s) == ["allTypesx1", "sevenPairsx1"])
        #expect(s?.points == 30)
    }

    @Test func thirteenOrphans() {
        #expect(win("19m 19p 19s ESWN CFP 1m", on: "1m")?.points == 88)
        #expect(win("19m 19p 19s ESWN CFP 1m", on: "1m", selfDrawn: true)?.points == 89)
    }

    @Test func bigFourWindsMelded() {
        let melds = ["E", "S", "W", "N"].map { ChineseMeld(.pung, f($0)) }
        let s = win("55m", on: "5m", melds: melds)
        #expect(names(s) == ["bigFourWindsx1", "halfFlushx1", "meldedHandx1"])
        #expect(s?.points == 100)
    }

    @Test func chickenHand() {
        let melds = [ChineseMeld(.chow, f("2m")), ChineseMeld(.pung, f("8p"))]
        let s = win("456s 678m WW", on: "8m", melds: melds)
        #expect(names(s) == ["chickenHandx1"])
        #expect(s?.points == 8)
    }

    @Test func belowMinimumIsStillScoredButInvalid() {
        // Melded chows, two-sided wait: All Chows + No Honors is implied -> 2 points.
        let melds = [ChineseMeld(.chow, f("2m")), ChineseMeld(.chow, f("6p"))]
        let s = win("456s 67m 99p 8m", on: "8m", melds: melds)
        #expect(s != nil)
        #expect(s?.isValidWin == false, "\(names(s))")
    }

    @Test func pureTripleChowWhenMelded() {
        let melds = [ChineseMeld(.chow, f("4s")), ChineseMeld(.chow, f("4s")), ChineseMeld(.chow, f("4s"))]
        let s = win("123m 88p", on: "8p", melds: melds)
        #expect(s?.fans.contains { $0.fan == .pureTripleChow } == true)
        #expect(s?.fans.contains { $0.fan == .pureDoubleChow } == false)
    }

    @Test func allPungsMelded() {
        let melds = [ChineseMeld(.pung, f("2m")), ChineseMeld(.pung, f("5p"))]
        let s = win("777s EEE 99m", on: "9m", melds: melds, seat: .east, round: .east)
        // All Pungs 6, Two Concealed Pungs 2, Seat Wind 2, Prevalent Wind 2 (single wait is not
        // unique here: 9m only -> it is unique, +1).
        #expect(s?.fans.contains { $0.fan == .allPungs } == true)
        #expect(s?.fans.contains { $0.fan == .seatWind } == true)
        #expect(s?.fans.contains { $0.fan == .prevalentWind } == true)
        #expect(s?.fans.contains { $0.fan == .pungOfTerminalsOrHonors } == false)
        #expect(s?.points == 6 + 2 + 2 + 2 + 1, "\(names(s))")
    }

    @Test func discardCompletingPungIsNotConcealed() {
        // Winning on a discard for the third 9m: only two pungs stay concealed.
        let s = win("222m 555p 777s 99m 99m EE".replacingOccurrences(of: "99m 99m", with: "999m"), on: "9m")
        #expect(s?.fans.contains { $0.fan == .threeConcealedPungs } == true)
        #expect(s?.fans.contains { $0.fan == .fourConcealedPungs } == false)
        let drawn = win("222m 555p 777s 999m EE", on: "9m", selfDrawn: true)
        #expect(drawn?.fans.contains { $0.fan == .fourConcealedPungs } == true)
    }

    @Test func kongCombinations() {
        let two = [ChineseMeld(.kong, f("2m"), concealed: true), ChineseMeld(.kong, f("7p"), concealed: true)]
        let s = win("345s 678s EE", on: "E", melds: two)
        #expect(s?.fans.contains { $0.fan == .twoConcealedKongs } == true)
        #expect(s?.fans.contains { $0.fan == .twoConcealedPungs } == false)
        #expect(s?.fans.contains { $0.fan == .concealedHand } == true)
        let mixed = [ChineseMeld(.kong, f("2m"), concealed: true), ChineseMeld(.kong, f("7p"))]
        let m = win("345s 678s EE", on: "E", melds: mixed)
        #expect(m?.fans.contains { $0.fan == .twoMeldedKongs } == true)
        #expect(m?.fans.contains { $0.fan == .concealedKong } == true)
    }

    @Test func waits() {
        // 12m waiting for 3m only: edge wait.
        let edge = win("12m 456p 789s 222p EE 3m", on: "3m")
        #expect(edge?.fans.contains { $0.fan == .edgeWait } == true)
        // 46m waiting for 5m only: closed wait.
        let closed = win("46m 456p 789s 222p EE 5m", on: "5m")
        #expect(closed?.fans.contains { $0.fan == .closedWait } == true)
        // 45m waits on 3m and 6m: no wait pattern.
        let open = win("45m 456p 789s 222p EE 6m", on: "6m")
        #expect(open?.fans.contains { [.edgeWait, .closedWait, .singleWait].contains($0.fan) } == false)
    }

    @Test func chowLinksAreCountedOnce() {
        // Four chows 123m 123p 456m 456p: three links at most (spanning tree), not four.
        let melds = [ChineseMeld(.chow, f("1m")), ChineseMeld(.chow, f("1p")), ChineseMeld(.chow, f("4m"))]
        let s = win("456p EE", on: "E", melds: melds)
        let links = (s?.fans ?? []).filter { [.pureDoubleChow, .mixedDoubleChow, .shortStraight, .twoTerminalChows].contains($0.fan) }
        #expect(links.reduce(0) { $0 + $1.count } == 3, "\(names(s))")
    }

    @Test func winningShapes() {
        #expect(ChineseScorer.isWinningShape(TileFace.parse("123m 456p 789s 111m 22p").counts34, melds: 0))
        #expect(!ChineseScorer.isWinningShape(TileFace.parse("123m 456p 789s 111m 23p").counts34, melds: 0))
        #expect(ChineseScorer.winningFaces(TileFace.parse("1112345678999m").counts34, melds: 0).count == 9)
        #expect(ChineseScorer.winningFaces(TileFace.parse("23m 456p 789s 111m 22p").counts34, melds: 0) == [0, 3, 10])
    }
}
