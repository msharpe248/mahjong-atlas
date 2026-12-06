import Foundation

public struct ChineseMeld: Hashable, Sendable, Codable {
    public enum Kind: String, Codable, Sendable { case chow, pung, kong }
    public var kind: Kind
    /// The tile of a pung or kong, or the lowest tile of a chow.
    public var face: TileFace
    /// Only meaningful for kongs: true when all four tiles were self-drawn.
    public var concealed: Bool

    public init(_ kind: Kind, _ face: TileFace, concealed: Bool = false) {
        self.kind = kind
        self.face = face
        self.concealed = concealed
    }
}

/// Everything the scorer needs to know about a completed Chinese Official hand.
public struct ChineseWin: Sendable {
    /// Tiles still in the hand, including the winning tile.
    public var concealed: [TileFace]
    public var melds: [ChineseMeld]
    public var winningTile: TileFace
    public var selfDrawn: Bool
    public var seatWind: Wind
    public var prevalentWind: Wind
    public var flowers: Int
    /// The wall was empty when the winning tile arrived.
    public var isLastTile: Bool
    /// The winning tile was the replacement drawn after a kong.
    public var isReplacement: Bool
    public var isRobbingKong: Bool
    /// The other three copies of the winning tile were already visible on the table.
    public var isFourthTile: Bool
    /// The flowers and seasons the winner set aside. Rule sets that care which ones they are
    /// read this; `flowers` is just how many.
    public var flowerTiles: [TileFace] = []
    /// The winning tile was the replacement drawn after setting a flower aside.
    public var isFlowerReplacement = false
    /// The winning tile replaced a kong that was itself declared on a replacement tile.
    public var isDoubleKong = false
    /// The dealer went out with the tiles dealt.
    public var isHeavenly = false
    /// A player went out on the dealer's very first discard.
    public var isEarthly = false
    /// The winner is the dealer, for rules that reward that.
    public var isDealer = false
    /// Hands in a row the dealer has kept the deal before this one.
    public var dealerStreak = 0
    /// Sichuan: the suit the winner gave up, and whether the winning tile was thrown straight
    /// after a kong.
    public var voidSuit: Suit?
    public var isKongDiscard = false
    /// Hong Kong: seven pairs are being played as a winning hand.
    public var allowsSevenPairs = false
    /// British: the hand has been ready, and unchanged, since the player's very first discard.
    public var isOriginalCall = false
    /// British: a goulash, in which an ordinary hand may hold no chow at all.
    public var noChows = false
    /// Filipino: the hand went out within the first five discards.
    public var isQuickWin = false
    /// Australian: the hands on the sheet this player has already gone out with.
    public var crossedOff: Set<Int> = []
    /// Riichi: the winner had declared riichi; on the first turn; and won within a turn of it.
    public var isRiichi = false
    public var isDoubleRiichi = false
    public var isIppatsu = false
    /// Riichi: how many dora, and ura dora, the hand holds.
    public var dora = 0
    public var uraDora = 0
    /// Vietnamese: the jokers and bonus tiles, and the options being played.
    public var vietnamese: VietnameseHand?

    public init(concealed: [TileFace], melds: [ChineseMeld] = [], winningTile: TileFace, selfDrawn: Bool,
                seatWind: Wind = .east, prevalentWind: Wind = .east, flowers: Int = 0,
                isLastTile: Bool = false, isReplacement: Bool = false, isRobbingKong: Bool = false,
                isFourthTile: Bool = false) {
        self.concealed = concealed
        self.melds = melds
        self.winningTile = winningTile
        self.selfDrawn = selfDrawn
        self.seatWind = seatWind
        self.prevalentWind = prevalentWind
        self.flowers = flowers
        self.isLastTile = isLastTile
        self.isReplacement = isReplacement
        self.isRobbingKong = isRobbingKong
        self.isFourthTile = isFourthTile
    }
}

public struct ChineseScore: Codable, Sendable, Hashable {
    /// Patterns scored, highest value first. Flowers are listed last.
    public var fans: [FanCount]
    /// Points that count toward the 8-point minimum.
    public var points: Int
    public var flowerPoints: Int
    /// How the tiles were read: the sets on the table, the sets in the hand, then the pair.
    public var reading: [ScoredGroup]? = nil
    public var total: Int { points + flowerPoints }
    /// Enough points to go out under the official rules. A game may set its own minimum: ask
    /// `Game.canGoOut` when deciding whether a hand may be declared.
    public var isValidWin: Bool { points >= ChineseScorer.minimumPoints }
}

typealias FanBag = [Fan: Int]

public enum ChineseScorer {
    public static let minimumPoints = 8

    // MARK: Shapes

    static let orphans = [0, 8, 9, 17, 18, 26, 27, 28, 29, 30, 31, 32, 33]

    /// The six ways of dealing 147 / 258 / 369 across the three suits.
    static let knittedSets: [[Int]] = {
        var out: [[Int]] = []
        for p in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
            out.append([0, 3, 6].map { p[0] * 9 + $0 } + [1, 4, 7].map { p[1] * 9 + $0 } + [2, 5, 8].map { p[2] * 9 + $0 })
        }
        return out
    }()

    struct Decomposition {
        var pair: Int
        var sets: [(chow: Bool, face: Int)]
    }

    /// Every way of splitting `counts` into `need` sets and a pair.
    static func decompositions(_ counts: [Int], need: Int) -> [Decomposition] {
        var results: [Decomposition] = []
        var c = counts
        var current: [(chow: Bool, face: Int)] = []
        func extract(_ start: Int, _ remaining: Int, pair: Int) {
            if remaining == 0 {
                results.append(Decomposition(pair: pair, sets: current))
                return
            }
            var i = start
            while i < 34 && c[i] == 0 { i += 1 }
            if i == 34 { return }
            if c[i] >= 3 {
                c[i] -= 3; current.append((false, i))
                extract(i, remaining - 1, pair: pair)
                current.removeLast(); c[i] += 3
            }
            if i < 27 && i % 9 <= 6 && c[i + 1] > 0 && c[i + 2] > 0 {
                c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1; current.append((true, i))
                extract(i, remaining - 1, pair: pair)
                current.removeLast(); c[i] += 1; c[i + 1] += 1; c[i + 2] += 1
            }
        }
        guard c.reduce(0, +) == need * 3 + 2 else { return [] }
        for p in 0..<34 where c[p] >= 2 {
            c[p] -= 2
            extract(0, need, pair: p)
            c[p] += 2
        }
        return results
    }

    static func canFormStandard(_ counts: [Int], need: Int) -> Bool {
        var c = counts
        func sets(_ start: Int, _ remaining: Int) -> Bool {
            if remaining == 0 { return true }
            var i = start
            while i < 34 && c[i] == 0 { i += 1 }
            if i == 34 { return false }
            if c[i] >= 3 {
                c[i] -= 3
                let ok = sets(i, remaining - 1)
                c[i] += 3
                if ok { return true }
            }
            if i < 27 && i % 9 <= 6 && c[i + 1] > 0 && c[i + 2] > 0 {
                c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1
                let ok = sets(i, remaining - 1)
                c[i] += 1; c[i + 1] += 1; c[i + 2] += 1
                if ok { return true }
            }
            return false
        }
        guard c.reduce(0, +) == need * 3 + 2 else { return false }
        for p in 0..<34 where c[p] >= 2 {
            c[p] -= 2
            let ok = sets(0, need)
            c[p] += 2
            if ok { return true }
        }
        return false
    }

    static func isSevenPairs(_ c: [Int]) -> Bool {
        c.reduce(0, +) == 14 && c.allSatisfy { $0 % 2 == 0 }
    }

    static func isThirteenOrphans(_ c: [Int]) -> Bool {
        orphans.allSatisfy { c[$0] >= 1 } && orphans.reduce(0) { $0 + c[$1] } == 14 && c.reduce(0, +) == 14
    }

    /// Fourteen different tiles from the honors plus one knitted arrangement.
    static func honorsAndKnittedSet(_ c: [Int]) -> [Int]? {
        guard c.reduce(0, +) == 14, c.allSatisfy({ $0 <= 1 }) else { return nil }
        let suited = (0..<27).filter { c[$0] == 1 }
        return knittedSets.first { set in suited.allSatisfy(set.contains) }
    }

    /// Complete knitted straights contained in the hand, each with the tiles left over.
    static func knittedStraights(_ c: [Int]) -> [(knitted: [Int], rest: [Int])] {
        knittedSets.compactMap { set in
            guard set.allSatisfy({ c[$0] >= 1 }) else { return nil }
            var rest = c
            for t in set { rest[t] -= 1 }
            return (set, rest)
        }
    }

    /// Whether these concealed tiles, with `melds` sets already made, form a complete hand
    /// (ignoring the 8-point minimum).
    public static func isWinningShape(_ counts: [Int], melds: Int) -> Bool {
        let need = 4 - melds
        if canFormStandard(counts, need: need) { return true }
        if melds == 0 && (isSevenPairs(counts) || isThirteenOrphans(counts) || honorsAndKnittedSet(counts) != nil) {
            return true
        }
        if melds <= 1 {
            for k in knittedStraights(counts) where canFormStandard(k.rest, need: need - 3) { return true }
        }
        return false
    }

    /// The face indices that would complete a hand of `3n + 1` concealed tiles.
    public static func winningFaces(_ counts: [Int], melds: Int) -> [Int] {
        var c = counts
        var out: [Int] = []
        for t in 0..<34 where c[t] < 4 {
            c[t] += 1
            if isWinningShape(c, melds: melds) { out.append(t) }
            c[t] -= 1
        }
        return out
    }

    // MARK: Scoring

    struct SetItem {
        var chow: Bool
        var kong: Bool
        var face: Int
        var concealed: Bool
    }

    enum WinPosition { case pair, set(Int), elsewhere }

    static func total(_ bag: FanBag) -> Int { bag.reduce(0) { $0 + $1.key.points * $1.value } }

    /// Scores a completed hand, choosing the reading of the tiles that is worth the most.
    /// Returns nil when the tiles do not form a winning hand at all.
    public static func score(_ win: ChineseWin) -> ChineseScore? {
        let need = 4 - win.melds.count
        guard need >= 0, win.concealed.count == need * 3 + 2,
              win.concealed.allSatisfy({ $0.index < 34 }), win.winningTile.index < 34 else { return nil }
        let counts = win.concealed.counts34
        let w = win.winningTile.index
        guard counts[w] > 0 else { return nil }
        var before = counts
        before[w] -= 1
        let unique = winningFaces(before, melds: win.melds.count).count == 1
        let meldSets = win.melds.map {
            SetItem(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index,
                    concealed: $0.kind == .kong && $0.concealed)
        }
        let exposed = win.melds.filter { !($0.kind == .kong && $0.concealed) }.count

        var best: FanBag?
        var bestTotal = -1
        var bestReading: [ScoredGroup]?
        func consider(_ bag: FanBag, _ reading: [ScoredGroup]? = nil) {
            var b = bag
            adjust(&b)
            let t = total(b)
            if t > bestTotal { bestTotal = t; best = b; bestReading = reading }
        }

        func considerRegular(_ d: Decomposition, knitted: [Int]) {
            var positions: [WinPosition] = []
            if d.pair == w { positions.append(.pair) }
            var seen = Set<Int>()
            for (i, s) in d.sets.enumerated() {
                let contains = s.chow ? (w >= s.face && w <= s.face + 2) : s.face == w
                if contains && seen.insert(s.face * 2 + (s.chow ? 1 : 0)).inserted {
                    positions.append(.set(meldSets.count + i))
                }
            }
            if positions.isEmpty { positions = [.elsewhere] }
            for pos in positions {
                var sets = meldSets + d.sets.map { SetItem(chow: $0.chow, kong: false, face: $0.face, concealed: !$0.chow) }
                if !win.selfDrawn, case .set(let i) = pos { sets[i].concealed = false }
                // The same reading for the breakdown: a knitted straight is nine loose tiles.
                var reading = ScoredGroup.made(win.melds)
                if !knitted.isEmpty { reading.append(ScoredGroup(.loose, faces: knitted.sorted(), name: "Knitted straight")) }
                for (i, set) in d.sets.enumerated() {
                    var drawn = true
                    if !win.selfDrawn, case .set(let at) = pos, at == meldSets.count + i { drawn = false }
                    reading.append(.set(chow: set.chow, face: set.face, concealed: drawn))
                }
                reading.append(.pair(d.pair))
                consider(regularFans(sets: sets, pair: d.pair, knitted: knitted, win: win, before: before,
                                     uniqueWait: unique, position: pos, exposed: exposed), reading)
            }
        }

        for d in decompositions(counts, need: need) { considerRegular(d, knitted: []) }
        if win.melds.count <= 1 {
            for k in knittedStraights(counts) {
                for d in decompositions(k.rest, need: need - 3) { considerRegular(d, knitted: k.knitted) }
            }
        }
        if win.melds.isEmpty {
            if isSevenPairs(counts) {
                var bag = FanBag()
                let present = (0..<34).filter { counts[$0] > 0 }
                if present.count == 7, present[0] < 27, present[6] == present[0] + 6, present[0] / 9 == present[6] / 9 {
                    bag[.sevenShiftedPairs] = 1
                } else {
                    bag[.sevenPairs] = 1
                }
                tileFans(win.concealed.map(\.index), hogCounts: counts, into: &bag)
                occasionFans(win, concealedHand: true, special: true, into: &bag)
                consider(bag, ScoredGroup.pairs(counts))
            }
            if isThirteenOrphans(counts) {
                var bag: FanBag = [.thirteenOrphans: 1]
                occasionFans(win, concealedHand: true, special: true, into: &bag)
                consider(bag)
            }
            if honorsAndKnittedSet(counts) != nil {
                var bag = FanBag()
                let honors = (27..<34).filter { counts[$0] == 1 }.count
                bag[honors == 7 ? .greaterHonorsAndKnittedTiles : .lesserHonorsAndKnittedTiles] = 1
                if honors == 5 { bag[.knittedStraight] = 1 }
                occasionFans(win, concealedHand: true, special: true, into: &bag)
                consider(bag)
            }
        }

        guard var bag = best else { return nil }
        if bag.isEmpty { bag[.chickenHand] = 1 }
        var fans = bag.map { FanCount(fan: $0.key, count: $0.value) }
            .sorted { ($0.fan.points, -$0.fan.rawValue) > ($1.fan.points, -$1.fan.rawValue) }
        let points = fans.reduce(0) { $0 + $1.points }
        if win.flowers > 0 { fans.append(FanCount(fan: .flowerTiles, count: win.flowers)) }
        return ChineseScore(fans: fans, points: points, flowerPoints: win.flowers, reading: bestReading)
    }

    // MARK: Pattern groups

    /// Patterns that depend on how the win happened rather than on the tiles.
    static func occasionFans(_ win: ChineseWin, concealedHand: Bool, special: Bool, into f: inout FanBag) {
        if win.selfDrawn {
            f[concealedHand && !special ? .fullyConcealedHand : .selfDrawn] = 1
        } else if concealedHand && !special {
            f[.concealedHand] = 1
        }
        if win.isLastTile { f[win.selfDrawn ? .lastTileDraw : .lastTileClaim] = 1 }
        if win.isReplacement && win.selfDrawn { f[.outWithReplacementTile] = 1 }
        if win.isRobbingKong { f[.robbingTheKong] = 1 }
        if win.isFourthTile { f[.lastTile] = 1 }
    }

    static let greenTiles: Set<Int> = [19, 20, 21, 23, 25, 32]
    static let reversibleTiles: Set<Int> = [9, 10, 11, 12, 13, 16, 17, 19, 21, 22, 23, 25, 26, 33]

    /// Patterns that depend only on which tiles are in the hand.
    static func tileFans(_ tiles: [Int], hogCounts: [Int], into f: inout FanBag) {
        var suits = Set<Int>()
        var winds = false, dragons = false
        var minRank = 9, maxRank = 1
        var allTerminalOrHonor = true, anyTerminalOrHonor = false
        var green = true, reversible = true
        for t in tiles {
            if t < 27 {
                suits.insert(t / 9)
                let r = t % 9 + 1
                minRank = min(minRank, r); maxRank = max(maxRank, r)
                if r == 1 || r == 9 { anyTerminalOrHonor = true } else { allTerminalOrHonor = false }
            } else {
                if t < 31 { winds = true } else { dragons = true }
                anyTerminalOrHonor = true
            }
            if !greenTiles.contains(t) { green = false }
            if !reversibleTiles.contains(t) { reversible = false }
        }
        let honors = winds || dragons
        if suits.isEmpty { f[.allHonors] = 1 } else if suits.count == 1 { f[honors ? .halfFlush : .fullFlush] = 1 }
        if suits.count == 3 && winds && dragons { f[.allTypes] = 1 }
        if suits.count == 2 { f[.oneVoidedSuit] = 1 }
        if !honors { f[.noHonors] = 1 }
        if allTerminalOrHonor && !suits.isEmpty { f[honors ? .allTerminalsAndHonors : .allTerminals] = 1 }
        if !anyTerminalOrHonor { f[.allSimples] = 1 }
        if !honors {
            if minRank >= 7 { f[.upperTiles] = 1 } else if minRank >= 6 { f[.upperFour] = 1 }
            if maxRank <= 3 { f[.lowerTiles] = 1 } else if maxRank <= 4 { f[.lowerFour] = 1 }
            if minRank >= 4 && maxRank <= 6 { f[.middleTiles] = 1 }
        }
        if green { f[.allGreen] = 1 }
        if reversible { f[.reversibleTiles] = 1 }
        let hogs = hogCounts.filter { $0 == 4 }.count
        if hogs > 0 { f[.tileHog] = hogs }
    }

    /// Scores pair-wise patterns so that each set joins an already-used set at most once.
    static func linkFans(_ items: [Int], preUnion: [Int], fan: (Int, Int) -> Fan?) -> FanBag {
        var parent = Array(0..<items.count)
        func find(_ x: Int) -> Int {
            var x = x
            while parent[x] != x { x = parent[x] }
            return x
        }
        for i in preUnion.dropFirst() { parent[find(i)] = find(preUnion[0]) }
        var bag = FanBag()
        for i in 0..<items.count {
            for j in (i + 1)..<max(items.count, i + 1) where find(i) != find(j) {
                if let f = fan(items[i], items[j]) {
                    bag[f, default: 0] += 1
                    parent[find(i)] = find(j)
                }
            }
        }
        return bag
    }

    static func twoChowFan(_ a: Int, _ b: Int) -> Fan? {
        let (sa, sb, ra, rb) = (a / 9, b / 9, a % 9, b % 9)
        if sa == sb {
            if ra == rb { return .pureDoubleChow }
            if abs(ra - rb) == 3 { return .shortStraight }
            if abs(ra - rb) == 6 { return .twoTerminalChows }
            return nil
        }
        return ra == rb ? .mixedDoubleChow : nil
    }

    static func threeChowFan(_ s: [Int]) -> Fan? {
        let suits = s.map { $0 / 9 }
        let starts = s.map { $0 % 9 }.sorted()
        let step = starts[1] - starts[0]
        let even = starts[2] - starts[1] == step
        if suits[0] == suits[1] && suits[1] == suits[2] {
            if even && step == 0 { return .pureTripleChow }
            if even && step == 3 { return .pureStraight }
            if even && (step == 1 || step == 2) { return .pureShiftedChows }
            return nil
        }
        guard Set(suits).count == 3 else { return nil }
        if even && step == 0 { return .mixedTripleChow }
        if even && step == 3 { return .mixedStraight }
        if even && step == 1 { return .mixedShiftedChows }
        return nil
    }

    static func fourChowFan(_ s: [Int], pair: Int) -> Fan? {
        let suits = s.map { $0 / 9 }
        let starts = s.map { $0 % 9 }
        if Set(suits).count == 1 {
            let steps = [starts[1] - starts[0], starts[2] - starts[1], starts[3] - starts[2]]
            if steps == [0, 0, 0] { return .quadrupleChow }
            if steps == [1, 1, 1] || steps == [2, 2, 2] { return .fourPureShiftedChows }
            if starts == [0, 0, 6, 6] && pair == suits[0] * 9 + 4 { return .pureTerminalChows }
            return nil
        }
        if starts == [0, 6, 0, 6], suits[0] == suits[1], suits[2] == suits[3], suits[0] != suits[2],
           pair < 27, pair % 9 == 4, pair / 9 != suits[0], pair / 9 != suits[2] {
            return .threeSuitedTerminalChows
        }
        return nil
    }

    static func chowFans(_ chows: [Int], pair: Int) -> FanBag {
        let n = chows.count
        if n == 4, let big = fourChowFan(chows.sorted(), pair: pair) { return [big: 1] }
        var best = linkFans(chows, preUnion: [], fan: twoChowFan)
        guard n >= 3 else { return best }
        for skip in (n == 3 ? [-1] : [0, 1, 2, 3]) {
            let idx = (0..<n).filter { $0 != skip }
            guard let three = threeChowFan(idx.map { chows[$0] }.sorted()) else { continue }
            var bag = linkFans(chows, preUnion: idx, fan: twoChowFan)
            bag[three, default: 0] += 1
            if total(bag) > total(best) { best = bag }
        }
        return best
    }

    static func twoPungFan(_ a: Int, _ b: Int) -> Fan? {
        a / 9 != b / 9 && a % 9 == b % 9 ? .doublePung : nil
    }

    static func threePungFan(_ s: [Int]) -> Fan? {
        let suits = s.map { $0 / 9 }
        let ranks = s.map { $0 % 9 }.sorted()
        let consecutive = ranks[1] == ranks[0] + 1 && ranks[2] == ranks[1] + 1
        if Set(suits).count == 1 { return consecutive ? .pureShiftedPungs : nil }
        guard Set(suits).count == 3 else { return nil }
        if ranks[0] == ranks[2] { return .triplePung }
        return consecutive ? .mixedShiftedPungs : nil
    }

    /// Patterns built from suited pungs. `pungs` are face indices below 27.
    static func suitedPungFans(_ pungs: [Int]) -> FanBag {
        let n = pungs.count
        if n == 4 {
            let s = pungs.sorted()
            if s[0] / 9 == s[3] / 9 && s[1] == s[0] + 1 && s[2] == s[1] + 1 && s[3] == s[2] + 1 {
                return [.fourPureShiftedPungs: 1]
            }
        }
        var best = linkFans(pungs, preUnion: [], fan: twoPungFan)
        guard n >= 3 else { return best }
        for skip in (n == 3 ? [-1] : [0, 1, 2, 3]) {
            let idx = (0..<n).filter { $0 != skip }
            guard let three = threePungFan(idx.map { pungs[$0] }.sorted()) else { continue }
            var bag = linkFans(pungs, preUnion: idx, fan: twoPungFan)
            bag[three, default: 0] += 1
            if total(bag) > total(best) { best = bag }
        }
        return best
    }

    /// Patterns that come from the sets themselves: what they are, how they go together and
    /// how they were made. `pair` is the pair's tile, or -1 for a hand that has none yet.
    static func setFans(sets: [SetItem], pair: Int, seat: Wind, round: Wind) -> FanBag {
        var f = FanBag()
        let chows = sets.filter(\.chow).map(\.face)
        let pungs = sets.filter { !$0.chow }

        f.merge(chowFans(chows, pair: pair)) { $0 + $1 }
        f.merge(suitedPungFans(pungs.map(\.face).filter { $0 < 27 })) { $0 + $1 }

        // Winds and dragons.
        let windPungs = pungs.filter { (27...30).contains($0.face) }
        let dragonPungs = pungs.filter { $0.face >= 31 }
        if windPungs.count == 4 {
            f[.bigFourWinds] = 1
        } else if windPungs.count == 3 {
            f[(27...30).contains(pair) ? .littleFourWinds : .bigThreeWinds] = 1
        }
        if dragonPungs.count == 3 {
            f[.bigThreeDragons] = 1
        } else if dragonPungs.count == 2 {
            f[pair >= 31 ? .littleThreeDragons : .twoDragonPungs] = 1
        }
        if !dragonPungs.isEmpty { f[.dragonPung] = dragonPungs.count }
        var terminalPungs = 0
        for p in pungs {
            if p.face < 27 {
                if p.face % 9 == 0 || p.face % 9 == 8 { terminalPungs += 1 }
            } else if p.face <= 30 {
                let own = p.face == 27 + seat.rawValue
                let prevailing = p.face == 27 + round.rawValue
                if own { f[.seatWind] = 1 }
                if prevailing { f[.prevalentWind] = 1 }
                if !own && !prevailing { terminalPungs += 1 }
            }
        }
        if terminalPungs > 0 { f[.pungOfTerminalsOrHonors] = terminalPungs }

        // Kongs and concealed pungs.
        let kongs = pungs.filter(\.kong)
        let concealedKongs = kongs.filter(\.concealed).count
        switch kongs.count {
        case 4: f[.fourKongs] = 1
        case 3: f[.threeKongs] = 1
        case 2:
            if concealedKongs == 2 {
                f[.twoConcealedKongs] = 1
            } else {
                f[.twoMeldedKongs] = 1
                if concealedKongs == 1 { f[.concealedKong] = 1 }
            }
        case 1: f[concealedKongs == 1 ? .concealedKong : .meldedKong] = 1
        default: break
        }
        let concealedPungs = pungs.filter(\.concealed).count
        switch concealedPungs {
        case 4: f[.fourConcealedPungs] = 1
        case 3: f[.threeConcealedPungs] = 1
        case 2 where !(kongs.count == 2 && concealedKongs == 2): f[.twoConcealedPungs] = 1
        default: break
        }
        return f
    }

    static func regularFans(sets: [SetItem], pair: Int, knitted: [Int], win: ChineseWin, before: [Int],
                            uniqueWait: Bool, position: WinPosition, exposed: Int) -> FanBag {
        var f = setFans(sets: sets, pair: pair, seat: win.seatWind, round: win.prevalentWind)
        let full = knitted.isEmpty
        let chows = sets.filter(\.chow).map(\.face)
        let pungs = sets.filter { !$0.chow }

        // Tiles.
        var tiles = knitted + [pair, pair]
        var hogCounts = [Int](repeating: 0, count: 34)
        for t in tiles { hogCounts[t] += 1 }
        for s in sets {
            let faces = s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face, s.face, s.face]
            tiles += faces
            if !s.kong { for t in faces { hogCounts[t] += 1 } }
        }
        tileFans(tiles, hogCounts: hogCounts, into: &f)

        // Shape.
        if chows.count == sets.count && pair < 27 && f[.noHonors] != nil { f[.allChows] = 1 }
        if !full { f[.knittedStraight] = 1 }
        if full {
            if pungs.count == 4 { f[.allPungs] = 1 }
            func isOutside(_ t: Int) -> Bool { t >= 27 || t % 9 == 0 || t % 9 == 8 }
            if isOutside(pair) && sets.allSatisfy({ $0.chow ? ($0.face % 9 == 0 || $0.face % 9 == 6) : isOutside($0.face) }) {
                f[.outsideHand] = 1
            }
            if pair < 27 && pair % 9 == 4 && sets.allSatisfy({
                $0.face < 27 && ($0.chow ? (2...4).contains($0.face % 9) : $0.face % 9 == 4)
            }) {
                f[.allFives] = 1
            }
            func isEven(_ t: Int) -> Bool { t < 27 && t % 9 % 2 == 1 }
            if pungs.count == 4 && isEven(pair) && pungs.allSatisfy({ isEven($0.face) }) { f[.allEvenPungs] = 1 }
            if win.melds.isEmpty, pair < 27 {
                let suit = pair / 9
                let shape = (0..<9).map { before[suit * 9 + $0] }
                if shape == [3, 1, 1, 1, 1, 1, 1, 1, 3] { f[.nineGates] = 1 }
            }
        }

        // Occasion.
        occasionFans(win, concealedHand: exposed == 0, special: false, into: &f)
        if exposed == 4 && !win.selfDrawn { f[.meldedHand] = 1 }
        if uniqueWait {
            switch position {
            case .pair: f[.singleWait] = 1
            case .set(let i) where sets[i].chow:
                let start = sets[i].face
                let w = win.winningTile.index
                if w == start + 1 {
                    f[.closedWait] = 1
                } else if (start % 9 == 0 && w == start + 2) || (start % 9 == 6 && w == start) {
                    f[.edgeWait] = 1
                }
            default: break
            }
        }
        return f
    }

    /// Removes patterns that are already implied by a bigger one.
    static func adjust(_ f: inout FanBag) {
        func has(_ fan: Fan) -> Bool { f[fan] != nil }
        func drop(_ fans: Fan...) { for fan in fans { f[fan] = nil } }
        func selfDrawOnly() {
            if has(.fullyConcealedHand) { f[.fullyConcealedHand] = nil; f[.selfDrawn] = 1 }
        }
        if has(.bigFourWinds) { drop(.bigThreeWinds, .allPungs, .seatWind, .prevalentWind, .pungOfTerminalsOrHonors) }
        if has(.bigThreeDragons) { drop(.twoDragonPungs, .dragonPung) }
        if has(.allGreen) { drop(.halfFlush) }
        if has(.nineGates) {
            drop(.fullFlush, .concealedHand, .noHonors, .oneVoidedSuit)
            if let n = f[.pungOfTerminalsOrHonors] { f[.pungOfTerminalsOrHonors] = n > 1 ? n - 1 : nil }
            selfDrawOnly()
        }
        if has(.fourKongs) { drop(.allPungs, .singleWait) }
        if has(.sevenShiftedPairs) { drop(.sevenPairs, .fullFlush, .concealedHand, .oneVoidedSuit, .noHonors, .singleWait) }
        if has(.thirteenOrphans) { drop(.allTypes, .concealedHand, .singleWait) }
        if has(.allTerminals) { drop(.allTerminalsAndHonors, .allPungs, .outsideHand, .pungOfTerminalsOrHonors, .noHonors) }
        if has(.littleFourWinds) { drop(.bigThreeWinds) }
        if has(.littleThreeDragons) { drop(.twoDragonPungs, .dragonPung) }
        if has(.allHonors) { drop(.allTerminalsAndHonors, .allPungs, .outsideHand, .pungOfTerminalsOrHonors) }
        if has(.fourConcealedPungs) { drop(.allPungs, .concealedHand); selfDrawOnly() }
        if has(.pureTerminalChows) { drop(.sevenPairs, .fullFlush, .allChows, .pureDoubleChow, .twoTerminalChows, .oneVoidedSuit, .noHonors) }
        if has(.quadrupleChow) { drop(.pureTripleChow, .pureShiftedPungs, .tileHog, .pureDoubleChow) }
        if has(.fourPureShiftedPungs) { drop(.pureTripleChow, .pureShiftedPungs, .allPungs) }
        if has(.fourPureShiftedChows) { drop(.pureShiftedChows, .twoTerminalChows, .shortStraight) }
        if has(.allTerminalsAndHonors) { drop(.allPungs, .outsideHand, .pungOfTerminalsOrHonors) }
        if has(.sevenPairs) { drop(.concealedHand, .singleWait) }
        if has(.greaterHonorsAndKnittedTiles) || has(.lesserHonorsAndKnittedTiles) { drop(.allTypes, .concealedHand, .singleWait) }
        if has(.allEvenPungs) { drop(.allPungs, .allSimples, .noHonors) }
        if has(.fullFlush) { drop(.oneVoidedSuit, .noHonors) }
        if has(.pureTripleChow) { drop(.pureShiftedPungs, .pureDoubleChow) }
        if has(.upperTiles) { drop(.upperFour, .noHonors) }
        if has(.middleTiles) { drop(.allSimples, .noHonors) }
        if has(.lowerTiles) { drop(.lowerFour, .noHonors) }
        if has(.threeSuitedTerminalChows) { drop(.mixedDoubleChow, .twoTerminalChows, .noHonors, .allChows) }
        if has(.allFives) { drop(.allSimples, .noHonors) }
        if has(.upperFour) || has(.lowerFour) { drop(.noHonors) }
        if has(.reversibleTiles) { drop(.oneVoidedSuit) }
        if has(.lastTileDraw) || has(.outWithReplacementTile) { drop(.selfDrawn) }
        if has(.robbingTheKong) { drop(.lastTile) }
        if has(.meldedHand) { drop(.singleWait) }
        if has(.twoDragonPungs) { drop(.dragonPung) }
        if has(.allChows) || has(.allSimples) { drop(.noHonors) }
    }
}
