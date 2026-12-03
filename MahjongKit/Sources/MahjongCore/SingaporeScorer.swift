import Foundation

/// A scoring element in Singaporean mahjong, worth a number of tai. Each tai doubles the hand.
public enum SingaporeTai: String, CaseIterable, Sendable, Identifiable {
    // The hand
    case chicken, allChows, pingHu, allPungs, sevenPairs, halfColor, fullColor, halfTerminals, allTerminals, thirteenWonders
    case smallDragons, bigDragons, smallWinds, bigWinds
    // Winds and dragons
    case dragon, prevailingWind, seatWind
    // Bonus tiles
    case animal, animalSet, ownFlower, flowerSet, seasonSet, sevenFlowers, eightFlowers
    // How the hand was won
    case replacement, lastTile, robbingKong

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case hand = "The hand"
        case honors = "Winds and dragons"
        case bonus = "Flowers and animals"
        case winning = "How the hand is won"
    }

    private var info: (name: String, chinese: String, tai: Int, group: Group, about: String) {
        switch self {
        case .chicken: ("Chicken Hand", "鸡胡", 0, .hand, "A complete hand that fits no pattern. It needs a tai from somewhere else to go out.")
        case .allChows: ("All Chows", "臭平胡", 1, .hand, "Four chows and a pair that is not a dragon, your wind or the round's wind. Won on a discard, the hand must have been waiting for more than one tile.")
        case .pingHu: ("Ping Hu", "平胡", 4, .hand, "An All Chows hand with no flower or animal set aside.")
        case .sevenPairs: ("Seven Pairs", "七对", 0, .hand, "Only when that rule is played. The pairs score nothing themselves, so the tai must come from elsewhere.")
        case .allPungs: ("All Pungs", "碰碰胡", 2, .hand, "Four pungs or kongs and a pair.")
        case .halfColor: ("Half Colour", "混一色", 2, .hand, "One suit together with winds or dragons.")
        case .fullColor: ("Full Colour", "清一色", 4, .hand, "Every tile from one suit, or nothing but winds and dragons.")
        case .halfTerminals: ("Half Terminals", "混幺九", 2, .hand, "Pungs of ones, nines, winds and dragons only.")
        case .allTerminals: ("All Terminals", "清幺九", 9, .hand, "Pungs of ones and nines only.")
        case .thirteenWonders: ("Thirteen Wonders", "十三幺", 8, .hand, "One of every one, nine, wind and dragon, with one paired. Always paid as if self-drawn.")
        case .smallDragons: ("Small Three Dragons", "小三元", 1, .hand, "Pungs of two dragons and a pair of the third: one more on top of the two dragon pungs.")
        case .bigDragons: ("All Dragons", "大三元", 7, .hand, "Pungs of all three dragons.")
        case .smallWinds: ("Small Four Winds", "小四喜", 4, .hand, "Pungs of three winds and a pair of the fourth: four in all.")
        case .bigWinds: ("All Winds", "大四喜", 12, .hand, "Pungs of all four winds.")
        case .dragon: ("Dragon", "三元牌", 1, .honors, "Each pung of dragons.")
        case .prevailingWind: ("Prevailing Wind", "圈风", 1, .honors, "A pung of the round's wind.")
        case .seatWind: ("Seat Wind", "门风", 1, .honors, "A pung of your own wind.")
        case .animal: ("Animal", "动物牌", 1, .bonus, "Each animal tile set aside: cat, mouse, rooster or centipede.")
        case .animalSet: ("Animal Set", "一台动物", 1, .bonus, "All four animals: one more on top of the four.")
        case .ownFlower: ("Own Flower", "正花", 1, .bonus, "Each flower or season numbered for your seat: 1 East, 2 South, 3 West, 4 North.")
        case .flowerSet: ("Flower Set", "一台花", 1, .bonus, "All four flowers: one more.")
        case .seasonSet: ("Season Set", "一台花", 1, .bonus, "All four seasons: one more.")
        case .sevenFlowers: ("Seven Flowers", "七抢一", 10, .bonus, "Holding seven flowers and seasons wins at once when another player has the eighth, which is handed over.")
        case .eightFlowers: ("Eight Flowers", "八仙过海", 12, .bonus, "Holding all eight flowers and seasons wins at once.")
        case .replacement: ("Replacement Tile", "花上", 1, .winning, "Winning on the tile drawn to replace a kong, a flower or an animal.")
        case .lastTile: ("Last Tile", "海底捞月", 1, .winning, "Winning on the last tile that may be played.")
        case .robbingKong: ("Robbing the Kong", "抢杠", 1, .winning, "Winning on the tile another player adds to a pung.")
        }
    }

    public var name: String { info.name }
    public var chineseName: String { info.chinese }
    public var tai: Int { info.tai }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a completed Singaporean hand in tai.
///
/// Add up the tai for everything that applies. A hand needs one tai to go out and none counts
/// for more than five. Each tai doubles what the hand is paid.
public enum SingaporeScorer {
    public static let minimumTai = 1
    public static let limit = 5

    /// What a hand of this many tai is paid: 1, doubled for each tai up to the limit.
    public static func base(tai: Int) -> Int { 1 << min(max(tai, 0), limit) }

    public static func isWinningShape(_ counts: [Int], melds: Int, sevenPairs: Bool = false) -> Bool {
        ChineseScorer.canFormStandard(counts, need: 4 - melds)
            || (melds == 0 && (ChineseScorer.isThirteenOrphans(counts) || (sevenPairs && ChineseScorer.isSevenPairs(counts))))
    }

    /// Tai for the flowers, seasons and animals a player has set aside.
    public static func bonusTai(_ tiles: [TileFace], seat: Wind) -> [SingaporeTai: Int] {
        var bag: [SingaporeTai: Int] = [:]
        let animals = tiles.filter(\.isAnimal).count
        if animals > 0 { bag[.animal] = animals }
        if animals == 4 { bag[.animalSet] = 1 }
        let flowers = tiles.filter { (34...37).contains($0.index) }.map { $0.index - 34 }
        let seasons = tiles.filter { (38...41).contains($0.index) }.map { $0.index - 38 }
        let own = (flowers + seasons).filter { $0 == seat.rawValue }.count
        if own > 0 { bag[.ownFlower] = own }
        if flowers.count == 4 { bag[.flowerSet] = 1 }
        if seasons.count == 4 { bag[.seasonSet] = 1 }
        return bag
    }

    /// Tai a pung of this tile is worth by itself: a dragon, the round's wind, the seat's wind.
    public static func honorTai(_ face: TileFace, seat: Wind, round: Wind) -> Int {
        if face.dragon != nil { return 1 }
        guard let w = face.wind else { return 0 }
        return (w == seat ? 1 : 0) + (w == round ? 1 : 0)
    }

    /// The tai a player has on show: bonus tiles and pungs of dragons and scoring winds.
    public static func shownTai(bonus: [TileFace], pungs: [TileFace], seat: Wind, round: Wind) -> Int {
        total(bonusTai(bonus, seat: seat)) + pungs.reduce(0) { $0 + honorTai($1, seat: seat, round: round) }
    }

    /// Scores a completed hand, choosing the reading worth the most. Returns nil when the tiles
    /// do not form a winning hand at all.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let counts = win.concealed.counts34
        var best: [SingaporeTai: Int]?
        var bestReading: [ScoredGroup]?
        func consider(_ bag: [SingaporeTai: Int], _ reading: [ScoredGroup]? = nil) {
            if best == nil || total(bag) > total(best!) { best = bag; bestReading = reading }
        }
        if win.melds.isEmpty && ChineseScorer.isThirteenOrphans(counts) {
            var bag: [SingaporeTai: Int] = [.thirteenWonders: 1]
            extras(win, into: &bag)
            consider(bag)
        }
        if win.melds.isEmpty && win.allowsSevenPairs && ChineseScorer.isSevenPairs(counts) {
            var bag: [SingaporeTai: Int] = [.sevenPairs: 1]
            let tiles = (0..<34).filter { counts[$0] > 0 }
            let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
            if suits.count <= 1 { bag[suits.count == 1 && tiles.contains { $0 >= 27 } ? .halfColor : .fullColor] = 1 }
            extras(win, into: &bag)
            consider(bag, ScoredGroup.pairs(counts))
        }
        for d in ChineseScorer.decompositions(counts, need: 4 - win.melds.count) {
            var sets = win.melds.map { (chow: $0.kind == .chow, face: $0.face.index) }
            sets += d.sets.map { (chow: $0.chow, face: $0.face) }
            consider(evaluate(sets: sets, pair: d.pair, win: win),
                     ScoredGroup.made(win.melds) + d.sets.map { .set(chow: $0.chow, face: $0.face) } + [.pair(d.pair)])
        }
        guard let bag = best else { return nil }
        let order = SingaporeTai.allCases
        var lines = bag.sorted { order.firstIndex(of: $0.key)! < order.firstIndex(of: $1.key)! }
            .sorted { $0.key.tai * $0.value > $1.key.tai * $1.value }
            .map { ScoreLine(name: $0.value > 1 ? "\($0.key.name) ×\($0.value)" : $0.key.name, detail: $0.key.chineseName, points: $0.key.tai * $0.value) }
        let sum = total(bag)
        if sum > limit {
            lines.append(ScoreLine(name: "Limit", detail: "No hand counts for more than \(limit) tai", points: limit - sum))
        }
        var score = HandScore(lines: lines, points: min(sum, limit))
        score.reading = bestReading
        return score
    }

    private static func total(_ bag: [SingaporeTai: Int]) -> Int { bag.reduce(0) { $0 + $1.key.tai * $1.value } }

    private static func evaluate(sets: [(chow: Bool, face: Int)], pair: Int, win: ChineseWin) -> [SingaporeTai: Int] {
        var bag: [SingaporeTai: Int] = [:]
        let pungs = sets.filter { !$0.chow }.map(\.face)
        var tiles = [pair]
        for s in sets { tiles += s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face] }
        let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
        let hasHonors = tiles.contains { $0 >= 27 }
        func isTerminal(_ t: Int) -> Bool { t < 27 && (t % 9 == 0 || t % 9 == 8) }

        if pungs.isEmpty && honorTai(TileFace(index: pair), seat: win.seatWind, round: win.prevalentWind) == 0
            && (win.selfDrawn || waits(win) > 1) {
            bag[win.flowerTiles.isEmpty && win.flowers == 0 ? .pingHu : .allChows] = 1
        }
        if pungs.count == 4 {
            bag[.allPungs] = 1
            if tiles.allSatisfy(isTerminal) {
                bag[.allTerminals] = 1
            } else if tiles.allSatisfy({ $0 >= 27 || isTerminal($0) }) && !suits.isEmpty {
                bag[.halfTerminals] = 1
            }
        }
        if suits.count <= 1 { bag[suits.count == 1 && hasHonors ? .halfColor : .fullColor] = 1 }

        let dragons = pungs.filter { $0 >= 31 }.count
        let winds = pungs.filter { (27...30).contains($0) }.count
        if dragons == 3 {
            bag[.bigDragons] = 1
        } else {
            if dragons > 0 { bag[.dragon] = dragons }
            if dragons == 2 && pair >= 31 { bag[.smallDragons] = 1 }
        }
        if winds == 4 {
            bag[.bigWinds] = 1
        } else if winds == 3 && (27...30).contains(pair) {
            bag[.smallWinds] = 1
        } else {
            if pungs.contains(27 + win.prevalentWind.rawValue) { bag[.prevailingWind] = 1 }
            if pungs.contains(27 + win.seatWind.rawValue) { bag[.seatWind] = 1 }
        }
        if bag.isEmpty { bag[.chicken] = 1 }
        extras(win, into: &bag)
        return bag
    }

    /// How many different tiles would have completed the hand.
    private static func waits(_ win: ChineseWin) -> Int {
        var counts = win.concealed.counts34
        counts[win.winningTile.index] -= 1
        var n = 0
        for t in 0..<34 where counts[t] < 4 {
            counts[t] += 1
            if ChineseScorer.canFormStandard(counts, need: 4 - win.melds.count) { n += 1 }
            counts[t] -= 1
        }
        return n
    }

    /// Tai for bonus tiles and for the way the hand was won.
    private static func extras(_ win: ChineseWin, into bag: inout [SingaporeTai: Int]) {
        bag.merge(bonusTai(win.flowerTiles, seat: win.seatWind)) { $1 }
        if win.selfDrawn && (win.isReplacement || win.isFlowerReplacement) { bag[.replacement] = 1 }
        if win.isLastTile { bag[.lastTile] = 1 }
        if win.isRobbingKong { bag[.robbingKong] = 1 }
    }
}
