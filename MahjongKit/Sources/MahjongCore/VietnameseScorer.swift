import Foundation

/// How a Vietnamese match is set up beyond the switches in `HouseRule`: the choices that are
/// a number or one of several, not on or off.
public struct VietnameseSetup: Codable, Sendable, Equatable {
    /// Sets of the eight jokers in play. One is the Classic game; two, three or four are Modern.
    public var jokerSets = 1
    /// Modern: the joker (Wind or Dragon) that the Honor Joker is played in place of, if it is.
    public var honorFor: LimitedJoker?
    /// Points for each phán left over once a hand has reached a mủn: 6, 2 or 1.
    public var extraPhan = 6
    /// Points added for every mủn in the hand. 0 for none.
    public var munBonus = 0
    /// Points added for every kong in the hand. 0 for none.
    public var quadBonus = 0
    /// The kong bonus is paid in place of the kong's phán, not as well as it.
    public var quadBonusOnly = false

    public init() {}

    public var sets: Int { max(1, min(jokerSets, 4)) }
    public var isModern: Bool { sets > 1 }
    /// The Honor Joker is a Modern tile.
    public var honorJoker: LimitedJoker? { isModern && (honorFor == .wind || honorFor == .dragon) ? honorFor : nil }
    public var tileCount: Int { 152 + 8 * sets }
}

/// A joker as it lies on the table or in a hand: which joker, and which copy (its frame).
public struct JokerTile: Sendable, Hashable, Codable {
    public var face: TileFace
    public var frame: Int
    public init(_ face: TileFace, frame: Int = 0) {
        self.face = face
        self.frame = frame
    }
}

/// A joker set aside as a bonus tile.
public struct AsideJoker: Sendable, Hashable, Codable {
    public var tile: JokerTile
    /// Set aside before play began.
    public var atStart: Bool
    /// Jokers set aside in the same move share a number.
    public var batch: Int
    public init(_ tile: JokerTile, atStart: Bool = false, batch: Int = 0) {
        self.tile = tile
        self.atStart = atStart
        self.batch = batch
    }
}

/// What the Vietnamese scorer needs to know beyond `ChineseWin`. The jokers in the hand are
/// among `ChineseWin.concealed`, with their own faces.
public struct VietnameseHand: Sendable {
    public var setup = VietnameseSetup()
    public var options: Set<HouseRule> = []
    /// For each set on the table, in the order of `ChineseWin.melds`: how many jokers are in
    /// it, and whether it was made by calling a discard.
    public var meldJokers: [Int] = []
    public var meldCalled: [Bool] = []
    /// Every joker among the player's own tiles, in the hand or in a set on the table.
    public var held: [JokerTile] = []
    /// The jokers set aside as bonus tiles, and the frames of the Big Flowers set aside.
    public var aside: [AsideJoker] = []
    public var bigFlowers: [Int] = []
    /// The flowers and jokers this player has thrown without anyone going out on them.
    public var thrown: [TileFace] = []
    /// Hands in a row this player had won before this one.
    public var winStreak = 0
    /// A player other than the dealer going out on their own first draw.
    public var isManly = false

    public init() {}
}

/// A scoring element of Vietnamese mahjong, for the reference table. Values are in phán; a
/// mủn is six.
public enum VietnamesePattern: String, CaseIterable, Sendable, Identifiable {
    case mosquito, singleWait, pairWait, allRuns, fullyClosed, seatWindSet, roundWindSet, dragonSet, quad
    case allCalled, halfFlush, allSets
    case littleThreeDragons, fullFlush, terminalsAndHonors, sevenPairs, noJokersMosquito
    case bigThreeDragons, thirteenOrphans, nineGates, fourClosedSets
    case allTerminals, allHonors, littleFourWinds, fourQuads, fourClosedQuads, bigFourWinds
    case smallNoJokers, noJokers, singleWaitFullyClosed
    case discardingFlowersAndJokers, discardingBlueJokers, discardingFlowers, trueNoFlowers
    case robbingQuad, replacementTile, lastTile, sixWins, heaven, earth, man
    case seatFlower, bouquet, allSeatFlowers, eightFlowers, bigFlower
    case anythingJoker, numberJoker, suitJoker, windJoker, dragonJoker, jokerPair, matchingJokers, jokerSet

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case hand = "The hand"
        case bonus = "Bonuses"
        case discarding = "No Flowers, No Leaves"
        case winning = "How the hand is won"
        case flowers = "Flowers"
        case jokers = "Jokers set aside"
    }

    private var info: (name: String, native: String, phan: Int, group: Group, about: String) {
        switch self {
        case .mosquito: ("Mosquito Hand", "Ù Muỗi", 0, .hand, "Four sets and a pair that score nothing else. Every player pays 1, however it was won.")
        case .singleWait: ("Single Wait", "Ù Xuyên", 1, .hand, "Self-drawn, when only one tile could finish the hand and it finishes a run.")
        case .pairWait: ("Pair Wait", "Ù Tán Tiêu", 1, .hand, "Self-drawn, when only one tile could finish the hand and it finishes the pair.")
        case .allRuns: ("All Runs", "Ù Phình", 1, .hand, "Four runs. The pair may not be dragons, your seat wind or the round wind.")
        case .fullyClosed: ("Fully Closed", "Ù Kín", 1, .hand, "Self-drawn with nothing called. A concealed kong does not open the hand.")
        case .seatWindSet: ("Seat Wind Set", "Phu Tài Phao Cửa", 1, .hand, "A pung or kong of your seat wind.")
        case .roundWindSet: ("Round Wind Set", "Phu Tài Phao Gió", 1, .hand, "A pung or kong of the round wind.")
        case .dragonSet: ("Dragon Set", "Phu Tài Phao Nguyên", 1, .hand, "A pung or kong of dragons. Each one scores.")
        case .quad: ("Kong", "Coong", 1, .hand, "Each kong, whether called, added to a pung or concealed.")
        case .allCalled: ("All Called", "Ù Toàn Cầu Nhần", 3, .hand, "All four sets called from discards, and the pair finished on a discard.")
        case .halfFlush: ("Half Flush", "Ù Lai Hàng", 3, .hand, "One suit together with winds or dragons.")
        case .allSets: ("All Sets", "Ù Tui Tui", 3, .hand, "Four pungs or kongs.")
        case .littleThreeDragons: ("Little Three Dragons", "Ù Tiểu Tam Nguyên", 6, .hand, "Pungs or kongs of two dragons and a pair of the third.")
        case .fullFlush: ("Full Flush", "Ù Toàn Hàng", 6, .hand, "One suit and nothing else.")
        case .terminalsAndHonors: ("All Terminals and Honors", "Ù Tui Tui Lai Nhất Cửu", 6, .hand, "Ones, nines, winds and dragons only. Nothing more for All Sets.")
        case .sevenPairs: ("Seven Pairs", "Ù Pe Pe", 6, .hand, "Seven pairs, self-drawn. Classic game only, and only when switched on.")
        case .noJokersMosquito: ("No Jokers Mosquito Hand", "Ù Muỗi Không Khung", 6, .hand, "A hand that scores nothing at all, made without a joker among its tiles.")
        case .bigThreeDragons: ("Big Three Dragons", "Ù Đại Tam Nguyên", 9, .hand, "Pungs or kongs of all three dragons. The Dragon Sets are not added.")
        case .thirteenOrphans: ("Thirteen Orphans", "Ù Thập Tam Yêu", 13, .hand, "One of every one, nine, wind and dragon, with one of them paired.")
        case .nineGates: ("Nine Gates", "Ù Cửu Tử Liên Hoàn", 18, .hand, "1112345678999 of one suit and one more tile of it, with nothing on the table. Full Flush is not added.")
        case .fourClosedSets: ("Four Closed Sets", "Ù Khàn Khàn", 18, .hand, "Four concealed pungs or kongs, self-drawn. All Sets is not added.")
        case .allTerminals: ("All Terminals", "Ù Tui Tui Toàn Nhất Cửu", 24, .hand, "Ones and nines only. All Sets is not added.")
        case .allHonors: ("All Honors", "Ù Toàn Chữ", 24, .hand, "Winds and dragons only. All Sets is not added.")
        case .littleFourWinds: ("Little Four Winds", "Ù Tiểu Tứ Hỉ", 24, .hand, "Pungs or kongs of three winds and a pair of the fourth. The wind sets are not added.")
        case .fourQuads: ("Four Kongs", "Ù Coong Coong", 24, .hand, "Four kongs and a pair. All Sets and the kongs are not added.")
        case .fourClosedQuads: ("Four Concealed Kongs", "Ù Coong Coong Toàn Âm Coong", 30, .hand, "Four concealed kongs and a pair. It stands in place of Four Kongs and Four Closed Sets.")
        case .bigFourWinds: ("Big Four Winds", "Ù Đại Tứ Hỉ", 48, .hand, "Pungs or kongs of all four winds. All Sets, Half Flush and the wind sets are not added.")
        case .smallNoJokers: ("Small No Jokers Bonus", "Không Khung", 1, .bonus, "All Sets made without a joker among the hand's tiles.")
        case .noJokers: ("No Jokers Bonus", "Không Khung", 6, .bonus, "A pattern worth a mủn or more, made without a joker among the hand's tiles. Once a hand.")
        case .singleWaitFullyClosed: ("Single Wait-Fully Closed Bonus", "Xuyên Kín", 6, .bonus, "A pattern worth 2 mủn or more with Single Wait (or Pair Wait) and Fully Closed. It takes the place of their 1 phán each.")
        case .discardingFlowersAndJokers: ("Discarding Flowers and Jokers", "Ù Đánh Hoa và Khung", 6, .discarding, "After throwing three flowers or jokers safely, with no honors or jokers left: go out on the next suit tile, whatever the hand. Five thrown make it 2 mủn; the sixth wins at once.")
        case .discardingBlueJokers: ("Discarding Blue Jokers", "Ù Đánh Khung Xanh", 6, .discarding, "Three blue jokers thrown safely and nothing else: win at once. Each further one adds a mủn.")
        case .discardingFlowers: ("Discarding Flowers", "Ù Đánh Hoa", 6, .discarding, "Three flowers thrown safely and no joker: win at once. Each further one adds a mủn. Only when switched on.")
        case .trueNoFlowers: ("True No Flowers, No Leaves", "Ù Không Hoa Lá", 6, .discarding, "A complete hand with no flower, no joker and no wind or dragon. 2 mủn in the Modern game.")
        case .robbingQuad: ("Robbing a Kong", "Ù Bắt Coong", 1, .winning, "Going out on the tile another player adds to a pung.")
        case .replacementTile: ("Win on Replacement Tile", "Ù Coong Xừng Phá", 1, .winning, "Going out on a tile drawn from the flower wall.")
        case .lastTile: ("Win on Last Tile", "Ù Hải Để Lao Nguyệt", 1, .winning, "Going out on the last tile that can be drawn.")
        case .sixWins: ("Six Consecutive Wins", "Ù Lục Khôi", 6, .winning, "The same player's sixth win in a row, or a later one. Only when switched on.")
        case .heaven: ("Blessing of Heaven", "Thiên Ù", 12, .winning, "The dealer goes out on their first turn.")
        case .earth: ("Blessing of Earth", "Địa Ù", 12, .winning, "Going out on the dealer's first discard.")
        case .man: ("Blessing of Man", "Nhân Ù", 12, .winning, "Another player goes out on their own first draw. Only when switched on.")
        case .seatFlower: ("Seat Flower", "Hoa Cửa", 1, .flowers, "Each flower, season, king or queen with your seat's number: 1 East, 2 South, 3 West, 4 North.")
        case .bouquet: ("Bouquet", "Bộ Hoa", 6, .flowers, "All four flowers, seasons, kings or queens. The seat flower among them is not added.")
        case .allSeatFlowers: ("All Seat Flowers", "Bộ Hoa Cửa", 12, .flowers, "All four tiles with your seat's number.")
        case .eightFlowers: ("Eight Flowers", "Bát Hoa", 6, .flowers, "Eight flowers or more, on top of everything else they score. Ten or more: 2 mủn. Only when switched on.")
        case .bigFlower: ("Big Flower", "Đại Hoa", 2, .flowers, "Each Big Flower, whatever your seat.")
        case .anythingJoker: ("Anything Joker", "Tổng", 2, .jokers, "3 for East. 3 for anyone if set aside before play begins.")
        case .numberJoker: ("Number Joker", "Hợp", 2, .jokers, "3 for North. 3 for anyone if set aside before play begins.")
        case .suitJoker: ("Dot, Bamboo or Character Joker", "Thùng, Soọc, Màn", 1, .jokers, "2 for the seat it belongs to: Dot for South, Bamboo for West, Character for North.")
        case .windJoker: ("Wind Joker", "Hỉ", 1, .jokers, "2 for South.")
        case .dragonJoker: ("Dragon Joker", "Nguyên", 1, .jokers, "2 for West.")
        case .jokerPair: ("Anything and Number Jokers together", "Tổng và Hợp", 6, .jokers, "Set aside in the same move. 9 phán if that is before play begins. Modern: also two Anything Jokers, or two Number Jokers.")
        case .matchingJokers: ("Matching Anything and Number Jokers", "Tổng và Hợp Một Bộ", 9, .jokers, "Modern: an Anything and a Number Joker with the same frame, set aside in the same move. 2 mủn if that is before play begins.")
        case .jokerSet: ("Joker Set", "Bộ Khung", 6, .jokers, "All four jokers of one colour and frame, in the hand or set aside, on top of what they score. All four set aside: 2 mủn in all.")
        }
    }

    public var name: String { info.name }
    public var nativeName: String { info.native }
    public var phan: Int { info.phan }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a completed Vietnamese hand in phán, six of which make a mủn.
///
/// The values and rules follow Bridget Young, "How to Play Vietnamese Mahjong" (Revised and
/// Expanded Edition, 2026): the current "4-8" values, with Progressive Counting.
public enum VietnameseScorer {
    public static let phanInMun = 6
    /// Tiles left in the wall when the hand is declared a draw.
    public static let deadWall = 26

    /// "3 phán", "1 mủn", "2 mủn 3 phán".
    public static func amount(_ phan: Int) -> String {
        guard phan >= phanInMun else { return "\(phan) phán" }
        let rest = phan % phanInMun
        return "\(phan / phanInMun) mủn" + (rest > 0 ? " \(rest) phán" : "")
    }

    /// What one player pays for a hand of this many phán: `single`, and `double` for the
    /// player who threw the winning tile, or for everyone when it was drawn. Each phán doubles
    /// the half point a hand starts from, up to a mủn. Above that every mủn is worth the same
    /// again, and each phán left over a fixed amount, added after the doubling. So are the
    /// bonuses for mủn and kongs where they are played.
    public static func payment(_ phan: Int, quads: Int = 0, setup: VietnameseSetup = VietnameseSetup()) -> (single: Int, double: Int) {
        let p = max(0, phan)
        let extra = quads * setup.quadBonus
        if p == 0 { return (1 + extra, 1 + extra) }
        if p < phanInMun { return ((1 << (p - 1)) + extra, (1 << p) + extra) }
        let mun = p / phanInMun
        let added = (p % phanInMun) * setup.extraPhan + mun * setup.munBonus + extra
        return (32 * mun + added, 64 * mun + added)
    }

    // MARK: Shape

    /// Whether these concealed tiles and jokers, beside `melds` sets already made, form a
    /// complete hand.
    public static func isWinningShape(_ counts: [Int], melds: Int, wild: [LimitedJoker], sevenPairs: Bool = false) -> Bool {
        if !readings(counts, wild: wild, need: 4 - melds, limit: 1).isEmpty { return true }
        guard melds == 0 else { return false }
        return orphansFit(counts, wild: wild) || (sevenPairs && pairsFit(counts, wild: wild) != nil)
    }

    /// The faces (0–33) that would complete `3n + 1` concealed tiles.
    public static func waits(_ counts: [Int], melds: Int, wild: [LimitedJoker], sevenPairs: Bool = false) -> [Int] {
        var c = counts
        var out: [Int] = []
        for t in 0..<34 {
            c[t] += 1
            if isWinningShape(c, melds: melds, wild: wild, sevenPairs: sevenPairs) { out.append(t) }
            c[t] -= 1
        }
        return out
    }

    /// Tiles still needed for `need` sets and a pair, with the jokers held. It is exact when
    /// the hand is complete or one tile away, and close otherwise: each joker is counted as
    /// one tile fewer to find.
    public static func distance(_ counts: [Int], need: Int, wild: [LimitedJoker]) -> Int {
        let tiles = counts.reduce(0, +) + wild.count
        let whole = tiles % 3 == 2
        var d = max(Shanten.standard(counts, need: need) - wild.count, whole ? 0 : 1)
        guard !wild.isEmpty else { return d }
        if whole, d == 0, readings(counts, wild: wild, need: need, limit: 1).isEmpty { d = 1 }
        if !whole, d == 1, waits(counts, melds: 4 - need, wild: wild).isEmpty { d = 2 }
        return d
    }

    struct Part: Hashable {
        var run: Bool
        var face: Int
        var jokers: Int
    }

    struct Reading {
        var sets: [Part]
        var pair: Int
        var pairJokers: Int
    }

    /// The faces a joker standing by itself is tried as: every wind and dragon, and in each
    /// suit the one, the five and the nine. Which other number it is never changes a score.
    private static let stand: [Int] = Array(27...33) + [0, 4, 8, 9, 13, 17, 18, 22, 26]

    /// Ways of reading `counts` and the jokers as `need` sets and a pair, with every joker
    /// read as the tile it stands for. A joker takes the place of a tile only where no real
    /// one is left for it, and the joker that can stand for least is used first; any other
    /// choice gives the same sets.
    static func readings(_ counts: [Int], wild: [LimitedJoker], need: Int, limit: Int = 600) -> [Reading] {
        guard counts.reduce(0, +) + wild.count == need * 3 + 2 else { return [] }
        var c = counts
        var pool = wild.sorted { $0.reach < $1.reach }
        var sets: [Part] = []
        var pair: (face: Int, jokers: Int)?
        var out: [Reading] = []

        /// Takes a joker for each of `faces`, runs `body`, and puts them back.
        func borrowing(_ faces: [Int], _ body: () -> Void) {
            let saved = pool
            for f in faces {
                guard let i = pool.firstIndex(where: { $0.stands(for: f) }) else {
                    pool = saved
                    return
                }
                pool.remove(at: i)
            }
            body()
            pool = saved
        }

        func jokersOnly() {
            let left = need - sets.count
            guard pool.count == left * 3 + (pair == nil ? 2 : 0) else { return }
            guard let first = pool.first else {
                if let pair { out.append(Reading(sets: sets, pair: pair.face, pairJokers: pair.jokers)) }
                return
            }
            for f in stand where first.stands(for: f) {
                if left > 0 {
                    borrowing([f, f, f]) {
                        sets.append(Part(run: false, face: f, jokers: 3))
                        jokersOnly()
                        sets.removeLast()
                    }
                    // One run in each suit is enough: 4-5-6 here.
                    if f < 27, f % 9 == 4 {
                        borrowing([f - 1, f, f + 1]) {
                            sets.append(Part(run: true, face: f - 1, jokers: 3))
                            jokersOnly()
                            sets.removeLast()
                        }
                    }
                }
                if pair == nil {
                    borrowing([f, f]) {
                        pair = (f, 2)
                        jokersOnly()
                        pair = nil
                    }
                }
                if out.count >= limit { return }
            }
        }

        func go() {
            if out.count >= limit { return }
            guard let i = (0..<34).first(where: { c[$0] > 0 }) else {
                jokersOnly()
                return
            }
            if sets.count < need {
                let real = min(3, c[i])
                c[i] -= real
                borrowing([Int](repeating: i, count: 3 - real)) {
                    sets.append(Part(run: false, face: i, jokers: 3 - real))
                    go()
                    sets.removeLast()
                }
                c[i] += real
                if i < 27 {
                    let base = i / 9 * 9
                    for start in max(base, i - 2)...min(i, base + 6) {
                        let faces = [start, start + 1, start + 2]
                        let missing = faces.filter { $0 != i && c[$0] == 0 }
                        for f in faces where f == i || c[f] > 0 { c[f] -= 1 }
                        borrowing(missing) {
                            sets.append(Part(run: true, face: start, jokers: missing.count))
                            go()
                            sets.removeLast()
                        }
                        for f in faces where f == i || !missing.contains(f) { c[f] += 1 }
                    }
                }
            }
            if pair == nil {
                let real = min(2, c[i])
                c[i] -= real
                borrowing([Int](repeating: i, count: 2 - real)) {
                    pair = (i, 2 - real)
                    go()
                    pair = nil
                }
                c[i] += real
            }
        }
        go()
        return out
    }

    /// Thirteen Orphans, with jokers standing for whichever of the thirteen are missing.
    static func orphansFit(_ counts: [Int], wild: [LimitedJoker]) -> Bool {
        guard counts.reduce(0, +) + wild.count == 14 else { return false }
        let orphans = ChineseScorer.orphans
        guard (0..<34).allSatisfy({ counts[$0] == 0 || orphans.contains($0) }) else { return false }
        let doubled = orphans.filter { counts[$0] >= 2 }
        guard doubled.count <= 1, counts.allSatisfy({ $0 <= 2 }) else { return false }
        var pool = wild.sorted { $0.reach < $1.reach }
        for f in orphans where counts[f] == 0 {
            guard let i = pool.firstIndex(where: { $0.stands(for: f) }) else { return false }
            pool.remove(at: i)
        }
        // What is left is the second tile of the pair: one joker, if no real tile is doubled.
        return doubled.isEmpty ? pool.count == 1 && orphans.contains(where: pool[0].stands(for:)) : pool.isEmpty
    }

    /// Seven pairs, as the seven faces paired, with jokers making up the pairs that are short.
    static func pairsFit(_ counts: [Int], wild: [LimitedJoker]) -> [Int]? {
        guard counts.reduce(0, +) + wild.count == 14 else { return nil }
        var pool = wild.sorted { $0.reach < $1.reach }
        var faces: [Int] = []
        for f in 0..<34 where counts[f] > 0 {
            faces += [Int](repeating: f, count: (counts[f] + 1) / 2)
            if counts[f] % 2 == 1 {
                guard let i = pool.firstIndex(where: { $0.stands(for: f) }) else { return nil }
                pool.remove(at: i)
            }
        }
        // Jokers left over pair with each other, as any tile both can stand for.
        guard pool.count % 2 == 0 else { return nil }
        while let first = pool.first {
            pool.removeFirst()
            guard let f = stand.first(where: { f in first.stands(for: f) && pool.contains { $0.stands(for: f) } }),
                  let i = pool.firstIndex(where: { $0.stands(for: f) }) else { return nil }
            pool.remove(at: i)
            faces.append(f)
        }
        return faces.count == 7 ? faces.sorted() : nil
    }

    /// Nine Gates: 1112345678999 of one suit and one more tile of it, jokers making up
    /// whatever is missing.
    static func isNineGates(_ counts: [Int], wild: [LimitedJoker]) -> Bool {
        guard counts.reduce(0, +) + wild.count == 14 else { return false }
        let pattern = [3, 1, 1, 1, 1, 1, 1, 1, 3]
        for suit in 0..<3 {
            let c = Array(counts[suit * 9..<suit * 9 + 9])
            guard c.reduce(0, +) == counts.reduce(0, +) else { continue }
            guard wild.allSatisfy({ $0.stands(for: suit * 9) }) else { return false }
            // At most one tile beyond the pattern, and the jokers cover the rest.
            let over = zip(c, pattern).reduce(0) { $0 + max(0, $1.0 - $1.1) }
            return over <= 1
        }
        return false
    }

    // MARK: Scoring

    private struct Item {
        var run: Bool
        var kong: Bool
        var face: Int
        /// On the table.
        var melded: Bool
        /// A concealed kong, or a set still in the hand.
        var closed: Bool
        var called: Bool
        var jokers: Int
    }

    private struct Tally {
        var lines: [ScoreLine] = []
        var total: Int { lines.reduce(0) { $0 + $1.points } }
        mutating func add(_ p: VietnamesePattern, _ phan: Int? = nil, times: Int = 1, name: String? = nil, note: String? = nil) {
            let base = name ?? p.name
            lines.append(ScoreLine(name: times > 1 ? "\(base) ×\(times)" : base,
                                   detail: note.map { "\(p.nativeName) · \($0)" } ?? p.nativeName,
                                   points: (phan ?? p.phan) * times))
        }
    }

    /// Scores a completed hand, choosing the reading of the tiles that is worth the most.
    /// Returns nil when the tiles do not make a winning hand at all.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let ctx = win.vietnamese ?? VietnameseHand()
        let wild = win.concealed.compactMap(\.limitedJoker)
        let counts = win.concealed.counts34
        let sevenPairs = ctx.options.contains(.vietnameseSevenPairs) && !ctx.setup.isModern
        var best: (tally: Tally, reading: [ScoredGroup]?)?
        func consider(_ tally: Tally, _ reading: [ScoredGroup]?) {
            if best == nil || tally.total > best!.tally.total { best = (tally, reading) }
        }

        let made: [Item] = win.melds.enumerated().map { i, m in
            Item(run: m.kind == .chow, kong: m.kind == .kong, face: m.face.index, melded: true,
                 closed: m.kind == .kong && m.concealed,
                 called: ctx.meldCalled.indices.contains(i) ? ctx.meldCalled[i] : !m.concealed,
                 jokers: ctx.meldJokers.indices.contains(i) ? ctx.meldJokers[i] : 0)
        }
        // What the hand was waiting for before the winning tile came. Only a self-drawn hand
        // scores for waiting on one tile.
        var waiting: [Int] = []
        if win.selfDrawn {
            var before = counts
            var jokers = wild
            if win.winningTile.index < 34 {
                before[win.winningTile.index] -= 1
            } else if let j = win.winningTile.limitedJoker, let i = jokers.firstIndex(of: j) {
                jokers.remove(at: i)
            }
            if before.allSatisfy({ $0 >= 0 }) { waiting = waits(before, melds: win.melds.count, wild: jokers, sevenPairs: sevenPairs) }
        }
        // The winning tile as the tile it is: a joker that finishes a hand with one wait is that tile.
        let winning = win.winningTile.index < 34 ? win.winningTile.index : waiting.count == 1 ? waiting[0] : nil
        let oneWait = waiting.count == 1

        for r in readings(counts, wild: wild, need: 4 - win.melds.count) {
            let inHand = r.sets.map { Item(run: $0.run, kong: false, face: $0.face, melded: false, closed: true, called: false, jokers: $0.jokers) }
            let groups = ScoredGroup.made(win.melds)
                + r.sets.map { ScoredGroup.set(chow: $0.run, face: $0.face, concealed: true) } + [ScoredGroup.pair(r.pair)]
            var inRun = false
            var inPair = false
            if let w = winning {
                inRun = r.sets.contains { $0.run && ($0.face...$0.face + 2).contains(w) }
                inPair = r.pair == w
            }
            consider(evaluate(sets: made + inHand, pair: r.pair, shape: .standard, win: win, ctx: ctx, counts: counts, wild: wild,
                              winInRun: oneWait && inRun, winInPair: oneWait && inPair), groups)
        }
        if win.melds.isEmpty, orphansFit(counts, wild: wild) {
            consider(evaluate(sets: [], pair: -1, shape: .orphans, win: win, ctx: ctx, counts: counts, wild: wild, winInRun: false, winInPair: false), nil)
        }
        if win.melds.isEmpty, sevenPairs, win.selfDrawn, let pairs = pairsFit(counts, wild: wild) {
            consider(evaluate(sets: [], pair: -1, shape: .pairs(pairs), win: win, ctx: ctx, counts: counts, wild: wild, winInRun: false, winInPair: false),
                     pairs.map { ScoredGroup.pair($0) })
        }
        // Discarding Flowers and Jokers needs no hand at all: only suit tiles, and three thrown.
        if best == nil, let lines = discardingWin(win, ctx) {
            var tally = Tally()
            tally.lines = lines
            situational(win, ctx, into: &tally)
            consider(tally, nil)
        }
        guard let (tally, reading) = best else { return nil }
        var lines = tally.lines.sorted { $0.points > $1.points }
        if lines.isEmpty { lines = [ScoreLine(name: VietnamesePattern.mosquito.name, detail: VietnamesePattern.mosquito.nativeName, points: 0)] }
        var score = HandScore(lines: lines, points: tally.total)
        score.reading = reading
        return score
    }

    private enum Shape {
        case standard
        case orphans
        case pairs([Int])
    }

    /// Whether the hand has thrown its way to a win on any suit tile: three flowers or jokers
    /// discarded safely, nothing set aside, and no joker, wind or dragon left.
    static func canWinByDiscarding(_ win: ChineseWin, _ ctx: VietnameseHand) -> Bool {
        ctx.thrown.count >= 3 && untouched(win, ctx)
            && win.concealed.allSatisfy(\.isSuited) && win.melds.allSatisfy { $0.face.isSuited } && win.winningTile.isSuited
    }

    /// No flower and no joker has been laid down, as a bonus tile or in a set on the table.
    static func untouched(_ win: ChineseWin, _ ctx: VietnameseHand) -> Bool {
        win.flowerTiles.isEmpty && win.flowers == 0 && ctx.aside.isEmpty && ctx.bigFlowers.isEmpty && !ctx.meldJokers.contains { $0 > 0 }
    }

    private static func discardingWin(_ win: ChineseWin, _ ctx: VietnameseHand) -> [ScoreLine]? {
        guard canWinByDiscarding(win, ctx) else { return nil }
        var tally = Tally()
        let five = ctx.thrown.count >= 5
        tally.add(.discardingFlowersAndJokers, five ? 12 : 6, note: "\(ctx.thrown.count) thrown")
        return tally.lines
    }

    /// What a player may claim at once after throwing a flower or joker safely, if anything:
    /// the lines it scores. `thrown` includes the tile just thrown.
    public static func immediateWin(thrown: [TileFace], options: Set<HouseRule>) -> [ScoreLine]? {
        var tally = Tally()
        var bestLines: [ScoreLine]?
        func offer(_ t: Tally) {
            if t.total > (bestLines?.reduce(0) { $0 + $1.points } ?? 0) { bestLines = t.lines }
        }
        // Here the Number Joker counts with the blue ones.
        let blue = thrown.filter { $0.limitedJoker.map { $0.isBlue || $0 == .number } ?? false }.count
        let flowers = thrown.filter(\.isBonus).count
        if thrown.count >= 6 {
            tally.add(.discardingFlowersAndJokers, 12, note: "the sixth thrown")
            offer(tally)
        }
        if blue == thrown.count, blue >= 3 {
            var t = Tally()
            t.add(.discardingBlueJokers, 6 * (blue - 2), note: "\(blue) thrown")
            offer(t)
        }
        if options.contains(.vietnameseDiscardingFlowers), flowers == thrown.count, flowers >= 3 {
            var t = Tally()
            t.add(.discardingFlowers, 6 * (flowers - 2), note: "\(flowers) thrown")
            offer(t)
        }
        return bestLines
    }

    private static func situational(_ win: ChineseWin, _ ctx: VietnameseHand, into tally: inout Tally) {
        if win.isRobbingKong { tally.add(.robbingQuad) }
        if win.selfDrawn && (win.isReplacement || win.isFlowerReplacement) { tally.add(.replacementTile) }
        if win.selfDrawn && win.isLastTile { tally.add(.lastTile) }
        if ctx.options.contains(.vietnameseSixWins), ctx.winStreak >= 5 { tally.add(.sixWins) }
        if win.isHeavenly { tally.add(.heaven) }
        if win.isEarthly { tally.add(.earth) }
        if ctx.options.contains(.vietnameseBlessingOfMan), ctx.isManly { tally.add(.man) }
    }

    /// Phán for the flowers set aside.
    static func flowerLines(_ flowers: [TileFace], bigFlowers: Int, seat: Wind, options: Set<HouseRule>) -> [ScoreLine] {
        var tally = Tally()
        let number = seat.rawValue + 1
        let plain = flowers.filter(\.isFlower)
        let own = plain.filter { $0.flowerNumber == number }
        var counted = Set<TileFace>()
        if own.count == 4 {
            tally.add(.allSeatFlowers)
            counted.formUnion(own)
        }
        for quartet in 0..<4 {
            let four = plain.filter { $0.flowerQuartet == quartet }
            guard four.count == 4, counted.isDisjoint(with: four) else { continue }
            tally.add(.bouquet, name: "Bouquet of \(["flowers", "seasons", "kings", "queens"][quartet])")
            counted.formUnion(four)
        }
        if options.contains(.vietnameseNumberBouquet) {
            for n in 1...4 where n != number {
                let four = plain.filter { $0.flowerNumber == n }
                guard four.count == 4, counted.isDisjoint(with: four) else { continue }
                tally.add(.bouquet, name: "Bouquet of \(n)s")
                counted.formUnion(four)
            }
        }
        let loose = own.filter { !counted.contains($0) }.count
        if loose > 0 { tally.add(.seatFlower, times: loose) }
        if bigFlowers > 0 { tally.add(.bigFlower, times: bigFlowers) }
        if options.contains(.vietnameseEightFlowers) {
            let all = plain.count + bigFlowers
            if all >= 8 { tally.add(.eightFlowers, all >= 10 ? 12 : 6, note: "\(all) flowers") }
        }
        return tally.lines
    }

    /// What one joker scores set aside by a player in `seat`.
    static func jokerValue(_ joker: LimitedJoker, seat: Wind, atStart: Bool, setup: VietnameseSetup) -> Int {
        let own = joker.seat(honorFor: setup.honorJoker ?? .wind) == seat
        switch joker {
        case .anything, .number: return atStart || own ? 3 : 2
        default: return own ? 2 : 1
        }
    }

    /// Phán for the jokers set aside, and for a whole set of jokers wherever its tiles are.
    /// `thrown` are jokers that count as if set aside (True No Flowers, No Leaves).
    static func jokerLines(aside: [AsideJoker], held: [JokerTile], bigFlowers: [Int], thrown: [LimitedJoker] = [],
                           seat: Wind, setup: VietnameseSetup) -> [ScoreLine] {
        var tally = Tally()
        let honorFor = setup.honorJoker ?? .wind
        // Whole sets first: the four blue jokers of one frame, or the Big Flower and the three
        // red ones.
        var whole: Set<JokerTile> = []
        let blue: [TileFace] = [.joker(.anything), .joker(.dot), .joker(.bamboo), .joker(.character)]
        let red: [TileFace] = [.joker(setup.honorJoker == .wind ? .honor : .wind), .joker(setup.honorJoker == .dragon ? .honor : .dragon), .joker(.number)]
        let onTable = Set(aside.map(\.tile))
        let anywhere = onTable.union(held)
        for frame in 0..<setup.sets {
            let blues = blue.map { JokerTile($0, frame: frame) }
            if blues.allSatisfy(anywhere.contains) {
                if blues.allSatisfy(onTable.contains) {
                    tally.add(.jokerSet, 12, name: "Joker Set, all set aside", note: "the blue jokers")
                    whole.formUnion(blues)
                } else {
                    tally.add(.jokerSet, note: "the blue jokers")
                }
            }
            let reds = red.map { JokerTile($0, frame: frame) }
            if bigFlowers.contains(frame), reds.allSatisfy(anywhere.contains) {
                if reds.allSatisfy(onTable.contains) {
                    tally.add(.jokerSet, 12, name: "Joker Set, all set aside", note: "the red jokers")
                    whole.formUnion(reds)
                } else {
                    tally.add(.jokerSet, note: "the red jokers")
                }
            }
        }
        // Then the rest, move by move: an Anything and a Number Joker set aside together are
        // worth more than the two apart.
        var rest = aside.filter { !whole.contains($0.tile) }
        func isBig(_ a: AsideJoker) -> Bool { a.tile.face == .joker(.anything) || a.tile.face == .joker(.number) }
        for batch in Set(rest.map(\.batch)).sorted() {
            var big = rest.filter { $0.batch == batch && isBig($0) }
            // Matching frames first, where that pays more.
            while big.count >= 2 {
                let first = big.removeFirst()
                let mate = big.firstIndex { $0.tile.face != first.tile.face && $0.tile.frame == first.tile.frame } ?? 0
                let second = big.remove(at: mate)
                let start = first.atStart && second.atStart
                let matching = first.tile.face != second.tile.face && first.tile.frame == second.tile.frame
                if setup.isModern && matching {
                    tally.add(.matchingJokers, start ? 12 : 9, note: start ? "before play began" : "together")
                } else if first.tile.face == second.tile.face {
                    let which = first.tile.face == .joker(.anything) ? "Two Anything Jokers" : "Two Number Jokers"
                    tally.add(.jokerPair, start ? 9 : 6, name: which, note: start ? "before play began" : "together")
                } else {
                    tally.add(.jokerPair, start ? 9 : 6, note: start ? "before play began" : "together")
                }
                rest.removeAll { $0 == first || $0 == second }
            }
        }
        func single(_ joker: LimitedJoker, atStart: Bool, how: String) {
            let pattern: VietnamesePattern
            switch joker {
            case .anything: pattern = .anythingJoker
            case .number: pattern = .numberJoker
            case .wind, .honor: pattern = .windJoker
            case .dragon: pattern = .dragonJoker
            default: pattern = .suitJoker
            }
            let value = jokerValue(joker, seat: seat, atStart: atStart, setup: setup)
            let own = joker.seat(honorFor: honorFor) == seat
            let why = atStart && (joker == .anything || joker == .number) ? "\(how) before play began" : own ? "\(how), your seat's joker" : how
            tally.add(pattern, value, name: joker.name, note: why)
        }
        for a in rest {
            if let joker = a.tile.face.limitedJoker { single(joker, atStart: a.atStart, how: "set aside") }
        }
        for joker in thrown { single(joker, atStart: false, how: "thrown, counted as if set aside") }
        return tally.lines
    }

    private static func evaluate(sets: [Item], pair: Int, shape: Shape, win: ChineseWin, ctx: VietnameseHand,
                                 counts: [Int], wild: [LimitedJoker], winInRun: Bool, winInPair: Bool) -> Tally {
        var tally = Tally()
        let setup = ctx.setup
        // Every tile of the hand as the tile it is or stands for.
        var tiles: [Int] = []
        switch shape {
        case .standard:
            tiles = [pair, pair]
            for s in sets { tiles += s.run ? [s.face, s.face + 1, s.face + 2] : [Int](repeating: s.face, count: 3) }
        case .orphans:
            tiles = ChineseScorer.orphans
        case .pairs(let faces):
            tiles = faces + faces
        }
        let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
        let hasHonors = tiles.contains { $0 >= 27 }
        func terminal(_ t: Int) -> Bool { t < 27 && (t % 9 == 0 || t % 9 == 8) }
        let pungs = sets.filter { !$0.run }
        let quads = sets.filter(\.kong)
        let standard: Bool = { if case .standard = shape { true } else { false } }()
        let fourSets = standard && pungs.count == 4
        let winds = pungs.filter { (27...30).contains($0.face) }
        let dragons = pungs.filter { $0.face >= 31 }
        let jokersInHand = wild.count + sets.filter(\.melded).reduce(0) { $0 + $1.jokers }
        let closedHand = sets.allSatisfy { !$0.melded || $0.closed }

        // The patterns worth a mủn or more, and those worth three phán. They are kept apart
        // because Progressive Counting weighs them against each other.
        var big: [(VietnamesePattern, Int)] = []
        var threes: [(pattern: VietnamesePattern, name: String?)] = []
        var ones: [(VietnamesePattern, Int)] = []

        if case .orphans = shape { big.append((.thirteenOrphans, 13)) }
        if case .pairs = shape { big.append((.sevenPairs, 6)) }

        let bigWinds = fourSets && winds.count == 4
        let littleWinds = standard && winds.count == 3 && (27...30).contains(pair)
        let bigDragons = standard && dragons.count == 3
        let littleDragons = standard && dragons.count == 2 && pair >= 31
        let fourClosedQuads = fourSets && quads.count == 4 && quads.allSatisfy(\.closed)
        let fourQuads = fourSets && quads.count == 4 && !fourClosedQuads
        let fourClosed = fourSets && win.selfDrawn && pungs.allSatisfy { !$0.melded || $0.closed } && !fourClosedQuads
        // Thirteen Orphans is its own hand: nothing else is read into its tiles.
        let orphans: Bool = { if case .orphans = shape { true } else { false } }()
        let allHonors = suits.isEmpty
        let allTerminals = !hasHonors && tiles.allSatisfy(terminal)
        let mixedTerminals = !orphans && hasHonors && !suits.isEmpty && tiles.allSatisfy { $0 >= 27 || terminal($0) }
        let nineGates = sets.allSatisfy { !$0.melded } && standard && isNineGates(counts, wild: wild)
        let fullFlush = suits.count == 1 && !hasHonors
        let halfFlush = suits.count == 1 && hasHonors

        if bigWinds { big.append((.bigFourWinds, 48)) }
        if fourClosedQuads { big.append((.fourClosedQuads, 30)) }
        if fourQuads { big.append((.fourQuads, 24)) }
        if littleWinds { big.append((.littleFourWinds, 24)) }
        if allHonors { big.append((.allHonors, 24)) }
        if allTerminals { big.append((.allTerminals, 24)) }
        if fourClosed { big.append((.fourClosedSets, 18)) }
        if nineGates { big.append((.nineGates, 18)) }
        if bigDragons { big.append((.bigThreeDragons, 9)) }
        if mixedTerminals { big.append((.terminalsAndHonors, 6)) }
        if fullFlush && !nineGates { big.append((.fullFlush, 6)) }
        if littleDragons { big.append((.littleThreeDragons, 6)) }

        // All Sets is part of the hands that are nothing but sets of one kind.
        let setsCounted = bigWinds || fourClosedQuads || fourQuads || fourClosed || allHonors && standard || allTerminals && standard || mixedTerminals && standard
        if fourSets && !setsCounted { threes.append((.allSets, nil)) }
        if halfFlush && !bigWinds { threes.append((.halfFlush, nil)) }
        let allCalled = standard && !win.selfDrawn && sets.count == 4 && sets.allSatisfy { $0.melded && $0.called }
        if allCalled { threes.append((.allCalled, nil)) }

        let single = win.selfDrawn && (winInRun || winInPair)
        let wait: VietnamesePattern = winInPair && !winInRun ? .pairWait : .singleWait
        let fullyClosed = win.selfDrawn && closedHand
        let allRuns = standard && pungs.isEmpty && !(pair >= 31 || pair == 27 + win.seatWind.rawValue || pair == 27 + win.prevalentWind.rawValue)

        // Single Wait, All Runs and Fully Closed together count as one pattern of three phán.
        var trio = single && allRuns && fullyClosed
        // Beside a pattern of two mủn or more, Single Wait and Fully Closed become a mủn.
        let waitBonus = single && fullyClosed && big.contains { $0.1 >= 12 }
        if waitBonus { trio = false }
        if trio {
            threes.append((wait, "\(wait.name), All Runs, Fully Closed"))
        } else {
            if single && !waitBonus { ones.append((wait, 1)) }
            if fullyClosed && !waitBonus { ones.append((.fullyClosed, 1)) }
            if allRuns { ones.append((.allRuns, 1)) }
        }
        if !bigWinds && !littleWinds {
            for w in winds {
                if w.face == 27 + win.seatWind.rawValue { ones.append((.seatWindSet, 1)) }
                if w.face == 27 + win.prevalentWind.rawValue { ones.append((.roundWindSet, 1)) }
            }
        }
        if !bigDragons && !dragons.isEmpty { ones.append((.dragonSet, dragons.count)) }
        if !fourQuads && !fourClosedQuads && !quads.isEmpty && !setup.quadBonusOnly { ones.append((.quad, quads.count)) }

        // No Flowers, No Leaves: a complete hand with no flower, no joker and no honor.
        let thrownJokers = ctx.thrown.compactMap(\.limitedJoker)
        var nfnl = false
        var byDiscarding = false
        if untouched(win, ctx) && jokersInHand == 0 && !hasHonors {
            nfnl = true
            byDiscarding = ctx.thrown.count >= 3
        }

        // Progressive Counting. A pattern of a mủn or more turns every three-phán pattern
        // beside it into a mủn. Little Three Dragons never does that; Big Three Dragons, at
        // nine phán, does it from the second such pattern. Without one, two three-phán
        // patterns make a mủn between them and each one after that is a mủn.
        let triggers = big.contains { $0.0 != .littleThreeDragons && $0.0 != .bigThreeDragons } || nfnl
        var raised = false
        for (i, three) in threes.enumerated() {
            let lifted = triggers || (bigDragons ? i >= 1 : i >= 2)
            if lifted { raised = true }
            let value = lifted ? 6 : 3
            let note = lifted ? "raised to a mủn by Progressive Counting" : nil
            tally.add(three.pattern, value, name: three.name, note: note)
        }
        for (p, value) in big {
            // Thirteen Orphans and Seven Pairs keep their own value; the rest are listed as they are.
            tally.add(p, value)
        }
        for (p, n) in ones { tally.add(p, times: n) }

        if nfnl {
            tally.add(.trueNoFlowers, setup.isModern ? 12 : 6)
            if byDiscarding {
                tally.add(.discardingFlowersAndJokers, ctx.thrown.count >= 5 ? 12 : 6, note: "\(ctx.thrown.count) thrown")
            }
        }

        // Bonuses.
        if jokersInHand == 0 {
            if !big.isEmpty {
                tally.add(.noJokers)
            } else if threes.contains(where: { $0.pattern == .allSets }) && !raised {
                tally.add(.smallNoJokers)
            }
        }
        if waitBonus { tally.add(.singleWaitFullyClosed) }

        situational(win, ctx, into: &tally)
        tally.lines += flowerLines(win.flowerTiles, bigFlowers: ctx.bigFlowers.count, seat: win.seatWind, options: ctx.options)
        tally.lines += jokerLines(aside: ctx.aside, held: ctx.held, bigFlowers: ctx.bigFlowers,
                                  thrown: nfnl && !byDiscarding ? thrownJokers : [], seat: win.seatWind, setup: setup)

        // A hand worth nothing at all, made without a joker, is worth a mủn for that.
        if tally.total == 0 && jokersInHand == 0 && standard { tally.add(.noJokersMosquito) }
        return tally
    }
}
