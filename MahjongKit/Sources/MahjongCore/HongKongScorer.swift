import Foundation

/// A scoring element in Hong Kong mahjong, worth a number of faan.
public enum HongKongFaan: String, CaseIterable, Sendable, Identifiable {
    // The hand
    case commonHand, allInTriplets, mixedOneSuit, allOneSuit, mixedOrphans, smallDragons, greatDragons, smallWinds, sevenPairs
    // Limit hands
    case allHonors, selfTriplets, orphans, nineGates, greatWinds, allKongs, thirteenOrphans
    // Winds and dragons
    case seatWind, prevailingWind, redDragon, greenDragon, whiteDragon
    // Flowers and seasons
    case noFlowers, ownFlower, ownSeason, allFlowers, allSeasons
    // How the hand was won
    case selfPick, concealedHand, robbingKong, lastCatch, winByKong, winByDoubleKong, heavenlyHand, earthlyHand

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case hand = "The hand"
        case limit = "Limit hands"
        case honors = "Winds and dragons"
        case flowers = "Flowers and seasons"
        case winning = "How the hand is won"
    }

    private var info: (name: String, chinese: String, faan: Int, group: Group, about: String) {
        switch self {
        case .commonHand: ("Common Hand", "平糊", 1, .hand, "All four sets are chows.")
        case .allInTriplets: ("All in Triplets", "對對糊", 3, .hand, "All four sets are pungs or kongs.")
        case .mixedOneSuit: ("Mixed One Suit", "混一色", 3, .hand, "One suit together with winds or dragons.")
        case .allOneSuit: ("All One Suit", "清一色", 7, .hand, "Every tile is from the same suit.")
        case .mixedOrphans: ("Mixed Orphans", "花幺九", 1, .hand, "Pungs of ones, nines, winds and dragons only. Scored on top of All in Triplets.")
        case .smallDragons: ("Small Dragons", "小三元", 5, .hand, "Pungs of two dragons and a pair of the third. The dragon pungs score as well.")
        case .greatDragons: ("Great Dragons", "大三元", 8, .hand, "Pungs of all three dragons. The dragon pungs score as well.")
        case .smallWinds: ("Small Winds", "小四喜", 6, .hand, "Pungs of three winds and a pair of the fourth.")
        case .sevenPairs: ("Seven Pairs", "七對子", 4, .hand, "Seven pairs. Only when the match is dealt with seven pairs switched on.")
        case .allHonors: ("All Honor Tiles", "字一色", 10, .limit, "Nothing but winds and dragons.")
        case .selfTriplets: ("Self Triplets", "四暗刻", 10, .limit, "Four concealed pungs or kongs. A discard may only complete the pair.")
        case .orphans: ("Orphans", "么九", 10, .limit, "Pungs of ones and nines only.")
        case .nineGates: ("Nine Gates", "九子連環", 10, .limit, "1112345678999 of one suit, concealed, plus any tile of that suit.")
        case .greatWinds: ("Great Winds", "大四喜", 13, .limit, "Pungs of all four winds.")
        case .allKongs: ("All Kongs", "十八羅漢", 13, .limit, "Four kongs and a pair.")
        case .thirteenOrphans: ("Thirteen Orphans", "十三么", 13, .limit, "One of every one, nine, wind and dragon, with one of them paired.")
        case .seatWind: ("Seat Wind", "門風", 1, .honors, "A pung of your own wind.")
        case .prevailingWind: ("Prevailing Wind", "圈風", 1, .honors, "A pung of the round's wind. If it is also your seat wind, both score.")
        case .redDragon: ("Red Dragon", "紅中", 1, .honors, "A pung of red dragons.")
        case .greenDragon: ("Green Dragon", "發財", 1, .honors, "A pung of green dragons.")
        case .whiteDragon: ("White Dragon", "白板", 1, .honors, "A pung of white dragons.")
        case .noFlowers: ("No Flowers", "无花", 1, .flowers, "You drew no flower or season.")
        case .ownFlower: ("Flower of Own Wind", "正花", 1, .flowers, "The flower numbered for your seat: 1 East, 2 South, 3 West, 4 North.")
        case .ownSeason: ("Season of Own Wind", "正花", 1, .flowers, "The season numbered for your seat.")
        case .allFlowers: ("All Flowers", "一台花", 2, .flowers, "All four flowers. Replaces Flower of Own Wind.")
        case .allSeasons: ("All Seasons", "一台花", 2, .flowers, "All four seasons. Replaces Season of Own Wind.")
        case .selfPick: ("Self-Pick", "自摸", 1, .winning, "You drew the winning tile yourself.")
        case .concealedHand: ("Concealed Hand", "門前清", 1, .winning, "No set was claimed from a discard before going out.")
        case .robbingKong: ("Robbing the Kong", "搶槓", 1, .winning, "Going out on the tile another player adds to a pung.")
        case .lastCatch: ("Win by Last Catch", "海底撈月", 1, .winning, "Going out on the last tile of the wall or the discard that follows it.")
        case .winByKong: ("Win by Kong", "槓上開花", 1, .winning, "Going out on the replacement tile for a kong or a flower.")
        case .winByDoubleKong: ("Win by Double Kong", "槓上槓", 8, .winning, "Going out on the replacement for a kong that was itself made with a replacement tile.")
        case .heavenlyHand: ("Heavenly Hand", "天糊", 13, .winning, "East goes out with the tiles dealt.")
        case .earthlyHand: ("Earthly Hand", "地糊", 13, .winning, "Going out on East's very first discard.")
        }
    }

    public var name: String { info.name }
    public var chineseName: String { info.chinese }
    public var faan: Int { info.faan }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a completed Hong Kong hand in faan.
///
/// The values follow the commonly played table: the faan for every element that applies are
/// added together, a hand needs 3 faan to go out, and no hand counts for more than the limit.
/// A limit hand scores its own faan and those for how it was won, but nothing for winds,
/// dragons or flowers.
public enum HongKongScorer {
    /// Faan needed to go out.
    public static let minimumFaan = 3
    /// The most faan a hand can count for.
    public static let limit = 10

    /// What a hand of this many faan is worth before it is settled between the players (the
    /// "half spicy" table: doubling for each faan up to four, then every two).
    public static func basePoints(faan: Int) -> Int {
        let f = max(0, min(faan, 13))
        if f <= 4 { return 1 << f }
        let doubled = 16 << ((f - 4) / 2)
        return (f - 4) % 2 == 0 ? doubled : doubled * 3 / 2
    }

    /// Whether these concealed tiles, with `melds` sets already made, form a complete hand.
    public static func isWinningShape(_ counts: [Int], melds: Int, sevenPairs: Bool = false) -> Bool {
        if ChineseScorer.canFormStandard(counts, need: 4 - melds) { return true }
        return melds == 0 && (ChineseScorer.isThirteenOrphans(counts) || (sevenPairs && ChineseScorer.isSevenPairs(counts)))
    }

    private struct SetItem {
        var chow: Bool
        var kong: Bool
        var face: Int
        var concealed: Bool
    }

    /// Scores a completed hand, choosing the reading of the tiles that is worth the most.
    /// Returns nil when the tiles do not form a winning hand at all.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let counts = win.concealed.counts34
        var best: [HongKongFaan: Int]?
        var bestReading: [ScoredGroup]?
        func consider(_ bag: [HongKongFaan: Int], _ reading: [ScoredGroup]? = nil) {
            if best == nil || total(bag) > total(best!) { best = bag; bestReading = reading }
        }
        if win.melds.isEmpty && ChineseScorer.isThirteenOrphans(counts) {
            var bag: [HongKongFaan: Int] = [.thirteenOrphans: 1]
            winningFaan(win, strictlyConcealed: true, into: &bag)
            consider(bag)
        }
        if win.melds.isEmpty && win.allowsSevenPairs && ChineseScorer.isSevenPairs(counts) {
            // Seven pairs stack with the one-suit hands, and all honors makes it a limit hand.
            let tiles = (0..<34).filter { counts[$0] > 0 }
            let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
            var bag: [HongKongFaan: Int] = [:]
            if suits.isEmpty {
                bag[.allHonors] = 1
            } else {
                bag[.sevenPairs] = 1
                if suits.count == 1 { bag[tiles.contains { $0 >= 27 } ? .mixedOneSuit : .allOneSuit] = 1 }
                flowerFaan(win, into: &bag)
            }
            winningFaan(win, strictlyConcealed: true, into: &bag)
            consider(bag, ScoredGroup.pairs(counts))
        }
        let made = win.melds.map { SetItem(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index, concealed: $0.concealed) }
        let w = win.winningTile.index
        for d in ChineseScorer.decompositions(counts, need: 4 - win.melds.count) {
            // A discard completes one group. If it can be the pair or part of a chow, every
            // pung in the hand was drawn; otherwise the pung it finished counts as claimed.
            let elsewhere = d.pair == w || d.sets.contains { $0.chow && ($0.face...$0.face + 2).contains(w) }
            var opened = false
            let inHand = d.sets.map { set -> SetItem in
                var concealed = true
                if !win.selfDrawn && !elsewhere && !set.chow && set.face == w && !opened {
                    concealed = false
                    opened = true
                }
                return SetItem(chow: set.chow, kong: false, face: set.face, concealed: concealed)
            }
            consider(evaluate(sets: made + inHand, pair: d.pair, win: win, counts: counts),
                     ScoredGroup.made(win.melds) + inHand.map { .set(chow: $0.chow, face: $0.face, concealed: $0.concealed) } + [.pair(d.pair)])
        }
        guard let bag = best else { return nil }
        let order = HongKongFaan.allCases
        var lines = bag.sorted { (order.firstIndex(of: $0.key)!) < (order.firstIndex(of: $1.key)!) }
            .sorted { $0.key.faan * $0.value > $1.key.faan * $1.value }
            .map { ScoreLine(name: $0.value > 1 ? "\($0.key.name) ×\($0.value)" : $0.key.name, detail: $0.key.chineseName, points: $0.key.faan * $0.value) }
        let sum = total(bag)
        if sum > limit {
            lines.append(ScoreLine(name: "Limit", detail: "No hand counts for more than \(limit) faan", points: limit - sum))
        }
        var score = HandScore(lines: lines, points: min(sum, limit))
        score.reading = bestReading
        return score
    }

    private static func total(_ bag: [HongKongFaan: Int]) -> Int { bag.reduce(0) { $0 + $1.key.faan * $1.value } }

    private static func evaluate(sets: [SetItem], pair: Int, win: ChineseWin, counts: [Int]) -> [HongKongFaan: Int] {
        var bag: [HongKongFaan: Int] = [:]
        let pungs = sets.filter { !$0.chow }
        var tiles = [pair]
        for s in sets { tiles += s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face] }
        let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
        let hasHonors = tiles.contains { $0 >= 27 }
        func isTerminal(_ t: Int) -> Bool { t < 27 && (t % 9 == 0 || t % 9 == 8) }
        let winds = pungs.filter { (27...30).contains($0.face) }.count
        let dragons = pungs.filter { $0.face >= 31 }.count

        // Limit hands: only the most valuable one counts.
        var limits: [HongKongFaan] = []
        if winds == 4 { limits.append(.greatWinds) }
        if sets.count == 4 && sets.allSatisfy(\.kong) { limits.append(.allKongs) }
        if suits.isEmpty { limits.append(.allHonors) }
        if pungs.count == 4 && tiles.allSatisfy(isTerminal) { limits.append(.orphans) }
        if pungs.count == 4 && pungs.allSatisfy(\.concealed) { limits.append(.selfTriplets) }
        if isNineGates(win, counts: counts) { limits.append(.nineGates) }
        if let top = limits.max(by: { $0.faan < $1.faan }) {
            bag[top] = 1
            winningFaan(win, strictlyConcealed: top == .selfTriplets || top == .nineGates, into: &bag)
            return bag
        }

        if pungs.isEmpty { bag[.commonHand] = 1 }
        if pungs.count == 4 {
            bag[.allInTriplets] = 1
            if tiles.allSatisfy({ $0 >= 27 || isTerminal($0) }) { bag[.mixedOrphans] = 1 }
        }
        if suits.count == 1 { bag[hasHonors ? .mixedOneSuit : .allOneSuit] = 1 }
        if dragons == 3 { bag[.greatDragons] = 1 } else if dragons == 2 && pair >= 31 { bag[.smallDragons] = 1 }
        if winds == 3 && (27...30).contains(pair) { bag[.smallWinds] = 1 }

        for p in pungs {
            switch p.face {
            case 31: bag[.redDragon] = 1
            case 32: bag[.greenDragon] = 1
            case 33: bag[.whiteDragon] = 1
            case 27...30:
                if p.face - 27 == win.seatWind.rawValue { bag[.seatWind] = 1 }
                if p.face - 27 == win.prevalentWind.rawValue { bag[.prevailingWind] = 1 }
            default: break
            }
        }

        flowerFaan(win, into: &bag)
        winningFaan(win, strictlyConcealed: false, into: &bag)
        return bag
    }

    /// Faan for the flowers and seasons set aside, or for having none.
    private static func flowerFaan(_ win: ChineseWin, into bag: inout [HongKongFaan: Int]) {
        let flowers = win.flowerTiles.filter { (34...37).contains($0.index) }.map { $0.index - 34 }
        let seasons = win.flowerTiles.filter { (38...41).contains($0.index) }.map { $0.index - 38 }
        if win.flowerTiles.isEmpty && win.flowers == 0 { bag[.noFlowers] = 1 }
        if flowers.count == 4 { bag[.allFlowers] = 1 } else if flowers.contains(win.seatWind.rawValue) { bag[.ownFlower] = 1 }
        if seasons.count == 4 { bag[.allSeasons] = 1 } else if seasons.contains(win.seatWind.rawValue) { bag[.ownSeason] = 1 }
    }

    /// Faan for the way the hand was won, which count for limit hands too.
    private static func winningFaan(_ win: ChineseWin, strictlyConcealed: Bool, into bag: inout [HongKongFaan: Int]) {
        if win.isHeavenly { bag[.heavenlyHand] = 1 }
        if win.isEarthly { bag[.earthlyHand] = 1 }
        if win.selfDrawn { bag[.selfPick] = 1 }
        // A hand that has to be concealed anyway gets nothing extra for being so.
        if !strictlyConcealed && win.melds.allSatisfy(\.concealed) { bag[.concealedHand] = 1 }
        if win.isRobbingKong { bag[.robbingKong] = 1 }
        if win.isLastTile { bag[.lastCatch] = 1 }
        if win.selfDrawn && win.isDoubleKong {
            bag[.winByDoubleKong] = 1
        } else if win.selfDrawn && (win.isReplacement || win.isFlowerReplacement) {
            bag[.winByKong] = 1
        }
    }

    /// 1112345678999 of one suit, all concealed, plus one more tile of that suit. A discard
    /// may only supply the extra tile.
    private static func isNineGates(_ win: ChineseWin, counts: [Int]) -> Bool {
        guard win.melds.isEmpty, counts.reduce(0, +) == 14 else { return false }
        let pattern = [3, 1, 1, 1, 1, 1, 1, 1, 3]
        for suit in 0..<3 {
            let c = Array(counts[suit * 9..<suit * 9 + 9])
            guard c.reduce(0, +) == 14, zip(c, pattern).allSatisfy({ $0 >= $1 }) else { continue }
            if win.selfDrawn { return true }
            // Taking the winning tile away must leave the thirteen-tile pattern exactly.
            let w = win.winningTile.index
            guard w / 9 == suit else { return false }
            var before = c
            before[w % 9] -= 1
            return before == pattern
        }
        return false
    }
}
