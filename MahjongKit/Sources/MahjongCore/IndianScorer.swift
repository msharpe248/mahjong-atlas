import Foundation

/// The sets and pairs an Indian hand is made of. Beside the usual pung, chow and kong there are
/// two sets that run across the suits, and a pair to go with them.
public enum IndianGroup: String, CaseIterable, Sendable, Identifiable {
    case pung, chow, kong, mixedChow, crochet, pair, knitPair

    public var id: String { rawValue }

    public enum Section: String, CaseIterable, Sendable {
        case sets = "Sets"
        case pairs = "The pair"
    }

    private var info: (name: String, section: Section, tiles: String, about: String) {
        switch self {
        case .pung: ("Pung", .sets, "3 tiles", "Three identical tiles. You may take any player's discard to make one.")
        case .chow: ("Chow", .sets, "3 tiles", "Three numbers in a row in one suit. You may take a discard to make one only from the player before you.")
        case .kong: ("Kong", .sets, "4 tiles", "Four identical tiles, with no joker among them. It counts as one set, and you draw a tile to make up for the fourth.")
        case .mixedChow: ("Mixed chow", .sets, "3 tiles", "Three numbers in a row, one from each suit: 2 of Bamboo, 3 of Dots, 4 of Characters. It is made from your own tiles and stays in your hand.")
        case .crochet: ("Crochet", .sets, "3 tiles", "A knit triple: the same number once in each of the three suits. It is made from your own tiles and stays in your hand.")
        case .pair: ("Pair", .pairs, "2 tiles", "Two identical tiles. Every hand needs one pair, and a joker can never be part of it.")
        case .knitPair: ("Knit pair", .pairs, "2 tiles", "The same number in two different suits. It may be the pair of your hand only when the hand also holds a crochet.")
        }
    }

    public var name: String { info.name }
    public var section: Section { info.section }
    public var size: String { info.tiles }
    public var summary: String { info.about }
    public var isSet: Bool { section == .sets }

    /// A few words for the list of what a finished hand was made of.
    var note: String {
        switch self {
        case .pung: "three alike"
        case .chow: "a run in one suit"
        case .kong: "four alike"
        case .mixedChow: "a run across the three suits"
        case .crochet: "the same number in all three suits"
        case .pair: "two alike"
        case .knitPair: "the same number in two suits"
        }
    }
}

/// Indian mahjong: four sets and a pair, where a set may also be a mixed chow or a crochet,
/// the pair may be knit when the hand holds a crochet, and (unless the match leaves them out)
/// the flowers and seasons are jokers: one to a set of three, never in a kong or a pair.
///
/// There is no scoring. The first complete hand wins the hand.
public enum IndianScorer {
    /// What winning a hand counts for in the match.
    public static let win = 1

    /// One group of a finished hand: its kind and its tiles, as face indices in the order to
    /// show them, with `joker` where a wild tile stands in.
    public struct Group: Sendable, Hashable {
        public var kind: IndianGroup
        public var tiles: [Int]
    }

    public static let joker = -1

    /// The order tiles are taken in: by number first, then by suit, then the winds and
    /// dragons. The lowest tile left is then always the lowest number left, so any set it
    /// belongs to, in one suit or across them, starts with it.
    private static let order: [Int] = (0..<9).flatMap { r in (0..<3).map { $0 * 9 + r } } + Array(27..<34)

    public static func isWinningShape(_ counts: [Int], melds: Int, jokers: Int = 0) -> Bool {
        reading(counts, need: 4 - melds, jokers: jokers) != nil
    }

    /// One way of reading concealed tiles as `need` sets and a pair, or nil if there is none.
    /// `counts` are the real tiles; `jokers` is how many wild tiles are held with them.
    public static func reading(_ counts: [Int], need: Int, jokers: Int = 0) -> [Group]? {
        guard need >= 0, counts.count >= 34, counts.prefix(34).reduce(0, +) + jokers == 3 * need + 2 else { return nil }
        var c = Array(counts.prefix(34))
        var groups: [Group] = []
        var wild = jokers
        var sets = 0
        var paired = false
        var crochets = 0
        var knit = false

        func go(_ from: Int) -> Bool {
            var p = from
            while p < 34 && c[order[p]] == 0 { p += 1 }
            if p == 34 {
                // Every joker has to be in a set, and a knit pair needs a crochet beside it.
                return sets == need && paired && wild == 0 && (!knit || crochets > 0)
            }
            let t = order[p]

            /// Tries one group that uses the lowest tile left. `shown` is the group as it
            /// would be laid out; the real tiles in it are taken from the hand.
            func take(_ kind: IndianGroup, _ shown: [Int]) -> Bool {
                let usesJoker = shown.contains(joker)
                if kind.isSet ? sets >= need : paired { return false }
                if usesJoker && wild == 0 { return false }
                let real = shown.filter { $0 != joker }
                for x in real { c[x] -= 1 }
                defer { for x in real { c[x] += 1 } }
                guard real.allSatisfy({ c[$0] >= 0 }) else { return false }
                if usesJoker { wild -= 1 }
                if kind.isSet { sets += 1 } else { paired = true }
                if kind == .crochet { crochets += 1 }
                if kind == .knitPair { knit = true }
                groups.append(Group(kind: kind, tiles: shown))
                if go(p) { return true }
                groups.removeLast()
                if kind == .knitPair { knit = false }
                if kind == .crochet { crochets -= 1 }
                if kind.isSet { sets -= 1 } else { paired = false }
                if usesJoker { wild += 1 }
                return false
            }

            if take(.pung, [t, t, t]) { return true }
            if t < 27 {
                let r = t % 9, s = t / 9
                let others = (0..<3).filter { $0 != s }
                let (a, b) = (others[0], others[1])
                if r <= 6 {
                    if take(.chow, [t, t + 1, t + 2]) { return true }
                    if take(.mixedChow, [t, a * 9 + r + 1, b * 9 + r + 2]) { return true }
                    if take(.mixedChow, [t, b * 9 + r + 1, a * 9 + r + 2]) { return true }
                }
                // Only the lowest suit can still find the number in both the others.
                if s == 0, take(.crochet, [t, 9 + r, 18 + r]) { return true }
                // The same sets with a joker for the missing tile. A joker beside two tiles
                // next to each other stands for the tile above them, or below when there is
                // none above.
                if r <= 7 {
                    if take(.chow, r == 7 ? [joker, t, t + 1] : [t, t + 1, joker]) { return true }
                    for x in others where take(.mixedChow, r == 7 ? [joker, t, x * 9 + r + 1] : [t, x * 9 + r + 1, joker]) { return true }
                }
                if r <= 6 {
                    if take(.chow, [t, joker, t + 2]) { return true }
                    for x in others where take(.mixedChow, [t, joker, x * 9 + r + 2]) { return true }
                }
                for x in others where x > s {
                    if take(.crochet, [t, x * 9 + r, joker]) { return true }
                }
            }
            if take(.pung, [t, t, joker]) { return true }
            if take(.pair, [t, t]) { return true }
            if t < 27 {
                let r = t % 9, s = t / 9
                for x in 0..<3 where x > s {
                    if take(.knitPair, [t, x * 9 + r]) { return true }
                }
            }
            return false
        }
        // The sets first, in the order found, and the pair last.
        return go(0) ? groups.filter(\.kind.isSet) + groups.filter { !$0.kind.isSet } : nil
    }

    /// What a finished hand is made of. There is nothing to add up: the hand wins, and counts
    /// one toward the match. Returns nil when the tiles are not a hand.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let jokers = win.concealed.filter { $0.isJoker || $0.isFlower }.count
        guard let groups = reading(win.concealed.counts34, need: 4 - win.melds.count, jokers: jokers) else { return nil }
        var made = groups.map(\.kind)
        made += win.melds.map { $0.kind == .chow ? .chow : $0.kind == .pung ? .pung : .kong }
        var lines = [ScoreLine(name: "Mahjong", detail: "four sets and a pair", points: Self.win)]
        for kind in [IndianGroup.crochet, .mixedChow, .chow, .pung, .kong, .knitPair, .pair] {
            let n = made.filter { $0 == kind }.count
            if n > 0 { lines.append(ScoreLine(name: n > 1 ? "\(kind.name) ×\(n)" : kind.name, detail: kind.note, points: 0)) }
        }
        return HandScore(lines: lines, points: Self.win)
    }

    /// Fewest tiles still needed to make `need` sets and a pair: 0 is a complete hand, 1 a
    /// hand that is fishing. A joker finishes any two tiles that are two thirds of a set, one
    /// joker to a set, and is no use to the pair.
    public static func distance(_ counts: [Int], need: Int, jokers: Int = 0) -> Int {
        nearest(counts, need: need, jokers: jokers, record: false).distance
    }

    /// One piece of the nearest way to a hand: a whole set, two thirds of one, or the pair.
    struct Step {
        enum Kind { case whole, part, pair }
        var kind: Kind
        var tiles: [Int]
    }

    /// The count behind `distance`, and when `record` is set the pieces that give it, in the
    /// order found. Jokers go to the first of the part-made sets.
    static func nearest(_ counts: [Int], need: Int, jokers: Int, record: Bool) -> (distance: Int, steps: [Step]) {
        var path: [Step] = []
        var bestPath: [Step] = []
        var c = Array(counts.prefix(34))
        let target = 2 * need + 1
        var best = 0
        var remaining = c.reduce(0, +)
        var sets = 0
        var partials = 0
        /// 0 for no pair yet, 1 for two alike, 2 for a knit pair.
        var pair = 0
        /// Crochets, whole or two thirds made: what a knit pair needs beside it.
        var crochets = 0

        func go(_ from: Int) {
            // Jokers go to the part-made sets first.
            let filled = min(jokers, partials, need - sets)
            let made = sets + filled
            let hasPair = pair == 1 || (pair == 2 && crochets > 0)
            let value = 2 * made + min(partials - filled, need - made) + (hasPair ? 1 : 0)
            if value > best {
                best = value
                if record { bestPath = path }
            }
            if best >= target { return }
            // The most the tiles left could add: pairs of tiles a joker turns into sets, then
            // sets of three, then one part-made set, and a pair if there is none yet.
            let spare = min(jokers - filled, remaining / 2)
            let rest = remaining - 2 * spare
            if value + 2 * spare + (rest / 3) * 2 + min(rest % 3, 1) + (hasPair ? 0 : 1) <= best { return }
            var p = from
            while p < 34 && c[order[p]] == 0 { p += 1 }
            if p == 34 { return }
            let t = order[p]

            func with(_ tiles: [Int], _ body: () -> Void) {
                for x in tiles { c[x] -= 1 }
                if tiles.allSatisfy({ c[$0] >= 0 }) {
                    remaining -= tiles.count
                    body()
                    remaining += tiles.count
                }
                for x in tiles { c[x] += 1 }
            }
            func whole(_ tiles: [Int], crochet: Bool = false) {
                guard sets < need else { return }
                with(tiles) {
                    sets += 1; if crochet { crochets += 1 }
                    if record { path.append(Step(kind: .whole, tiles: tiles)) }
                    go(p)
                    if record { path.removeLast() }
                    sets -= 1; if crochet { crochets -= 1 }
                }
            }
            func part(_ tiles: [Int], crochet: Bool = false) {
                guard sets + partials < need else { return }
                with(tiles) {
                    partials += 1; if crochet { crochets += 1 }
                    if record { path.append(Step(kind: .part, tiles: tiles)) }
                    go(p)
                    if record { path.removeLast() }
                    partials -= 1; if crochet { crochets -= 1 }
                }
            }
            func pairing(_ tiles: [Int], knit: Bool) {
                guard pair == 0 else { return }
                with(tiles) {
                    pair = knit ? 2 : 1
                    if record { path.append(Step(kind: .pair, tiles: tiles)) }
                    go(p)
                    if record { path.removeLast() }
                    pair = 0
                }
            }

            whole([t, t, t])
            if t < 27 {
                let r = t % 9, s = t / 9
                let others = (0..<3).filter { $0 != s }
                let (a, b) = (others[0], others[1])
                if r <= 6 {
                    whole([t, t + 1, t + 2])
                    whole([t, a * 9 + r + 1, b * 9 + r + 2])
                    whole([t, b * 9 + r + 1, a * 9 + r + 2])
                }
                if s == 0 { whole([t, 9 + r, 18 + r], crochet: true) }
                pairing([t, t], knit: false)
                part([t, t])
                if r <= 7 {
                    part([t, t + 1])
                    for x in others { part([t, x * 9 + r + 1]) }
                }
                if r <= 6 {
                    part([t, t + 2])
                    for x in others { part([t, x * 9 + r + 2]) }
                }
                for x in others where x > s {
                    part([t, x * 9 + r], crochet: true)
                    pairing([t, x * 9 + r], knit: true)
                }
            } else {
                pairing([t, t], knit: false)
                part([t, t])
            }
            // Or the tile is not part of anything.
            let held = c[t]
            c[t] = 0; remaining -= held
            go(p + 1)
            c[t] = held; remaining += held
        }
        go(0)
        return (target - min(best, target), bestPath)
    }

    /// What three tiles make in this game, or nil if they are not a set.
    static func kind(of tiles: [Int]) -> IndianGroup? {
        guard tiles.count == 3 else { return nil }
        let t = tiles.sorted()
        if t[0] == t[2] { return .pung }
        guard t[2] < 27 else { return nil }
        let ranks = t.map { $0 % 9 }.sorted(), suits = Set(t.map { $0 / 9 })
        let row = ranks[1] == ranks[0] + 1 && ranks[2] == ranks[1] + 1
        if suits.count == 1 { return row ? .chow : nil }
        guard suits.count == 3 else { return nil }
        if row { return .mixedChow }
        return ranks[0] == ranks[2] ? .crochet : nil
    }

    // MARK: Sets with a joker in them

    /// The real tiles that could take the joker's place in a set of three: the same tile for
    /// a pung, and whichever tiles would make the run for a chow.
    static func replacements(for real: [TileFace], chow: Bool) -> [TileFace] {
        guard real.count == 2 else { return [] }
        let (low, high) = (min(real[0], real[1]), max(real[0], real[1]))
        guard chow else { return low == high ? [low] : [] }
        guard let suit = low.suit, high.suit == suit, let a = low.rank, let b = high.rank else { return [] }
        if b - a == 2 { return [.suited(suit, a + 1)] }
        guard b - a == 1 else { return [] }
        return [a - 1, b + 1].filter { (1...9).contains($0) }.map { .suited(suit, $0) }
    }

    /// Whether two real tiles and a joker make a set that may be put on the table: a pung or
    /// a chow. Mixed chows and crochets are never shown.
    static func exposable(_ a: TileFace, _ b: TileFace) -> Meld.Kind? {
        if a == b && a.index < 34 { return .pung }
        guard let s = a.suit, b.suit == s, let x = a.rank, let y = b.rank, abs(x - y) <= 2, x != y else { return nil }
        return .chow
    }

    /// The tiles of a chow with a joker in it, in the order to show them, and the tile the
    /// run starts on. A joker beside two tiles next to each other goes above them, or below
    /// when there is nothing above.
    static func arrange(chow real: [Tile], joker: Tile) -> (tiles: [Tile], face: TileFace) {
        let sorted = real.sorted { ($0.face, $0.id) < ($1.face, $1.id) }
        guard sorted.count == 2, let suit = sorted[0].face.suit, let a = sorted[0].face.rank, let b = sorted[1].face.rank else {
            return (sorted + [joker], sorted.first?.face ?? joker.face)
        }
        if b - a == 2 { return ([sorted[0], joker, sorted[1]], sorted[0].face) }
        if b == 9 { return ([joker] + sorted, .suited(suit, a - 1)) }
        return (sorted + [joker], sorted[0].face)
    }
}
