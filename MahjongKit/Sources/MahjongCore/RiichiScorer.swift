import Foundation

/// A yaku: a scoring pattern in Japanese riichi mahjong, worth a number of han.
public enum RiichiYaku: String, CaseIterable, Sendable, Identifiable {
    // One han
    case riichi, ippatsu, menzenTsumo, pinfu, tanyao, iipeikou
    case seatWind, roundWind, whiteDragon, greenDragon, redDragon
    case rinshan, chankan, haitei, houtei
    // Two han
    case doubleRiichi, chiitoitsu, chanta, sanshokuDoujun, ittsu, toitoi, sanankou, sanshokuDoukou, sankantsu, honroutou, shousangen
    // Three and six han
    case honitsu, junchan, ryanpeikou, chinitsu
    // Yakuman
    case kokushi, suuankou, daisangen, shousuushii, daisuushii, tsuuiisou, chinroutou, ryuuiisou, chuuren, suukantsu, tenhou, chiihou

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case one = "One han"
        case two = "Two han"
        case more = "Three han and more"
        case yakuman = "Yakuman"
    }

    /// name, Japanese, han with a concealed hand, han with an open hand (0 = concealed only).
    private var info: (name: String, japanese: String, closed: Int, open: Int, about: String) {
        switch self {
        case .riichi: ("Riichi", "立直", 1, 0, "Declared a ready concealed hand, staking 1,000 points.")
        case .ippatsu: ("Ippatsu", "一発", 1, 0, "Won within one turn of declaring riichi, with no call in between.")
        case .menzenTsumo: ("Concealed Self-Draw", "門前清自摸和", 1, 0, "Drew the winning tile with a concealed hand.")
        case .pinfu: ("Pinfu", "平和", 1, 0, "Four chows, a pair that is not a value tile, and a two-sided wait.")
        case .tanyao: ("All Simples", "断幺九", 1, 1, "No ones, nines, winds or dragons.")
        case .iipeikou: ("Twin Chows", "一盃口", 1, 0, "Two identical chows.")
        case .seatWind: ("Seat Wind", "自風牌", 1, 1, "A pung of your own wind.")
        case .roundWind: ("Round Wind", "場風牌", 1, 1, "A pung of the round's wind.")
        case .whiteDragon: ("White Dragon", "白", 1, 1, "A pung of white dragons.")
        case .greenDragon: ("Green Dragon", "發", 1, 1, "A pung of green dragons.")
        case .redDragon: ("Red Dragon", "中", 1, 1, "A pung of red dragons.")
        case .rinshan: ("After a Kong", "嶺上開花", 1, 1, "Won on the replacement tile for a kong.")
        case .chankan: ("Robbing a Kong", "搶槓", 1, 1, "Won on the tile another player added to a pung.")
        case .haitei: ("Last Tile Draw", "海底摸月", 1, 1, "Drew the winning tile as the last one in the wall.")
        case .houtei: ("Last Discard", "河底撈魚", 1, 1, "Won on the discard that followed the last tile.")
        case .doubleRiichi: ("Double Riichi", "ダブル立直", 2, 0, "Declared riichi on the very first turn, before any call.")
        case .chiitoitsu: ("Seven Pairs", "七対子", 2, 0, "Seven different pairs.")
        case .chanta: ("Outside Hand", "混全帯幺九", 2, 1, "Every set and the pair include a one, a nine, a wind or a dragon.")
        case .sanshokuDoujun: ("Three-Colour Chows", "三色同順", 2, 1, "The same chow in all three suits.")
        case .ittsu: ("Straight", "一気通貫", 2, 1, "1-2-3, 4-5-6 and 7-8-9 in one suit.")
        case .toitoi: ("All Pungs", "対々和", 2, 2, "Four pungs or kongs.")
        case .sanankou: ("Three Concealed Pungs", "三暗刻", 2, 2, "Three pungs made without calling.")
        case .sanshokuDoukou: ("Three-Colour Pungs", "三色同刻", 2, 2, "The same pung in all three suits.")
        case .sankantsu: ("Three Kongs", "三槓子", 2, 2, "Three kongs.")
        case .honroutou: ("All Terminals and Honors", "混老頭", 2, 2, "Only ones, nines, winds and dragons.")
        case .shousangen: ("Little Three Dragons", "小三元", 2, 2, "Pungs of two dragons and a pair of the third.")
        case .honitsu: ("Half Flush", "混一色", 3, 2, "One suit with winds or dragons.")
        case .junchan: ("Terminals in Every Set", "純全帯幺九", 3, 2, "Every set and the pair include a one or a nine.")
        case .ryanpeikou: ("Two Sets of Twin Chows", "二盃口", 3, 0, "Two different pairs of identical chows.")
        case .chinitsu: ("Full Flush", "清一色", 6, 5, "Every tile from one suit.")
        case .kokushi: ("Thirteen Orphans", "国士無双", 13, 0, "One of every one, nine, wind and dragon, with one paired.")
        case .suuankou: ("Four Concealed Pungs", "四暗刻", 13, 0, "Four pungs made without calling.")
        case .daisangen: ("Big Three Dragons", "大三元", 13, 13, "Pungs of all three dragons.")
        case .shousuushii: ("Little Four Winds", "小四喜", 13, 13, "Pungs of three winds and a pair of the fourth.")
        case .daisuushii: ("Big Four Winds", "大四喜", 13, 13, "Pungs of all four winds.")
        case .tsuuiisou: ("All Honors", "字一色", 13, 13, "Only winds and dragons.")
        case .chinroutou: ("All Terminals", "清老頭", 13, 13, "Only ones and nines.")
        case .ryuuiisou: ("All Green", "緑一色", 13, 13, "Only the green tiles: 2, 3, 4, 6 and 8 of bamboo and green dragons.")
        case .chuuren: ("Nine Gates", "九蓮宝燈", 13, 0, "1112345678999 of one suit plus one more, concealed.")
        case .suukantsu: ("Four Kongs", "四槓子", 13, 13, "Four kongs.")
        case .tenhou: ("Blessing of Heaven", "天和", 13, 0, "The dealer wins with the tiles dealt.")
        case .chiihou: ("Blessing of Earth", "地和", 13, 0, "Won on your first draw, before any call.")
        }
    }

    public var name: String { info.name }
    public var japaneseName: String { info.japanese }
    public var closedHan: Int { info.closed }
    /// Han with an open hand; 0 means the yaku needs a concealed hand.
    public var openHan: Int { info.open }
    public var summary: String { info.about }
    public var isYakuman: Bool { info.closed == 13 }
    public var group: Group {
        isYakuman ? .yakuman : info.closed == 1 ? .one : info.closed == 2 ? .two : .more
    }
}

/// Scores a completed riichi hand: its yaku in han, its fu, and from those its points.
public enum RiichiScorer {
    private static let terminals = [0, 8, 9, 17, 18, 26]
    private static let greens: Set<Int> = [19, 20, 21, 23, 25, 32]

    /// The tile a dora indicator points to: the next in its suit, wind or dragon cycle.
    public static func dora(for indicator: TileFace) -> TileFace {
        let i = indicator.index
        if i < 27 { return TileFace(index: i / 9 * 9 + (i % 9 + 1) % 9) }
        if i < 31 { return TileFace(index: 27 + (i - 27 + 1) % 4) }
        // White, green, red, and round again.
        return TileFace(index: i == 33 ? 32 : i == 32 ? 31 : 33)
    }

    /// Whether these concealed tiles, with `melds` sets already made, form a complete hand.
    public static func isWinningShape(_ counts: [Int], melds: Int) -> Bool {
        if ChineseScorer.canFormStandard(counts, need: 4 - melds) { return true }
        return melds == 0 && (isSevenPairs(counts) || ChineseScorer.isThirteenOrphans(counts))
    }

    /// Seven different pairs: four of a kind do not count as two.
    static func isSevenPairs(_ c: [Int]) -> Bool {
        c.reduce(0, +) == 14 && c.allSatisfy { $0 == 0 || $0 == 2 }
    }

    // MARK: Points

    /// The basic points of a hand, before they are multiplied for who pays.
    public static func basicPoints(han: Int, fu: Int, yakuman: Int = 0) -> Int {
        if yakuman > 0 { return 8000 * yakuman }
        switch han {
        case 13...: return 8000
        case 11...12: return 6000
        case 8...10: return 4000
        case 6...7: return 3000
        case 5: return 2000
        default: return min(2000, fu * (1 << (han + 2)))
        }
    }

    /// The name of a limit hand, if it is one.
    public static func limitName(han: Int, fu: Int, yakuman: Int = 0) -> String? {
        if yakuman > 1 { return "\(yakuman)× Yakuman" }
        if yakuman == 1 { return "Yakuman" }
        switch han {
        case 13...: return "Counted Yakuman"
        case 11...12: return "Sanbaiman"
        case 8...10: return "Baiman"
        case 6...7: return "Haneman"
        default: return basicPoints(han: han, fu: fu) == 2000 ? "Mangan" : nil
        }
    }

    private static func roundUp(_ n: Int) -> Int { (n + 99) / 100 * 100 }

    /// What each seat pays (negative) or receives for a win, before riichi sticks. `honba`
    /// adds 300 to the hand: all from the discarder, or 100 from each player on a self-draw.
    public static func payments(basic: Int, winner: Seat, dealer: Seat, loser: Seat?, honba: Int = 0) -> [Int] {
        var pay = [0, 0, 0, 0]
        if let loser {
            let amount = roundUp(basic * (winner == dealer ? 6 : 4)) + 300 * honba
            pay[loser] -= amount
            pay[winner] += amount
        } else {
            for s in 0..<4 where s != winner {
                let amount = roundUp(basic * (winner == dealer || s == dealer ? 2 : 1)) + 100 * honba
                pay[s] -= amount
                pay[winner] += amount
            }
        }
        return pay
    }

    // MARK: Scoring a hand

    private struct Group {
        var chow: Bool
        var kong: Bool
        var face: Int
        /// Made without calling. A pung finished by someone's discard is not.
        var concealed: Bool
    }

    private enum Wait { case twoSided, middle, edge, pair, pung }

    private struct Reading {
        var yaku: [RiichiYaku: Int] = [:]
        var fu = 0
        /// The sets and the pair with the fu each one adds, and the whole count line by line.
        var groups: [ScoredGroup]?
        var fuLines: [ScoreLine] = []
        var yakuman: Int { yaku.keys.filter(\.isYakuman).count }
        var han: Int { yaku.reduce(0) { $0 + $1.value } }
    }

    /// Scores a completed hand, choosing the reading worth the most. `points` is the han from
    /// yaku, which is what a hand needs at least one of; `extra` is the han from dora.
    /// Returns nil when the tiles do not form a winning hand at all.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let counts = win.concealed.counts34
        let menzen = win.melds.allSatisfy(\.concealed)
        var best: Reading?
        func consider(_ r: Reading) {
            guard let b = best else { best = r; return }
            let (a, c) = (worth(r, win), worth(b, win))
            if a > c { best = r }
        }

        if win.melds.isEmpty && ChineseScorer.isThirteenOrphans(counts) {
            var r = Reading()
            r.yaku[.kokushi] = 13
            occasion(win, into: &r, yakumanOnly: true)
            consider(r)
        }
        if win.melds.isEmpty && isSevenPairs(counts) {
            var r = Reading()
            r.fu = 25
            r.groups = ScoredGroup.pairs(counts)
            r.fuLines = [ScoreLine(name: "Seven pairs", detail: "always 25, never rounded", points: 25)]
            r.yaku[.chiitoitsu] = 2
            let tiles = (0..<34).filter { counts[$0] > 0 }
            tileYaku(tiles, hasChow: false, menzen: true, into: &r)
            if tiles.allSatisfy({ $0 >= 27 }) { r.yaku[.tsuuiisou] = 13 }
            occasion(win, into: &r, yakumanOnly: false)
            consider(r)
        }
        let made = win.melds.map { Group(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index, concealed: $0.concealed) }
        let w = win.winningTile.index
        for d in ChineseScorer.decompositions(counts, need: 4 - win.melds.count) {
            // Every way the winning tile could have completed this arrangement.
            var placements: [(Wait, Int?)] = []
            if d.pair == w { placements.append((.pair, nil)) }
            for (i, set) in d.sets.enumerated() {
                if set.chow {
                    guard (set.face...set.face + 2).contains(w) else { continue }
                    if w == set.face + 1 {
                        placements.append((.middle, i))
                    } else if (w == set.face + 2 && set.face % 9 == 0) || (w == set.face && set.face % 9 == 6) {
                        placements.append((.edge, i))
                    } else {
                        placements.append((.twoSided, i))
                    }
                } else if set.face == w {
                    placements.append((.pung, i))
                }
            }
            for (wait, index) in placements {
                let inHand = d.sets.enumerated().map { i, set in
                    Group(chow: set.chow, kong: false, face: set.face, concealed: !(wait == .pung && i == index && !win.selfDrawn))
                }
                consider(read(sets: made + inHand, pair: d.pair, wait: wait, win: win, menzen: menzen, counts: counts))
            }
        }
        guard var r = best else { return nil }

        // A yakuman stands alone: nothing else is counted with it.
        if r.yakuman > 0 { r.yaku = r.yaku.filter { $0.key.isYakuman } }
        let order = RiichiYaku.allCases
        var lines = r.yaku.sorted { order.firstIndex(of: $0.key)! < order.firstIndex(of: $1.key)! }
            .map { ScoreLine(name: $0.key.name, detail: $0.key.japaneseName, points: $0.key.isYakuman ? 13 : $0.value) }
        let yakuHan = r.yakuman > 0 ? 13 * r.yakuman : r.han
        var bonus = 0
        // Dora add to a hand that already has a yaku; they are never one themselves.
        if r.yakuman == 0 && yakuHan > 0 {
            if win.dora > 0 { lines.append(ScoreLine(name: "Dora", detail: "ドラ", points: win.dora)) }
            if win.uraDora > 0 { lines.append(ScoreLine(name: "Ura Dora", detail: "裏ドラ", points: win.uraDora)) }
            bonus = win.dora + win.uraDora
        }
        var score = HandScore(lines: lines, points: yakuHan, extra: bonus)
        score.fu = r.fu
        score.yakuman = r.yakuman
        score.reading = r.groups
        // A limit hand is paid by its name, so the fu behind it are not shown.
        score.fuLines = r.yakuman > 0 || r.fuLines.isEmpty ? nil : r.fuLines
        return score
    }

    /// What a reading is worth, for choosing between readings of the same tiles.
    private static func worth(_ r: Reading, _ win: ChineseWin) -> Int {
        if r.yakuman > 0 { return 1_000_000 * r.yakuman }
        guard r.han > 0 else { return 0 }
        return basicPoints(han: r.han + win.dora + win.uraDora, fu: r.fu) * 100 + r.han
    }

    /// Yaku for the way the hand was won.
    private static func occasion(_ win: ChineseWin, into r: inout Reading, yakumanOnly: Bool) {
        let menzen = win.melds.allSatisfy(\.concealed)
        if win.isHeavenly { r.yaku[.tenhou] = 13 }
        if win.isEarthly { r.yaku[.chiihou] = 13 }
        if yakumanOnly { return }
        if win.isDoubleRiichi { r.yaku[.doubleRiichi] = 2 } else if win.isRiichi { r.yaku[.riichi] = 1 }
        if (win.isRiichi || win.isDoubleRiichi) && win.isIppatsu { r.yaku[.ippatsu] = 1 }
        if menzen && win.selfDrawn { r.yaku[.menzenTsumo] = 1 }
        if win.selfDrawn && win.isReplacement { r.yaku[.rinshan] = 1 }
        if win.isRobbingKong { r.yaku[.chankan] = 1 }
        if win.isLastTile && !(win.selfDrawn && win.isReplacement) { r.yaku[win.selfDrawn ? .haitei : .houtei] = 1 }
    }

    /// Yaku that depend only on which tiles are in the hand.
    private static func tileYaku(_ tiles: [Int], hasChow: Bool, menzen: Bool, into r: inout Reading) {
        let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
        let honors = tiles.contains { $0 >= 27 }
        if tiles.allSatisfy({ $0 < 27 && $0 % 9 != 0 && $0 % 9 != 8 }) { r.yaku[.tanyao] = 1 }
        if suits.count == 1 {
            if honors { r.yaku[.honitsu] = menzen ? 3 : 2 } else { r.yaku[.chinitsu] = menzen ? 6 : 5 }
        }
        if !hasChow && tiles.allSatisfy({ $0 >= 27 || terminals.contains($0) }) && honors && !suits.isEmpty {
            r.yaku[.honroutou] = 2
        }
    }

    private static func read(sets: [Group], pair: Int, wait: Wait, win: ChineseWin, menzen: Bool, counts: [Int]) -> Reading {
        var r = Reading()
        let chows = sets.filter(\.chow).map(\.face).sorted()
        let pungs = sets.filter { !$0.chow }
        var tiles = [pair]
        for s in sets { tiles += s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face] }
        func isValue(_ t: Int) -> Bool { t >= 31 || t == 27 + win.seatWind.rawValue || t == 27 + win.prevalentWind.rawValue }
        func outside(_ t: Int) -> Bool { t >= 27 || terminals.contains(t) }

        // Yakuman.
        let hidden = pungs.filter(\.concealed).count
        if hidden == 4 { r.yaku[.suuankou] = 13 }
        if pungs.filter({ $0.face >= 31 }).count == 3 { r.yaku[.daisangen] = 13 }
        let windPungs = pungs.filter { (27...30).contains($0.face) }.count
        if windPungs == 4 { r.yaku[.daisuushii] = 13 } else if windPungs == 3 && (27...30).contains(pair) { r.yaku[.shousuushii] = 13 }
        if tiles.allSatisfy({ $0 >= 27 }) { r.yaku[.tsuuiisou] = 13 }
        if tiles.allSatisfy(terminals.contains) { r.yaku[.chinroutou] = 13 }
        if tiles.allSatisfy(greens.contains) { r.yaku[.ryuuiisou] = 13 }
        if pungs.filter(\.kong).count == 4 { r.yaku[.suukantsu] = 13 }
        if menzen && win.melds.isEmpty, let suit = Set(tiles.map { $0 / 9 }).first, tiles.allSatisfy({ $0 < 27 && $0 / 9 == suit }) {
            let c = Array(counts[suit * 9..<suit * 9 + 9])
            if zip(c, [3, 1, 1, 1, 1, 1, 1, 1, 3]).allSatisfy({ $0 >= $1 }) { r.yaku[.chuuren] = 13 }
        }
        occasion(win, into: &r, yakumanOnly: false)

        // Fu.
        let isPinfu = menzen && pungs.isEmpty && !isValue(pair) && wait == .twoSided
        var fu = 20
        var counted = [ScoreLine(name: "A winning hand", detail: "every hand starts with 20", points: 20)]
        func add(_ name: String, _ detail: String, _ n: Int) {
            fu += n
            counted.append(ScoreLine(name: name, detail: detail, points: n))
        }
        var groups: [ScoredGroup] = []
        // The sets on the table come first in `sets`, in the order they were made.
        for (i, p) in sets.enumerated() {
            var v = 0
            if !p.chow {
                v = outside(p.face) ? 4 : 2
                if p.concealed { v *= 2 }
                if p.kong { v *= 4 }
                add("\(p.kong ? "Kong" : "Pung") of \(TileFace(index: p.face).name())", p.concealed ? "concealed" : "open", v)
            }
            groups.append(.set(chow: p.chow, kong: p.kong, face: p.face, melded: i < win.melds.count, concealed: p.concealed, value: v))
        }
        var pairFu = 0
        if pair >= 31 { pairFu += 2 }
        if pair == 27 + win.seatWind.rawValue { pairFu += 2 }
        if pair == 27 + win.prevalentWind.rawValue { pairFu += 2 }
        if pairFu > 0 { add("Pair of \(TileFace(index: pair).name())", pairFu == 4 ? "seat wind and round wind" : "a scoring pair", pairFu) }
        groups.append(.pair(pair, value: pairFu))
        if wait == .middle { add("Middle wait", "the tile inside a chow", 2) }
        if wait == .edge { add("Edge wait", "the 3 beside 1-2, or the 7 beside 8-9", 2) }
        if wait == .pair { add("Pair wait", "the tile that finished the pair", 2) }
        if win.selfDrawn && !isPinfu { add("Self-drawn", "the winning tile came from the wall", 2) }
        if menzen && !win.selfDrawn { add("Concealed hand won on a discard", "", 10) }
        // An open hand with nothing to add still counts thirty.
        if !menzen && fu == 20 { add("Open hand with nothing to add", "counts 30", 10) }
        r.fu = (fu + 9) / 10 * 10
        if r.fu != fu { counted.append(ScoreLine(name: "Rounded up to the next ten", detail: "", points: r.fu - fu)) }
        r.groups = groups
        r.fuLines = counted

        // Ordinary yaku.
        if isPinfu { r.yaku[.pinfu] = 1 }
        tileYaku(tiles, hasChow: !chows.isEmpty, menzen: menzen, into: &r)
        if menzen {
            var pairsOfChows = 0
            var i = 0
            while i < chows.count - 1 {
                if chows[i] == chows[i + 1] { pairsOfChows += 1; i += 2 } else { i += 1 }
            }
            if pairsOfChows == 2 { r.yaku[.ryanpeikou] = 3 } else if pairsOfChows == 1 { r.yaku[.iipeikou] = 1 }
        }
        for p in pungs {
            switch p.face {
            case 33: r.yaku[.whiteDragon] = 1
            case 32: r.yaku[.greenDragon] = 1
            case 31: r.yaku[.redDragon] = 1
            default: break
            }
            if p.face == 27 + win.seatWind.rawValue { r.yaku[.seatWind] = 1 }
            if p.face == 27 + win.prevalentWind.rawValue { r.yaku[.roundWind] = 1 }
        }
        if pungs.filter({ $0.face >= 31 }).count == 2 && pair >= 31 { r.yaku[.shousangen] = 2 }
        if pungs.count == 4 { r.yaku[.toitoi] = 2 }
        if hidden == 3 { r.yaku[.sanankou] = 2 }
        if pungs.filter(\.kong).count == 3 { r.yaku[.sankantsu] = 2 }
        for rank in 0..<9 {
            if (0..<3).allSatisfy({ chows.contains($0 * 9 + rank) }) { r.yaku[.sanshokuDoujun] = menzen ? 2 : 1 }
            if (0..<3).allSatisfy({ s in pungs.contains { $0.face == s * 9 + rank } }) { r.yaku[.sanshokuDoukou] = 2 }
        }
        for suit in 0..<3 where [0, 3, 6].allSatisfy({ chows.contains(suit * 9 + $0) }) {
            r.yaku[.ittsu] = menzen ? 2 : 1
        }
        // Every set and the pair touches a terminal or an honor, with at least one chow.
        let groupsOutside = sets.allSatisfy { $0.chow ? ($0.face % 9 == 0 || $0.face % 9 == 6) : outside($0.face) } && outside(pair)
        if groupsOutside && !chows.isEmpty {
            if tiles.contains(where: { $0 >= 27 }) { r.yaku[.chanta] = menzen ? 2 : 1 } else { r.yaku[.junchan] = menzen ? 3 : 2 }
        }
        return r
    }
}
