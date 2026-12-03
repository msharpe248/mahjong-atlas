import Foundation

/// A scoring element in Taiwanese sixteen-tile mahjong, worth a number of tai.
public enum TaiwaneseTai: String, CaseIterable, Sendable, Identifiable {
    // The dealer
    case dealer, dealerStreak
    // How the hand was won
    case concealed, selfDraw, concealedSelfDraw, allFromOthers, singleWait
    case winOnKong, robbingKong, lastTileDraw, lastDiscard, heavenlyHand, earthlyHand
    case heavenlyReady, earthlyReady, sevenFlowers, eightFlowers
    // Winds, dragons and flowers
    case roundWind, seatWind, dragon, ownFlower, flowerSet
    // The hand
    case plainHand, threeConcealed, fourConcealed, fiveConcealed, allTriplets
    case mixedOneSuit, pureOneSuit, allHonors, littleDragons, bigDragons, littleWinds, bigWinds

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case dealer = "The dealer"
        case winning = "How the hand is won"
        case honors = "Winds, dragons and flowers"
        case hand = "The hand"
    }

    private var info: (name: String, chinese: String, tai: Int, group: Group, about: String) {
        switch self {
        case .dealer: ("Dealer", "莊家", 1, .dealer, "Added when the dealer wins, and paid by the dealer to anyone else who wins.")
        case .dealerStreak: ("Dealer Streak", "連莊", 2, .dealer, "Two more for each hand in a row the dealer has kept the deal, on the same terms as Dealer.")
        case .concealed: ("Concealed Hand", "門清", 1, .winning, "No set was claimed from a discard before going out.")
        case .selfDraw: ("Self-Draw", "自摸", 1, .winning, "You drew the winning tile yourself.")
        case .concealedSelfDraw: ("Concealed Self-Draw", "不求", 3, .winning, "A concealed hand won by self-draw. Replaces the two above.")
        case .allFromOthers: ("All From Others", "全求", 2, .winning, "All five sets claimed from discards, and the last tile too.")
        case .singleWait: ("Single Wait", "獨聽", 1, .winning, "Only one kind of tile could have finished the hand.")
        case .winOnKong: ("Win on a Kong", "槓上開花", 1, .winning, "Going out on the replacement tile for a kong. Self-Draw counts as well.")
        case .robbingKong: ("Robbing the Kong", "搶槓", 1, .winning, "Going out on the tile another player adds to a pung.")
        case .lastTileDraw: ("Last Tile from the Wall", "海底撈月", 1, .winning, "Drawing the winning tile as the last one played. Self-Draw counts as well.")
        case .lastDiscard: ("Last Discard", "河底撈魚", 1, .winning, "Going out on the discard that follows the last tile.")
        case .heavenlyHand: ("Heavenly Hand", "天胡", 32, .winning, "The dealer goes out with the tiles dealt.")
        case .earthlyHand: ("Earthly Hand", "地胡", 16, .winning, "Going out on the dealer's very first discard.")
        case .heavenlyReady: ("Heavenly Ready", "天聽", 16, .winning, "The dealer declared a ready hand with the very first discard, and went on to win.")
        case .earthlyReady: ("Earthly Ready", "地聽", 8, .winning, "Another player declared a ready hand with their first discard, before anyone had called, and went on to win.")
        case .sevenFlowers: ("Seven Flowers Take One", "七搶一", 8, .winning, "Holding seven of the eight flowers wins at once from the player who holds the eighth.")
        case .eightFlowers: ("Eight Flowers", "八仙過海", 8, .winning, "Holding all eight flowers wins at once, paid by everyone.")
        case .roundWind: ("Round Wind", "圈風", 1, .honors, "A pung of the round's wind.")
        case .seatWind: ("Seat Wind", "門風", 1, .honors, "A pung of your own wind. If it is also the round wind, both count.")
        case .dragon: ("Dragon", "三元牌", 1, .honors, "Each pung of dragons.")
        case .ownFlower: ("Own Flower", "正花", 1, .honors, "Each flower or season numbered for your seat: 1 East, 2 South, 3 West, 4 North.")
        case .flowerSet: ("Flower Set", "花槓", 2, .honors, "All four flowers, or all four seasons. Your own flower in the set still counts.")
        case .plainHand: ("Plain Hand", "平胡", 2, .hand, "Five chows and a pair with no honors and no flowers, won on a discard with a two-sided wait.")
        case .threeConcealed: ("Three Concealed Triplets", "三暗刻", 2, .hand, "Three pungs made without claiming.")
        case .fourConcealed: ("Four Concealed Triplets", "四暗刻", 5, .hand, "Four pungs made without claiming.")
        case .fiveConcealed: ("Five Concealed Triplets", "五暗刻", 8, .hand, "Five pungs made without claiming.")
        case .allTriplets: ("All Triplets", "碰碰胡", 4, .hand, "Five pungs or kongs and a pair.")
        case .mixedOneSuit: ("Mixed One Suit", "混一色", 4, .hand, "One suit together with winds or dragons.")
        case .pureOneSuit: ("Pure One Suit", "清一色", 8, .hand, "Every tile is from the same suit.")
        case .allHonors: ("All Honors", "字一色", 16, .hand, "Nothing but winds and dragons. Replaces All Triplets.")
        case .littleDragons: ("Little Dragons", "小三元", 4, .hand, "Pungs of two dragons and a pair of the third. The dragon pungs do not count again.")
        case .bigDragons: ("Big Dragons", "大三元", 8, .hand, "Pungs of all three dragons. The dragon pungs do not count again.")
        case .littleWinds: ("Little Four Winds", "小四喜", 8, .hand, "Pungs of three winds and a pair of the fourth. Seat and round wind still count.")
        case .bigWinds: ("Big Four Winds", "大四喜", 16, .hand, "Pungs of all four winds. Seat and round wind do not count again.")
        }
    }

    public var name: String { info.name }
    public var chineseName: String { info.chinese }
    public var tai: Int { info.tai }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a completed Taiwanese sixteen-tile hand in tai.
///
/// A hand is five sets and a pair. The tai for every element that applies are added together;
/// there is no minimum to go out and no limit. Winning on seven or eight flowers is settled by
/// the game itself, since it needs no finished hand.
public enum TaiwaneseScorer {
    /// What every payer adds to the tai: the base stake, with one tai worth 1.
    public static let base = 3

    /// Whether these concealed tiles, with `melds` sets already made, form a complete hand.
    public static func isWinningShape(_ counts: [Int], melds: Int) -> Bool {
        ChineseScorer.canFormStandard(counts, need: 5 - melds)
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
        let w = win.winningTile.index
        // How many kinds of tile would have finished the hand.
        var before = counts
        before[w] -= 1
        let waits = (0..<34).filter { t in
            guard before[t] < 4 else { return false }
            var c = before
            c[t] += 1
            return isWinningShape(c, melds: win.melds.count)
        }.count

        let made = win.melds.map { SetItem(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index, concealed: $0.concealed) }
        var best: [TaiwaneseTai: Int]?
        var bestReading: [ScoredGroup]?
        for d in ChineseScorer.decompositions(counts, need: 5 - win.melds.count) {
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
            // The winning tile sat at the open end of a run that could also have been
            // finished at its other end.
            let twoSided = d.sets.contains { $0.chow && (($0.face == w && $0.face % 9 <= 5) || ($0.face + 2 == w && $0.face % 9 >= 1)) }
            let bag = evaluate(sets: made + inHand, pair: d.pair, win: win, waits: waits, twoSided: twoSided)
            if best == nil || total(bag) > total(best!) {
                best = bag
                bestReading = ScoredGroup.made(win.melds) + inHand.map { .set(chow: $0.chow, face: $0.face, concealed: $0.concealed) } + [.pair(d.pair)]
            }
        }
        guard let bag = best else { return nil }
        let order = TaiwaneseTai.allCases
        let lines = bag.sorted { order.firstIndex(of: $0.key)! < order.firstIndex(of: $1.key)! }
            .sorted { $0.key.tai * $0.value > $1.key.tai * $1.value }
            .map { ScoreLine(name: $0.value > 1 ? "\($0.key.name) ×\($0.value)" : $0.key.name, detail: $0.key.chineseName, points: $0.key.tai * $0.value) }
        var score = HandScore(lines: lines, points: total(bag))
        score.reading = bestReading
        return score
    }

    private static func total(_ bag: [TaiwaneseTai: Int]) -> Int { bag.reduce(0) { $0 + $1.key.tai * $1.value } }

    private static func evaluate(sets: [SetItem], pair: Int, win: ChineseWin, waits: Int, twoSided: Bool) -> [TaiwaneseTai: Int] {
        var bag: [TaiwaneseTai: Int] = [:]
        let pungs = sets.filter { !$0.chow }
        var tiles = [pair]
        for s in sets { tiles += s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face] }
        let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
        let hasHonors = tiles.contains { $0 >= 27 }
        let winds = pungs.filter { (27...30).contains($0.face) }.count
        let dragons = pungs.filter { $0.face >= 31 }.count
        let concealedHand = win.melds.allSatisfy(\.concealed)
        let allExposed = win.melds.count == 5 && win.melds.allSatisfy { !$0.concealed }

        // The dealer.
        if win.isDealer {
            bag[.dealer] = 1
            if win.dealerStreak > 0 { bag[.dealerStreak] = win.dealerStreak }
        }

        // How the hand was won.
        if win.isHeavenly { bag[.heavenlyHand] = 1 }
        if win.isEarthly { bag[.earthlyHand] = 1 }
        // A ready hand declared with the first discard.
        if win.isRiichi { bag[win.isDealer ? .heavenlyReady : .earthlyReady] = 1 }
        if concealedHand && win.selfDrawn {
            bag[.concealedSelfDraw] = 1
        } else {
            if concealedHand { bag[.concealed] = 1 }
            if win.selfDrawn { bag[.selfDraw] = 1 }
        }
        if allExposed && !win.selfDrawn {
            bag[.allFromOthers] = 1
        } else if waits == 1 {
            bag[.singleWait] = 1
        }
        if win.selfDrawn && win.isReplacement { bag[.winOnKong] = 1 }
        if win.isRobbingKong { bag[.robbingKong] = 1 }
        if win.isLastTile { bag[win.selfDrawn ? .lastTileDraw : .lastDiscard] = 1 }

        // Winds, dragons and flowers.
        if dragons == 3 {
            bag[.bigDragons] = 1
        } else if dragons == 2 && pair >= 31 {
            bag[.littleDragons] = 1
        } else if dragons > 0 {
            bag[.dragon] = dragons
        }
        if winds == 4 {
            bag[.bigWinds] = 1
        } else {
            if winds == 3 && (27...30).contains(pair) { bag[.littleWinds] = 1 }
            if pungs.contains(where: { $0.face == 27 + win.prevalentWind.rawValue }) { bag[.roundWind] = 1 }
            if pungs.contains(where: { $0.face == 27 + win.seatWind.rawValue }) { bag[.seatWind] = 1 }
        }
        let flowers = win.flowerTiles.filter { (34...37).contains($0.index) }.map { $0.index - 34 }
        let seasons = win.flowerTiles.filter { (38...41).contains($0.index) }.map { $0.index - 38 }
        let own = (flowers + seasons).filter { $0 == win.seatWind.rawValue }.count
        if own > 0 { bag[.ownFlower] = own }
        let fullSets = (flowers.count == 4 ? 1 : 0) + (seasons.count == 4 ? 1 : 0)
        if fullSets > 0 { bag[.flowerSet] = fullSets }

        // The hand itself.
        let hidden = pungs.filter(\.concealed).count
        if hidden >= 5 { bag[.fiveConcealed] = 1 } else if hidden == 4 { bag[.fourConcealed] = 1 } else if hidden == 3 { bag[.threeConcealed] = 1 }
        if suits.isEmpty {
            bag[.allHonors] = 1
        } else {
            if pungs.count == 5 { bag[.allTriplets] = 1 }
            if suits.count == 1 { bag[hasHonors ? .mixedOneSuit : .pureOneSuit] = 1 }
        }
        if pungs.isEmpty && !hasHonors && win.flowerTiles.isEmpty && win.flowers == 0 && !win.selfDrawn && waits >= 2 && twoSided {
            bag[.plainHand] = 1
        }
        return bag
    }

    /// The extra tai the dealer brings to a hand: one, and two more for each hand in a row
    /// the deal has been kept.
    public static func dealerTai(streak: Int) -> Int { 1 + 2 * max(0, streak) }
}
