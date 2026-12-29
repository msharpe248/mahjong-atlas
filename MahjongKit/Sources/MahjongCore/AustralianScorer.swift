import Foundation

/// One line of the Australian sheet: a hand a player can go out with.
public struct AustralianHand: Sendable, Identifiable {
    /// What a player may take from the discards on the way to the hand. The last tile, the one
    /// that completes it, may always be a discard.
    public enum Exposure: Sendable {
        /// Every other tile comes from the wall.
        case concealed
        /// Pungs and kongs may be claimed.
        case pungs
        /// Pungs, kongs and the one chow may be claimed (the Basic Hand).
        case basic
        /// Any set may be claimed (an added hand that says so).
        case open

        public var label: String {
            switch self {
            case .concealed: "Concealed"
            case .pungs: "Pungs may be claimed"
            case .basic: "Pungs and one chow may be claimed"
            case .open: "Sets may be claimed"
            }
        }
    }

    public let id: Int
    public let name: String
    public let section: String
    public let text: String
    public private(set) var exposure: Exposure
    let variants: [AustralianScorer.Variant]
    /// Every tile that some reading of the hand can use, as bits.
    let mask: UInt64
    /// How many tiles the hand has: fourteen, or seventeen where sixteen are held.
    public let size: Int
    /// The readings for each seat, East first, where the hand asks for the player's own wind.
    let bySeat: [[AustralianScorer.Variant]]?
    /// An added hand: what it is worth under the rules being played.
    public var value: HandValue?
    /// The last tile must be the player's own draw.
    public var selfDrawnOnly = false
    /// Other names the same tiles go by in the sets below the one this came from.
    public var alsoCalled: [String] = []
    /// The pattern an added hand was written as.
    public var pattern: String?
    /// An added hand written in more than one way, with no words of its own: each way in
    /// words, in the order written. Empty otherwise.
    public internal(set) var ways: [String] = []
    /// Where each way's readings end among the readings for a seat, East first: one row for
    /// every seat where the hand does not ask for the player's own wind.
    var wayEnds: [[Int]] = []
    /// The hand may be played with sets claimed, but in this game only concealed: with a set
    /// claimed it is worth less than a hand needs to go out.
    public private(set) var keptConcealed = false

    init(id: Int, name: String, section: String, text: String, exposure: Exposure, variants: [AustralianScorer.Variant], mask: UInt64,
         bySeat: [[AustralianScorer.Variant]]? = nil) {
        self.id = id
        self.name = name
        self.section = section
        self.text = text
        self.exposure = exposure
        self.variants = variants
        self.mask = mask
        self.size = variants.first?.size ?? 14
        self.bySeat = bySeat
    }

    /// Whether this is one of the hands the game comes with.
    public var isBuiltIn: Bool { id < AustralianHand.firstAddedID }
    /// Added hands are numbered from here, so that the hands the game comes with keep theirs.
    public static let firstAddedID = 1000

    func readings(_ seat: Wind) -> [AustralianScorer.Variant] { bySeat?[seat.rawValue] ?? variants }

    /// What the hand asks for, said as the way of making it that was made: `way` counts the
    /// ways the hand is written in, from nought. The whole text where the hand is written
    /// one way, has words of its own, or no way is given.
    public func text(way: Int?) -> String {
        guard let way, ways.indices.contains(way) else { return text }
        return ways[way]
    }

    /// The hand as it is played where a hand must be worth `minimum` to go out. `plain` is
    /// what a hand with no value of its own is worth. Nil if it can never be worth enough. A
    /// hand that is worth enough only while no set has been claimed is kept concealed.
    public func played(atLeast minimum: Int, plain: Int?) -> AustralianHand? {
        guard minimum > 0 else { return self }
        guard let most = value?.value ?? plain else { return self }
        guard most >= minimum else { return nil }
        guard exposure != .concealed, let claimed = value?.exposed, claimed < minimum else { return self }
        var kept = self
        kept.exposure = .concealed
        kept.keptConcealed = true
        return kept
    }
}

extension Array where Element == AustralianHand {
    /// The hands of these that can go out where a hand must be worth `minimum`.
    public func played(atLeast minimum: Int, plain: Int?) -> [AustralianHand] {
        minimum > 0 ? compactMap { $0.played(atLeast: minimum, plain: plain) } : self
    }
}

/// What an added hand is worth: for going out, for being left one tile from it, and for either
/// when sets were claimed on the way.
public struct HandValue: Codable, Hashable, Sendable {
    public var value: Int
    public var fishing: Int?
    public var exposed: Int?
    public var exposedFishing: Int?

    public init(value: Int, fishing: Int? = nil, exposed: Int? = nil, exposedFishing: Int? = nil) {
        self.value = value
        self.fishing = fishing
        self.exposed = exposed
        self.exposedFishing = exposedFishing
    }

    /// The amount for going out, given whether any set was claimed.
    public func won(exposed claimed: Bool) -> Int { claimed ? exposed ?? value : value }
    public func fished(exposed claimed: Bool) -> Int? { claimed ? exposedFishing ?? fishing : fishing }
}

/// A hand on the sheet laid out with one player's tiles, for showing how far along it is.
public struct AustralianLayout: Sendable {
    public enum Slot: Sendable, Equatable {
        /// A tile the player has, in hand or on the table.
        case held(TileFace)
        /// A tile still needed, where no other will do.
        case missing(TileFace)
        /// A tile still needed: any one of these.
        case oneOf([TileFace])
        /// A tile still needed, with too many possibilities to list.
        case blank
    }

    /// One part of the hand: a set, a pair, a run.
    public struct Group: Sendable {
        /// What the part is ("mixed chow"), or nothing where the tiles speak for themselves.
        public var word: String
        public var onTable = false
        public var slots: [Slot]
        /// Besides the slots, this many more tiles, any different ones of `anyOf`.
        public var anyCount = 0
        public var anyOf: [TileFace] = []
        /// Besides the slots, any one of these sets of tiles.
        public var either: [[TileFace]] = []

        /// Tiles this part still needs.
        public var short: Int {
            slots.reduce(0) { n, slot in if case .held = slot { n } else { n + 1 } } + anyCount + (either.first?.count ?? 0)
        }
    }

    public var hand: AustralianHand
    public var away: Int
    public var groups: [Group]
    /// Tiles in hand that this hand has no use for.
    public var spare: [TileFace]
}

/// Reads hands for the Australian game, which is played from a sheet: the Basic Hand, or one of
/// the special hands. There is no adding up of sets. A hand on the sheet is made or it is not,
/// and points go on each player's own score for Mahjong, for fishing, and for flowers and kongs.
///
/// Each hand is described as parts (a pung of any wind, a chow in the first suit, a pair of
/// dragons), and a part as the tile groups that would do for it. Matching a player's tiles is a
/// search for one group per part; the same search, allowed to leave parts unfinished, counts how
/// far away a hand is.
public enum AustralianScorer {
    public static let mahjong = 6
    public static let selfPicked = 2
    public static let fishing = 3
    public static let kong = 1
    public static let ownFlower = 1
    public static let bouquet = 4

    // MARK: Parts

    struct Part: Sendable {
        enum Kind: Sendable { case loose, pung, chow }
        var kind: Kind
        /// The tile groups that would fill this part, as face indices.
        var options: [[Int]]
        /// Parts with the same non-zero number are interchangeable and sit side by side; they
        /// take their options in order, so the same reading is not tried twice.
        var group = 0
        /// Two parts of the group may take the same option (two identical chows).
        var repeats = false
        /// What to call the part when a hand is laid out for the player ("mixed chow").
        var word = ""
        /// The options are numbers in a fixed order, dealt out among the suits.
        var ordered = false
        var size: Int { options[0].count }
    }

    struct Variant: Sendable {
        var parts: [Part]
        /// Numbers that run across the suits, with no two neighbours in the same suit.
        var run: [Int]
        var mask: UInt64
        /// The most copies of each tile any reading could use.
        var most: [Int]
        let size: Int

        init(_ parts: [Part], run: [Int] = []) {
            self.parts = parts
            self.run = run
            self.size = parts.reduce(run.count) { $0 + $1.size }
            var most = [Int](repeating: 0, count: 34)
            for p in parts {
                var here = [Int](repeating: 0, count: 34)
                for o in p.options {
                    var i = 0
                    while i < o.count {
                        var j = i
                        while j < o.count && o[j] == o[i] { j += 1 }
                        here[o[i]] = max(here[o[i]], j - i)
                        i = j
                    }
                }
                for t in 0..<34 { most[t] += here[t] }
            }
            for s in 0..<3 { for r in Set(run) { most[s * 9 + r - 1] += 1 } }
            var m: UInt64 = 0
            for t in 0..<34 {
                most[t] = min(most[t], 4)
                if most[t] > 0 { m |= 1 << UInt64(t) }
            }
            mask = m
            self.most = most
        }

        /// No reading of this can use more of these tiles than this.
        func ceiling(_ counts: [Int]) -> Int {
            var n = 0
            for t in 0..<34 where counts[t] > 0 { n += min(counts[t], most[t]) }
            return min(n, size)
        }
    }

    private struct Search {
        var rem: [Int]
        var need: [Int]
        var left: Int
        let parts: [Part]
        let run: [Int]
        let exact: Bool
        var budget: Int
        /// Keep the reading as well as its size.
        var record = false
        var tail: [Int] = []
        var best = -1
        var path: [Step] = []
        var bestPath: [Step] = []
        /// The suit each number of the mixed run took in the best reading, and whether the
        /// tile is in hand.
        var bestRun: [(suit: Int, held: Bool)] = []

        static let blank = Int.max

        mutating func solve() -> Int {
            tail = [Int](repeating: run.count, count: parts.count + 1)
            for i in stride(from: parts.count - 1, through: 0, by: -1) { tail[i] = tail[i + 1] + parts[i].size }
            go(0, 0, -1, 0)
            return best
        }

        /// `last` is the option the part before took, and `used` the options already taken by
        /// the parts of this part's group.
        private mutating func go(_ i: Int, _ matched: Int, _ last: Int, _ used: UInt64) {
            guard budget > 0 else { return }
            budget -= 1
            if matched + min(tail[i], left) <= best { return }
            if i == parts.count {
                var total = matched
                if !run.isEmpty {
                    let gain = runGain()
                    if exact && gain < run.count { return }
                    total += gain
                }
                if total > best {
                    best = total
                    if record {
                        bestPath = path
                        bestRun = run.isEmpty ? [] : runPick()
                    }
                }
                return
            }
            let p = parts[i]
            var start = 0
            let grouped = i > 0 && p.group != 0 && parts[i - 1].group == p.group
            if grouped {
                // Reading a finished hand, a group takes its options in order, so that no
                // reading is tried twice. Counting how far away a hand is, the best fits go
                // first in any order, and only a part left empty has to come last.
                if last == Search.blank {
                    start = p.options.count
                } else if exact, last >= 0 {
                    start = p.repeats ? last : last + 1
                }
            }
            let taken = grouped ? used : 0
            let tracks = !exact && !p.repeats && p.group != 0 && p.options.count <= 64
            // The options that take most from the hand are tried first, so that a good reading
            // turns up early and rules out the rest.
            let size = p.size
            var lowest = exact ? size : 1
            var gots = [UInt8](repeating: 0, count: p.options.count)
            var top = 0
            if start < p.options.count {
                for j in start..<p.options.count {
                    let got = overlap(p.options[j])
                    gots[j] = UInt8(got)
                    top = max(top, got)
                }
            }
            // Anything much worse than the best fit here is not worth following.
            if !exact { lowest = max(1, top - 1) }
            var want = top
            while want >= lowest {
                var j = start
                while j < p.options.count {
                    let o = p.options[j]
                    if Int(gots[j]) == want && !(tracks && taken & (1 << UInt64(j)) != 0) {
                        var took: UInt16 = 0
                        var fits = true
                        for (k, t) in o.enumerated() {
                            need[t] += 1
                            if need[t] > 4 { fits = false }
                            if rem[t] > 0 {
                                rem[t] -= 1
                                took |= 1 << UInt16(k)
                            }
                        }
                        if fits {
                            left -= want
                            if record { path.append(Step(option: o, took: took)) }
                            go(i + 1, matched + want, j, tracks ? taken | (1 << UInt64(j)) : taken)
                            if record { path.removeLast() }
                            left += want
                        }
                        for (k, t) in o.enumerated() {
                            need[t] -= 1
                            if took & (1 << UInt16(k)) != 0 { rem[t] += 1 }
                        }
                    }
                    j += 1
                }
                want -= 1
            }
            // None of this part is in hand yet.
            if !exact {
                if record { path.append(Step(option: [], took: 0)) }
                go(i + 1, matched, Search.blank, taken)
                if record { path.removeLast() }
            }
        }

        /// How many tiles of `o` the tiles left in hand would supply.
        private func overlap(_ o: [Int]) -> Int {
            var got = 0
            var i = 0
            while i < o.count {
                var j = i
                while j < o.count && o[j] == o[i] { j += 1 }
                got += min(rem[o[i]], j - i)
                i = j
            }
            return got
        }

        /// The most tiles of the mixed run the tiles left over can supply.
        private func runGain() -> Int {
            var dp = [0, 0, 0]
            for (i, r) in run.enumerated() {
                var next = [0, 0, 0]
                for s in 0..<3 {
                    let have = rem[s * 9 + r - 1] > 0 ? 1 : 0
                    let before = i == 0 ? 0 : max(dp[(s + 1) % 3], dp[(s + 2) % 3])
                    next[s] = before + have
                }
                dp = next
            }
            return dp.max() ?? 0
        }

        /// The same count as `runGain`, kept as the suit chosen for each number.
        private func runPick() -> [(suit: Int, held: Bool)] {
            var dp = [[Int]]()
            for (i, r) in run.enumerated() {
                dp.append((0..<3).map { s in
                    let have = rem[s * 9 + r - 1] > 0 ? 1 : 0
                    return (i == 0 ? 0 : max(dp[i - 1][(s + 1) % 3], dp[i - 1][(s + 2) % 3])) + have
                })
            }
            var out: [(suit: Int, held: Bool)] = []
            var suit = (0..<3).max { dp[run.count - 1][$0] < dp[run.count - 1][$1] } ?? 0
            for i in stride(from: run.count - 1, through: 0, by: -1) {
                out.append((suit, rem[suit * 9 + run[i] - 1] > 0))
                if i > 0 {
                    let a = (suit + 1) % 3, b = (suit + 2) % 3
                    suit = dp[i - 1][a] >= dp[i - 1][b] ? a : b
                }
            }
            return out.reversed()
        }
    }

    /// One part of a reading: the option it took, and which of that option's tiles are in hand
    /// (a bit for each). An empty option is a part with nothing in hand yet.
    struct Step {
        var option: [Int]
        var took: UInt16
    }

    /// The best reading a search found.
    private struct Found {
        /// The parts left for the concealed tiles, once the sets on the table have taken theirs.
        var parts: [Part] = []
        var steps: [Step] = []
        var run: [(suit: Int, held: Bool)] = []
    }

    /// The most tiles of one reading the player already has, sets on the table included at
    /// three each. Nil if the sets on the table cannot be part of it.
    private static func matched(_ v: Variant, counts: [Int], melds: [ChineseMeld], exact: Bool, budget: Int, floor: Int = -1,
                                record: Bool = false, found: inout Found) -> Int? {
        var best: Int?
        var bestFound = Found()
        func place(_ m: Int, _ parts: [Part], _ need: [Int]) {
            if m == melds.count {
                var search = Search(rem: counts, need: need, left: counts.reduce(0, +), parts: parts, run: v.run, exact: exact, budget: budget,
                                    record: record)
                // Only a reading better than one already found is of any interest.
                let seed = max(floor, best ?? -1) - 3 * melds.count
                search.best = seed
                let got = search.solve()
                // Nothing better than what was already known.
                if got == seed && !exact { if best == nil { best = got + 3 * melds.count }; return }
                guard got >= 0 else { return }
                if got + 3 * melds.count > (best ?? -1) {
                    best = got + 3 * melds.count
                    bestFound = Found(parts: parts, steps: search.bestPath, run: search.bestRun)
                }
                return
            }
            let meld = melds[m]
            let f = meld.face.index
            let tiles = meld.kind == .chow ? [f, f + 1, f + 2] : [f, f, f]
            var tried = Set<Int>()
            for (i, p) in parts.enumerated() where p.kind == (meld.kind == .chow ? .chow : .pung) {
                if p.group != 0 && !tried.insert(p.group).inserted { continue }
                guard p.options.contains(tiles) else { continue }
                var rest = parts
                rest.remove(at: i)
                var n = need
                // A kong uses all four, so none is left for anything else.
                if meld.kind == .kong { n[f] += 4 } else { for t in tiles { n[t] += 1 } }
                guard n[f] <= 4 else { continue }
                place(m + 1, rest, n)
            }
        }
        place(0, v.parts, [Int](repeating: 0, count: 34))
        found = bestFound
        return best
    }

    private static func allows(_ hand: AustralianHand, _ melds: [ChineseMeld]) -> Bool {
        switch hand.exposure {
        case .concealed: melds.allSatisfy { $0.kind == .kong && $0.concealed }
        case .pungs: melds.allSatisfy { $0.kind != .chow }
        case .basic, .open: true
        }
    }

    private static func bits(_ counts: [Int], _ melds: [ChineseMeld]) -> UInt64 {
        var m: UInt64 = 0
        for t in 0..<34 where counts[t] > 0 { m |= 1 << UInt64(t) }
        for meld in melds {
            let f = meld.face.index
            for t in meld.kind == .chow ? [f, f + 1, f + 2] : [f] { m |= 1 << UInt64(t) }
        }
        return m
    }

    // MARK: Reading hands

    /// Whether these concealed tiles, with the sets on the table, are exactly `hand`. Returns
    /// the concealed tiles part by part if so.
    public static func reading(_ hand: AustralianHand, counts: [Int], melds: [ChineseMeld], seat: Wind = .east) -> [[Int]]? {
        guard counts.reduce(0, +) + 3 * melds.count == hand.size else { return nil }
        return reading(hand, counts: counts, melds: melds, have: bits(counts, melds), seat: seat)
    }

    private static func reading(_ hand: AustralianHand, counts: [Int], melds: [ChineseMeld], have: UInt64, seat: Wind) -> [[Int]]? {
        guard have & ~hand.mask == 0, allows(hand, melds) else { return nil }
        for v in hand.readings(seat) where have & ~v.mask == 0 {
            var found = Found()
            if matched(v, counts: counts, melds: melds, exact: true, budget: 200_000, record: true, found: &found) == hand.size {
                // Whatever the parts did not take is the run across the suits.
                let path = found.steps.map(\.option)
                var rest = counts
                for group in path { for t in group { rest[t] -= 1 } }
                let run = (0..<34).filter { rest[$0] > 0 }.sorted { ($0 % 9, $0) < ($1 % 9, $1) }
                return path + (run.isEmpty ? [] : [run])
            }
        }
        return nil
    }

    /// Which of the ways `hand` is written in these tiles make: the first, counting from
    /// nought. Nil where the hand is written one way, or the tiles do not make it.
    public static func way(of hand: AustralianHand, counts: [Int], melds: [ChineseMeld], seat: Wind = .east) -> Int? {
        guard !hand.ways.isEmpty, counts.reduce(0, +) + 3 * melds.count == hand.size, allows(hand, melds) else { return nil }
        let ends = hand.wayEnds.count > 1 ? hand.wayEnds[seat.rawValue] : hand.wayEnds.first ?? []
        let have = bits(counts, melds)
        for (index, v) in hand.readings(seat).enumerated() where have & ~v.mask == 0 {
            var found = Found()
            if matched(v, counts: counts, melds: melds, exact: true, budget: 200_000, record: false, found: &found) == hand.size {
                return ends.firstIndex { index < $0 }
            }
        }
        return nil
    }

    /// The hand on the sheet that these tiles make. `crossed` are the hands this player has
    /// already won with, which cannot be used again. When the tiles make more than one hand,
    /// a special hand is counted before the Basic Hand, which is the easiest to make again.
    ///
    /// `sheet` is the hands in play, in the order that settles a tie. With `valued`, the hand
    /// worth most is the one counted. `selfDrawn` says how the last tile came, where that is
    /// known: some added hands must be finished from the wall.
    public static func made(_ counts: [Int], melds: [ChineseMeld], crossed: Set<Int> = [], sheet: [AustralianHand] = hands,
                            seat: Wind = .east, selfDrawn: Bool? = nil, valued: Bool = false) -> AustralianHand? {
        let total = counts.reduce(0, +) + 3 * melds.count
        var basic: AustralianHand?
        var best: AustralianHand?
        let have = bits(counts, melds)
        let claimed = melds.contains { !($0.kind == .kong && $0.concealed) }
        for hand in sheet where hand.size == total && have & ~hand.mask == 0 && !crossed.contains(hand.id) {
            if hand.selfDrawnOnly, selfDrawn == false { continue }
            guard reading(hand, counts: counts, melds: melds, have: have, seat: seat) != nil else { continue }
            if hand.exposure == .basic { basic = basic ?? hand; continue }
            guard valued else { return hand }
            if let b = best, (b.value?.won(exposed: claimed) ?? 0) >= (hand.value?.won(exposed: claimed) ?? 0) { continue }
            best = hand
        }
        return best ?? basic
    }

    public static func isWinningShape(_ counts: [Int], melds: [ChineseMeld], crossed: Set<Int> = [], sheet: [AustralianHand] = hands,
                                      seat: Wind = .east, selfDrawn: Bool? = nil) -> Bool {
        made(counts, melds: melds, crossed: crossed, sheet: sheet, seat: seat, selfDrawn: selfDrawn) != nil
    }

    /// Tiles `hand` still needs, or nil if the sets on the table have ruled it out.
    public static func distance(_ hand: AustralianHand, counts: [Int], melds: [ChineseMeld], seat: Wind = .east) -> Int? {
        return nearestReading(hand, counts: counts, melds: melds, record: false, seat: seat)?.away
    }

    /// The reading of `hand` that uses most of these tiles, found the same way whether or not
    /// the reading itself is kept, so that a hand laid out for the player is never a different
    /// distance away from the one the helper strip gave.
    private static func nearestReading(_ hand: AustralianHand, counts: [Int], melds: [ChineseMeld], record: Bool, seat: Wind = .east) -> (away: Int, found: Found, run: [Int])? {
        let variants = hand.readings(seat)
        guard allows(hand, melds) else { return nil }
        let have = bits(counts, melds)
        guard have & hand.mask != 0 || melds.isEmpty else { return nil }
        var best: Int?
        var kept = Found()
        var run: [Int] = []
        // The readings that could use most of the hand first; the rest are then ruled out
        // without being searched.
        let order = variants.indices.map { (ceiling: variants[$0].ceiling(counts) + 3 * melds.count, index: $0) }
            .sorted { $0.ceiling > $1.ceiling }
        for (ceiling, index) in order {
            if let b = best, ceiling <= b { break }
            var found = Found()
            if let got = matched(variants[index], counts: counts, melds: melds, exact: false, budget: 250, floor: best ?? -1,
                                 record: record, found: &found),
               got > (best ?? -1) {
                best = got
                kept = found
                run = variants[index].run
            }
        }
        return best.map { (hand.size - $0, kept, run) }
    }

    /// `hand` laid out with these tiles: each part of it with the tiles already in place and the
    /// ones still to come, and the tiles the hand has no use for. It is the same reading that
    /// `distance` counts. Nil if the sets on the table have ruled the hand out.
    public static func layout(_ hand: AustralianHand, counts: [Int], melds: [ChineseMeld], seat: Wind = .east) -> AustralianLayout? {
        guard let (away, found, run) = nearestReading(hand, counts: counts, melds: melds, record: true, seat: seat) else { return nil }
        var groups: [AustralianLayout.Group] = []
        var spare = counts
        // Every tile the reading has spoken for, in hand or not: no more than four of a tile.
        var total = [Int](repeating: 0, count: 34)

        for meld in melds {
            let f = meld.face.index
            let tiles = meld.kind == .chow ? [f, f + 1, f + 2] : [Int](repeating: f, count: meld.kind == .kong ? 4 : 3)
            for t in tiles { total[t] += 1 }
            groups.append(.init(word: meld.kind.rawValue, onTable: true, slots: tiles.map { .held(TileFace(index: $0)) }))
        }
        for step in found.steps { for t in step.option { total[t] += 1 } }
        for (i, r) in run.enumerated() where i < found.run.count { total[found.run[i].suit * 9 + r - 1] += 1 }

        /// A run dealt out among the suits: the tiles in hand, and for each gap the suits that
        /// would not match a neighbour already in hand.
        func runSlots(_ ranks: [Int], _ suits: [Int?]) -> [AustralianLayout.Slot] {
            ranks.indices.map { i in
                if let s = suits[i] { return .held(TileFace(index: s * 9 + ranks[i] - 1)) }
                let beside = [i > 0 ? suits[i - 1] : nil, i + 1 < ranks.count ? suits[i + 1] : nil].compactMap { $0 }
                let open = (0..<3).filter { !beside.contains($0) }.map { TileFace(index: $0 * 9 + ranks[i] - 1) }
                switch open.count {
                case 1: return .missing(open[0])
                case 2: return .oneOf(open)
                default: return .blank
                }
            }
        }

        for (k, part) in found.parts.enumerated() where k < found.steps.count {
            let step = found.steps[k]
            let held = step.option.indices.filter { step.took & (1 << UInt16($0)) != 0 }.map { step.option[$0] }
            for t in held { spare[t] -= 1 }
            var group = AustralianLayout.Group(word: part.word, slots: held.map { .held(TileFace(index: $0)) })
            let short = part.size - held.count
            defer { groups.append(group) }
            guard short > 0 else { continue }
            if part.ordered {
                let ranks = part.options[0].map { $0 % 9 + 1 }
                group.slots = runSlots(ranks, ranks.indices.map { i in
                    !step.option.isEmpty && step.took & (1 << UInt16(i)) != 0 ? step.option[i] / 9 : nil
                })
                continue
            }
            // Every way of finishing the part that keeps the tiles already in it.
            let taken = part.group != 0 && !part.repeats
                ? Set(found.parts.indices.filter { $0 != k && found.parts[$0].group == part.group && $0 < found.steps.count }
                    .map { found.steps[$0].option }.filter { !$0.isEmpty })
                : []
            var fills: [[Int]] = []
            for option in part.options where !taken.contains(option) {
                var rest = option
                var keeps = true
                for t in held {
                    if let at = rest.firstIndex(of: t) { rest.remove(at: at) } else { keeps = false; break }
                }
                guard keeps else { continue }
                var after = total
                for t in step.option { after[t] -= 1 }
                for t in option { after[t] += 1 }
                guard option.allSatisfy({ after[$0] <= 4 }) else { continue }
                if !fills.contains(rest) { fills.append(rest) }
            }
            let faces = { (tiles: [Int]) in tiles.map(TileFace.init(index:)) }
            let pool = Set(fills.flatMap { $0 }).sorted()
            var ways = 1
            for i in 0..<short { ways = ways * (pool.count - i) / (i + 1) }
            if fills.count == 1 {
                // Only these tiles will do: show the part in its own order, gaps and all.
                var left = held
                group.slots = (step.option.isEmpty ? held + fills[0] : step.option).map { t in
                    if let at = left.firstIndex(of: t) { left.remove(at: at); return .held(TileFace(index: t)) }
                    return .missing(TileFace(index: t))
                }
            } else if short == 1, (2...7).contains(pool.count) {
                group.slots.append(.oneOf(faces(pool)))
            } else if short > 1, pool.count <= 7, fills.count == ways, fills.allSatisfy({ Set($0).count == short }) {
                // Any of these, as long as they differ.
                group.anyCount = short
                group.anyOf = faces(pool)
            } else if (2...3).contains(fills.count) {
                group.either = fills.map(faces)
            } else {
                group.slots += [AustralianLayout.Slot](repeating: .blank, count: short)
            }
        }
        if !run.isEmpty, found.run.count == run.count {
            for (i, r) in run.enumerated() where found.run[i].held { spare[found.run[i].suit * 9 + r - 1] -= 1 }
            groups.append(.init(word: "mixed run", slots: runSlots(run, found.run.map { $0.held ? $0.suit : nil })))
        }
        return AustralianLayout(hand: hand, away: away, groups: groups,
                                spare: (0..<34).flatMap { t in [TileFace](repeating: TileFace(index: t), count: max(0, spare[t])) })
    }

    /// Whether any hand not yet crossed off could still be made with these sets on the table.
    public static func canStillMake(_ melds: [ChineseMeld], crossed: Set<Int> = [], sheet: [AustralianHand] = hands, seat: Wind = .east) -> Bool {
        let none = [Int](repeating: 0, count: 34)
        return sheet.contains { !crossed.contains($0.id) && distance($0, counts: none, melds: melds, seat: seat) != nil }
    }

    /// The hands nearest to these tiles, nearest first. Hands as near as each other keep the
    /// order of the sheet.
    public static func nearest(_ counts: [Int], melds: [ChineseMeld], crossed: Set<Int> = [], limit: Int = 5, sheet: [AustralianHand] = hands,
                               seat: Wind = .east) -> [(hand: AustralianHand, away: Int)] {
        sheet.enumerated().filter { !crossed.contains($0.element.id) }
            .compactMap { at, hand in distance(hand, counts: counts, melds: melds, seat: seat).map { (hand: hand, away: $0, at: at) } }
            .sorted { ($0.away, $0.at) < ($1.away, $1.at) }
            .prefix(limit).map { (hand: $0.hand, away: $0.away) }
    }

    // MARK: Points

    /// The points a player has for the flowers and seasons beside them, whether or not they go
    /// out: one for each that carries their own seat's number, and four for a whole bouquet.
    public static func bonusLines(flowers: [TileFace], seat: Wind) -> [ScoreLine] {
        var lines: [ScoreLine] = []
        let own = flowers.filter { $0.flowerNumber == seat.rawValue + 1 }.count
        if own > 0 {
            lines.append(ScoreLine(name: own > 1 ? "Own flowers ×\(own)" : "Own flower", detail: "the flower or season of your seat", points: own * ownFlower))
        }
        for (name, range) in [("Bouquet of flowers", 34...37), ("Bouquet of seasons", 38...41)] {
            if flowers.filter({ range.contains($0.index) }).count == 4 {
                lines.append(ScoreLine(name: name, detail: "all four", points: bouquet))
            }
        }
        return lines
    }

    public static func kongLines(_ melds: [ChineseMeld]) -> [ScoreLine] {
        let kongs = melds.filter { $0.kind == .kong }.count
        return kongs == 0 ? [] : [ScoreLine(name: kongs > 1 ? "Kongs ×\(kongs)" : "Kong", detail: "one point each", points: kongs * kong)]
    }

    /// `sheet` is the hands in play. With `plain`, hands score their own values and a hand
    /// with none of its own scores that; without, every hand is worth the same.
    public static func score(_ win: ChineseWin, sheet: [AustralianHand] = hands, plain: Int? = nil) -> HandScore? {
        guard let hand = made(win.concealed.counts34, melds: win.melds, crossed: win.crossedOff, sheet: sheet, seat: win.seatWind,
                              selfDrawn: win.selfDrawn, valued: plain != nil) else { return nil }
        if let plain {
            let claimed = win.melds.contains { !($0.kind == .kong && $0.concealed) }
            let worth = hand.value?.won(exposed: claimed) ?? plain
            let detail = hand.value == nil ? "a hand with no value of its own"
                : claimed && hand.value?.exposed != nil ? "Mahjong, with sets claimed" : "Mahjong"
            return HandScore(lines: [ScoreLine(name: hand.name, detail: detail, points: worth)], points: worth)
        }
        var lines = [ScoreLine(name: hand.name, detail: "Mahjong", points: mahjong)]
        if win.selfDrawn { lines.append(ScoreLine(name: "Picked from the wall", detail: "the last tile was your own draw", points: selfPicked)) }
        lines += kongLines(win.melds)
        lines += bonusLines(flowers: win.flowerTiles, seat: win.seatWind)
        return HandScore(lines: lines, points: lines.reduce(0) { $0 + $1.points })
    }

    // MARK: The sheet

    private static func tile(_ suit: Int, _ rank: Int) -> Int { suit * 9 + rank - 1 }
    private static func suit(_ s: Int, _ ranks: ClosedRange<Int> = 1...9) -> [Int] { ranks.map { tile(s, $0) } }
    private static let winds = Array(27...30)
    private static let dragons = Array(31...33)
    private static let honours = Array(27...33)
    private static let numbers = Array(0..<27)
    private static let everything = Array(0..<34)

    private static func pung(_ tiles: [Int], _ group: Int = 0) -> Part { Part(kind: .pung, options: tiles.map { [$0, $0, $0] }, group: group, word: "pung") }
    private static func pair(_ tiles: [Int], _ group: Int = 0) -> Part { Part(kind: .loose, options: tiles.map { [$0, $0] }, group: group, word: "pair") }
    /// One tile. Most often it pairs a tile of the part before it.
    private static func one(_ tiles: [Int], _ word: String = "one paired") -> Part { Part(kind: .loose, options: tiles.map { [$0] }, word: word) }
    private static func fixed(_ tiles: [Int], _ word: String = "") -> Part { Part(kind: .loose, options: [tiles.sorted()], word: word) }
    /// Five different winds and dragons.
    private static let fiveHonours = Part(kind: .loose, options: choose(honours, 5), word: "five different winds or dragons")
    private static func chow(_ suits: [Int], _ group: Int = 0) -> Part {
        Part(kind: .chow, options: suits.flatMap { s in (1...7).map { [tile(s, $0), tile(s, $0 + 1), tile(s, $0 + 2)] } }, group: group, repeats: true, word: "chow")
    }
    private static let suitOrders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
    /// Three numbers in a row, one from each suit.
    private static func mixedChow(_ group: Int = 0) -> Part {
        Part(kind: .loose, options: (1...7).flatMap { n in suitOrders.map { [tile($0[0], n), tile($0[1], n + 1), tile($0[2], n + 2)] } }, group: group, repeats: true, word: "mixed chow")
    }
    /// The same number in all three suits.
    private static func knitTriple(_ group: Int = 0) -> Part {
        Part(kind: .loose, options: (1...9).map { [tile(0, $0), tile(1, $0), tile(2, $0)] }, group: group, repeats: true, word: "knitted triple")
    }
    /// The same number in two suits.
    private static func knitPair(_ pairs: [(Int, Int)] = [(0, 1), (0, 2), (1, 2)], _ group: Int = 0) -> Part {
        Part(kind: .loose, options: (1...9).flatMap { n in pairs.map { [tile($0.0, n), tile($0.1, n)] } }, group: group, repeats: true, word: "knitted pair")
    }
    /// Every way to deal these numbers out among the suits with no two neighbours alike.
    private static func across(_ ranks: [Int]) -> Part {
        var out: [[Int]] = []
        func extend(_ tiles: [Int], _ last: Int) {
            if tiles.count == ranks.count { out.append(tiles); return }
            for s in 0..<3 where s != last { extend(tiles + [tile(s, ranks[tiles.count])], s) }
        }
        extend([], -1)
        return Part(kind: .loose, options: out, word: "mixed run", ordered: true)
    }
    private static func choose(_ tiles: [Int], _ k: Int) -> [[Int]] {
        if k == 0 { return [[]] }
        guard tiles.count >= k else { return [] }
        return choose(Array(tiles.dropFirst()), k - 1).map { [tiles[0]] + $0 } + choose(Array(tiles.dropFirst()), k)
    }
    private static func times(_ n: Int, _ part: Part) -> [Part] { [Part](repeating: part, count: n) }

    static let green = [19, 20, 21, 23, 25]
    static let redBamboo = [18, 22, 24, 26]
    static let terminals = [0, 8, 9, 17, 18, 26]

    /// The sheet, in the order it is shown. The Basic Hand comes first.
    public static let hands: [AustralianHand] = {
        var out: [AustralianHand] = []
        func add(_ name: String, _ section: String, _ exposure: AustralianHand.Exposure, _ text: String, _ variants: [Variant]) {
            out.append(AustralianHand(id: out.count, name: name, section: section, text: text, exposure: exposure,
                                      variants: variants, mask: variants.reduce(0) { $0 | $1.mask }))
        }
        let suits = [0, 1, 2]
        let suitPairs = [(0, 1), (0, 2), (1, 2)]

        add("Basic Hand", "The Basic Hand", .basic,
            "Four sets and a pair in one suit, with winds and dragons if you like. Only one of the sets may be a chow.",
            suits.flatMap { s -> [Variant] in
                let tiles = suit(s) + honours
                return [Variant(times(4, pung(tiles, 1)) + [pair(tiles)]),
                        Variant(times(3, pung(tiles, 1)) + [chow([s]), pair(tiles)])]
            })

        // Runs
        add("Wriggly Snake", "Runs", .concealed,
            "A run from 1 to 9 in one suit, with one of each wind and one wind paired.",
            suits.map { Variant([fixed(suit($0) + winds), one(winds)]) })
        add("Run, Pung and a Pair", "Runs", .concealed,
            "A run from 1 to 9, a pung and a pair, all in one suit.",
            suits.map { Variant([fixed(suit($0), "run"), pung(suit($0)), pair(suit($0))]) })
        add("Dragon's Tail", "Runs", .concealed,
            "A run from 1 to 9 in one suit, with a pung of winds and a pair of dragons, or a pung of dragons and a pair of winds.",
            suits.flatMap { [Variant([fixed(suit($0), "run"), pung(winds), pair(dragons)]), Variant([fixed(suit($0), "run"), pung(dragons), pair(winds)])] })
        add("Gates of Heaven", "Runs", .concealed,
            "In one suit: a pung of 1s, a pung of 9s, and a run from 2 to 8 with one of its tiles paired.",
            suits.map { Variant([pung([tile($0, 1)]), pung([tile($0, 9)]), fixed(suit($0, 2...8), "run"), one(suit($0, 2...8))]) })
        add("Confused Gates", "Runs", .concealed,
            "A pung of 1s in one suit, a pung of 9s in a second, and in the third a run from 2 to 8 with one of its tiles paired.",
            suitOrders.map { Variant([pung([tile($0[0], 1)]), pung([tile($0[1], 9)]), fixed(suit($0[2], 2...8), "run"), one(suit($0[2], 2...8))]) })
        add("Gertie's Garter", "Runs", .concealed,
            "A run from 1 to 7 in one suit and a run from 1 to 7 in another.",
            suitPairs.map { Variant([fixed(suit($0.0, 1...7) + suit($0.1, 1...7))]) })
        add("Greta's Garden", "Runs", .concealed,
            "A run from 1 to 7 in one suit, one of each wind and one of each dragon.",
            suits.map { Variant([fixed(suit($0, 1...7) + honours)]) })
        add("Five Odd Honours", "Runs", .concealed,
            "A run from 1 to 9 in one suit and five different winds and dragons.",
            suits.map { Variant([fixed(suit($0), "run"), fiveHonours]) })
        add("Dragon Pairs", "Runs", .concealed,
            "A run from 1 to 8 in one suit and a pair of each dragon.",
            suits.map { Variant([fixed(suit($0, 1...8) + dragons + dragons)]) })
        add("Chinese Lantern", "Runs", .concealed,
            "A run from 1 to 7 in one suit with one of its tiles paired, a pung of dragons and a pung of winds.",
            suits.map { Variant([fixed(suit($0, 1...7), "run"), one(suit($0, 1...7)), pung(dragons), pung(winds)]) })

        // Across the suits
        add("Scrambled Eggs", "Across the suits", .concealed,
            "Two runs from 1 to 7, each one mixed between the suits so that no two neighbours in a run are in the same suit.",
            [Variant([across(Array(1...7))], run: Array(1...7))])
        add("Silk Road", "Across the suits", .concealed,
            "A run from 1 to 9 mixed between the suits, with no two neighbours in the same suit, and a pung and a pair in one suit.",
            suits.map { Variant([pung(suit($0)), pair(suit($0))], run: Array(1...9)) })
        add("Knitting", "Across the suits", .concealed,
            "Seven knitted pairs: each pair is the same number in two suits, and all seven use the same two suits.",
            suitPairs.map { Variant(times(7, knitPair([$0], 1))) })
        add("Triple Knitting", "Across the suits", .concealed,
            "Four knitted triples, each the same number in all three suits, and a knitted pair, the same number in two suits.",
            [Variant(times(4, knitTriple(1)) + [knitPair()])])
        add("Potpourri", "Across the suits", .concealed,
            "One of each: a pung, a chow, a knitted triple, a mixed chow and a knitted pair. No winds or dragons.",
            [Variant([pung(numbers), chow(suits), knitTriple(), mixedChow(), knitPair()])])
        add("Great Southern Land", "Across the suits", .pungs,
            "The numbers 1, 7, 8, 8 and 1, 9, 9, 3, each four mixed between the suits with no two neighbours in the same suit, a pung of South Winds and a pung of Red Dragons.",
            [Variant([across([1, 7, 8, 8]), across([1, 9, 9, 3]), pung([28]), pung([31])])])

        // Chows
        add("Windy Chows", "Chows", .concealed,
            "A chow in each suit, with one of each wind and one wind paired.",
            [Variant([chow([0]), chow([1]), chow([2]), fixed(winds, "winds"), one(winds)])])
        add("Anything", "Chows", .concealed,
            "A chow in each suit, a mixed chow (three numbers in a row, one from each suit) and a pair of anything.",
            [Variant([chow([0]), chow([1]), chow([2]), mixedChow(), pair(everything)])])
        add("Panda in the Bamboo Grove", "Chows", .concealed,
            "Four chows and a pair, all in Bamboo.",
            [Variant(times(4, chow([2], 1)) + [pair(suit(2))])])
        add("Windy Seas", "Chows", .concealed,
            "Two chows in one suit, two mixed chows and a pair of winds.",
            suits.map { Variant(times(2, chow([$0], 1)) + times(2, mixedChow(2)) + [pair(winds)]) })
        add("White Poplar", "Chows", .concealed,
            "Three mixed chows, a pung of Green Dragons and a pair of White Dragons.",
            [Variant(times(3, mixedChow(1)) + [pung([32]), pair([33])])])
        add("Apple Blossom", "Chows", .concealed,
            "Three mixed chows, a pung of White Dragons and a pair of Green Dragons.",
            [Variant(times(3, mixedChow(1)) + [pung([33]), pair([32])])])
        add("Running Hot", "Chows", .concealed,
            "Four mixed chows and a pair of Red Dragons.",
            [Variant(times(4, mixedChow(1)) + [pair([31])])])
        add("Running Cold", "Chows", .concealed,
            "Four mixed chows and a pair of White Dragons.",
            [Variant(times(4, mixedChow(1)) + [pair([33])])])
        add("Running Irish", "Chows", .concealed,
            "Four mixed chows and a pair of Green Dragons.",
            [Variant(times(4, mixedChow(1)) + [pair([32])])])
        add("Teachers", "Chows", .concealed,
            "Three mixed chows and five different winds and dragons.",
            [Variant(times(3, mixedChow(1)) + [fiveHonours])])

        // Pungs
        add("Western Command", "Pungs", .concealed,
            "Three pungs or kongs of anything, a chow in any suit and a pair in any suit.",
            [Variant(times(3, pung(everything, 1)) + [chow(suits), pair(numbers)])])
        add("All Shook Up", "Pungs", .pungs,
            "Two pungs or kongs in one suit, two chows in a second suit, one wind and one dragon.",
            suits.flatMap { a in suits.filter { $0 != a }.map { b in
                Variant(times(2, pung(suit(a), 1)) + times(2, chow([b], 2)) + [one(winds, "wind"), one(dragons, "dragon")])
            } })
        add("Crackerjack", "Pungs", .concealed,
            "A pung or kong in each suit, a pung or kong of winds and a pair of dragons.",
            [Variant([pung(suit(0)), pung(suit(1)), pung(suit(2)), pung(winds), pair(dragons)])])
        add("Feng Shui", "Pungs", .concealed,
            "A pung or kong in each suit, one of each dragon and a pair of winds.",
            [Variant([pung(suit(0)), pung(suit(1)), pung(suit(2)), fixed(dragons, "dragons"), pair(winds)])])
        add("Numbers Racket", "Pungs", .pungs,
            "Pungs or kongs of the same number in all three suits, with a pung and a pair of winds and dragons. No 1s or 9s.",
            (2...8).map { n in Variant([pung([tile(0, n)]), pung([tile(1, n)]), pung([tile(2, n)]), pung(honours), pair(honours)]) })
        add("Double Numbers", "Pungs", .pungs,
            "Two pungs or kongs in one suit, pungs or kongs of the same two numbers in a second suit, and a pair of winds or dragons.",
            suitPairs.flatMap { p in (1...8).flatMap { a in ((a + 1)...9).map { b in
                Variant([pung([tile(p.0, a)]), pung([tile(p.0, b)]), pung([tile(p.1, a)]), pung([tile(p.1, b)]), pair(honours)])
            } } })
        add("Chinese Odds", "Pungs", .pungs,
            "Four pungs or kongs and a pair of the odd numbers 1, 3, 5, 7 and 9, in one suit.",
            suits.map { s in
                let odd = [1, 3, 5, 7, 9].map { tile(s, $0) }
                return Variant(times(4, pung(odd, 1)) + [pair(odd)])
            })
        add("Heads and Tails", "Pungs", .pungs,
            "Four pungs or kongs and a pair, all 1s and 9s.",
            [Variant(times(4, pung(terminals, 1)) + [pair(terminals)])])
        add("Imperial Jade", "Pungs", .pungs,
            "Four pungs or kongs and a pair of green tiles: the Green Dragon and the 2, 3, 4, 6 and 8 of Bamboo.",
            [Variant(times(4, pung(green + [32], 1)) + [pair(green + [32])])])
        add("Royal Ruby", "Pungs", .pungs,
            "A pung or kong of Red Dragons, with three pungs or kongs and a pair of the red Bamboo tiles: 1, 5, 7 and 9.",
            [Variant([pung([31])] + times(3, pung(redBamboo, 1)) + [pair(redBamboo)])])
        add("Ruby Jade", "Pungs", .pungs,
            "Pungs or kongs of Red Dragons and Green Dragons, a pung or kong of red Bamboo (1, 5, 7, 9), one of green Bamboo (2, 3, 4, 6, 8), and a pair of any Bamboo.",
            [Variant([pung([31]), pung([32]), pung(redBamboo), pung(green), pair(suit(2))])])

        // Winds and dragons
        add("Winds and Dragons", "Winds and dragons", .pungs,
            "Four pungs or kongs and a pair, all winds and dragons.",
            [Variant(times(4, pung(honours, 1)) + [pair(honours)])])
        add("Four Blessings", "Winds and dragons", .pungs,
            "A pung or kong of each of the four winds, and a pair of anything.",
            [Variant(winds.map { pung([$0]) } + [pair(everything)])])
        add("Three Great Scholars", "Winds and dragons", .pungs,
            "A pung or kong of each of the three dragons, another pung or kong of anything, and a pair of anything.",
            [Variant(dragons.map { pung([$0]) } + [pung(numbers + winds), pair(everything)])])
        add("Windy Dragons", "Winds and dragons", .pungs,
            "A pair of each of the four winds and two pungs or kongs of dragons.",
            [Variant([fixed(winds + winds, "pairs of winds")] + times(2, pung(dragons, 1)))])
        add("Unique Wonder", "Winds and dragons", .concealed,
            "One of each 1 and 9, one of each wind and one of each dragon, with any one of them paired.",
            [Variant([fixed(terminals + honours), one(terminals + honours)])])
        add("Seven Odd Honours", "Winds and dragons", .concealed,
            "One of each wind and each dragon with any one of them paired, and three pairs, one in each suit, with no 1s or 9s.",
            [Variant([pair(suit(0, 2...8)), pair(suit(1, 2...8)), pair(suit(2, 2...8)), fixed(honours, "winds and dragons"), one(honours)])])

        // Pairs
        add("All Pair Honours", "Pairs", .concealed,
            "Seven different pairs of 1s, 9s, winds and dragons.",
            [Variant(times(7, pair(terminals + honours, 1)))])
        add("Heavenly Twins", "Pairs", .concealed,
            "Seven different pairs in one suit.",
            suits.map { Variant(times(7, pair(suit($0), 1))) })
        add("Wheels of Heaven", "Pairs", .concealed,
            "All in Dots: four 1s, counted as two pairs, and five different pairs of the other numbers.",
            [Variant([fixed([9, 9, 9, 9], "two pairs")] + times(5, pair(suit(1, 2...9), 1)))])
        add("Windfall", "Pairs", .concealed,
            "One of each wind and five different pairs in one suit, with no 1s or 9s.",
            suits.map { Variant([fixed(winds, "winds")] + times(5, pair(suit($0, 2...8), 1))) })
        return out
    }()

    /// The section headings of the sheet, in order.
    public static let sections: [String] = hands.reduce(into: []) { if !$0.contains($1.section) { $0.append($1.section) } }
    public static var basic: AustralianHand { hands[0] }
}
