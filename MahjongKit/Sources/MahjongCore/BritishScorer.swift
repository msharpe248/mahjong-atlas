import Foundation

/// One of the nineteen special hands of the British game.
public enum BritishHand: String, CaseIterable, Sendable, Identifiable {
    case purity
    case allPairHonours, knitting, tripleKnitting
    case buriedTreasure, gatesOfHeaven, wrigglingSnake, thirteenWonders
    case imperialJade, headsAndTails, threeGreatScholars, allWindsAndDragons, fourBlessings, fourfoldPlenty
    case heavensBlessing, earthsBlessing, plumBlossom, moonFromTheSea, twofoldFortune

    public var id: String { rawValue }

    public enum Worth: Sendable {
        /// Scored like any hand, then doubled three more times.
        case threeDoubles
        case halfLimit
        case limit
        /// The limit while every set is concealed; half of it once a set has been claimed.
        case limitConcealed
    }

    private var info: (name: String, worth: Worth, about: String) {
        switch self {
        case .purity: ("Purity", .threeDoubles, "Four pungs or kongs and a pair, all in one suit, with no winds, dragons or chows.")
        case .allPairHonours: ("All Pair Honours", .halfLimit, "Seven pairs of ones, nines, winds and dragons. Concealed; the last tile may be a discard.")
        case .knitting: ("Knitting", .halfLimit, "Seven pairs, each one a number in each of the same two suits: a 3 of Bamboo with a 3 of Dots, and so on. Concealed; the last tile may be a discard.")
        case .tripleKnitting: ("Triple Knitting", .halfLimit, "Four sets of the same number in all three suits, and a pair of the same number in two suits. Concealed; the last tile may be a discard.")
        case .buriedTreasure: ("Buried Treasure", .limit, "Four concealed pungs and a pair, in one suit with winds and dragons. No kongs, and every tile drawn from the wall.")
        case .gatesOfHeaven: ("The Gates of Heaven", .limit, "In one suit: three ones, three nines, a run from 2 to 8 and any one more tile of the suit. Concealed; the last tile may be a discard.")
        case .wrigglingSnake: ("The Wriggling Snake", .limit, "A pair of ones and a run from 2 to 9 in one suit, with one of each wind. Concealed; the last tile may be a discard.")
        case .thirteenWonders: ("The Thirteen Unique Wonders", .limit, "One of every one, nine, wind and dragon, with any one of them paired. Concealed; the last tile may be a discard.")
        case .imperialJade: ("Imperial Jade", .limitConcealed, "Four pungs or kongs and a pair of green tiles: the green dragon and the 2, 3, 4, 6 and 8 of Bamboo.")
        case .headsAndTails: ("Heads and Tails", .limitConcealed, "Four pungs or kongs and a pair, all ones and nines.")
        case .threeGreatScholars: ("Three Great Scholars", .limitConcealed, "Pungs or kongs of all three dragons, with another pung or kong and a pair in one suit.")
        case .allWindsAndDragons: ("All Winds and Dragons", .limitConcealed, "Four pungs or kongs and a pair, with no suit tiles at all.")
        case .fourBlessings: ("Four Blessings Hovering Over the Door", .limitConcealed, "Pungs or kongs of all four winds, and any pair.")
        case .fourfoldPlenty: ("Fourfold Plenty", .limitConcealed, "Four kongs and a pair.")
        case .heavensBlessing: ("Heaven's Blessing", .limit, "East goes out with the fourteen tiles dealt.")
        case .earthsBlessing: ("Earth's Blessing", .limit, "Going out on East's very first discard.")
        case .plumBlossom: ("Gathering the Plum Blossom from the Roof", .limit, "Going out with the 5 of Dots drawn from the kong box.")
        case .moonFromTheSea: ("Plucking the Moon from the Bottom of the Sea", .limit, "Going out with the 1 of Dots as the last tile of the wall.")
        case .twofoldFortune: ("Twofold Fortune", .limit, "A kong, whose replacement tile makes another kong, whose replacement tile goes out.")
        }
    }

    public var name: String { info.name }
    public var worth: Worth { info.worth }
    public var summary: String { info.about }

    /// What the finished hand scores, where that is a fixed amount.
    public func value(concealed: Bool) -> Int? {
        switch worth {
        case .threeDoubles: nil
        case .halfLimit: BritishScorer.halfLimit
        case .limit: BritishScorer.limit
        case .limitConcealed: concealed ? BritishScorer.limit : BritishScorer.halfLimit
        }
    }

    /// What a loser scores for being one tile from the hand.
    public func fishing(concealed: Bool) -> Int? { value(concealed: concealed).map { $0 * 2 / 5 } }

    public var worthText: String {
        switch worth {
        case .threeDoubles: "3 doubles"
        case .halfLimit: "500"
        case .limit: "1,000"
        case .limitConcealed: "1,000 concealed, 500 exposed"
        }
    }
}

/// Scores hands under British rules: points for the sets, doubled for what the hand contains,
/// up to a limit of 1,000. Everyone's hand is scored, not only the winner's.
public enum BritishScorer {
    public static let limit = 1000
    public static let halfLimit = 500
    /// Tiles set aside as the kong box. Flowers and kongs are replaced from it, and it is not
    /// topped up; the hand is a draw when the rest of the wall is gone.
    public static let kongBox = 14
    public static let mahjong = 20

    /// Green dragon, and the 2, 3, 4, 6 and 8 of Bamboo.
    static let green: Set<Int> = [19, 20, 21, 23, 25, 32]

    static func isMajor(_ f: Int) -> Bool { f >= 27 || f % 9 == 0 || f % 9 == 8 }

    public static func setPoints(kong: Bool, face: TileFace, concealed: Bool) -> Int {
        (kong ? 8 : 2) * (isMajor(face.index) ? 2 : 1) * (concealed ? 2 : 1)
    }

    static func pairPoints(_ face: Int, seat: Wind, round: Wind) -> Int {
        if face >= 31 { return 2 }
        guard face >= 27 else { return 0 }
        return (face - 27 == seat.rawValue ? 2 : 0) + (face - 27 == round.rawValue ? 2 : 0)
    }

    // MARK: Shapes

    /// Exactly `need` pungs and a pair, with up to `chows` of the sets allowed to be a chow.
    static func canForm(_ counts: [Int], need: Int, chows: Int) -> Bool {
        func pungs(_ c: [Int], _ need: Int) -> Bool {
            var pairs = 0, sets = 0
            for n in c.prefix(34) {
                switch n {
                case 0: continue
                case 2: pairs += 1
                case 3: sets += 1
                default: return false
                }
            }
            return pairs == 1 && sets == need
        }
        if pungs(counts, need) { return true }
        guard chows > 0, need > 0 else { return false }
        var c = counts
        for s in 0..<3 {
            for r in 0..<7 {
                let i = s * 9 + r
                guard c[i] > 0, c[i + 1] > 0, c[i + 2] > 0 else { continue }
                c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1
                let ok = pungs(c, need - 1)
                c[i] += 1; c[i + 1] += 1; c[i + 2] += 1
                if ok { return true }
            }
        }
        return false
    }

    /// Exactly `need` pungs and a pair with `jokers` wild tiles to help, and no chows: the
    /// ordinary hand in a goulash.
    static func canFormWild(_ counts: [Int], need: Int, jokers: Int) -> Bool {
        // What each tile costs in jokers to turn into pungs, and how many pungs that makes. Four
        // of a tile are a pung and a single, and the single needs two jokers to be a pung too.
        func pungs(_ n: Int) -> (cost: Int, sets: Int) { [(0, 0), (2, 1), (1, 1), (0, 1), (2, 2)][min(n, 4)] }
        var cost = 0, sets = 0
        for n in counts.prefix(34) {
            let p = pungs(n)
            cost += p.cost
            sets += p.sets
        }
        // The pair made of two jokers.
        if cost + 2 <= jokers && sets <= need { return true }
        // The pair made from one of the tiles held.
        for n in counts.prefix(34) where n > 0 {
            let whole = pungs(n)
            let asPair: (cost: Int, sets: Int) = [(0, 0), (1, 0), (0, 0), (2, 1), (1, 1)][min(n, 4)]
            if cost - whole.cost + asPair.cost <= jokers && sets - whole.sets + asPair.sets <= need { return true }
        }
        return false
    }

    /// The special hand, if any, that the concealed tiles make by shape alone, with `jokers`
    /// wild tiles standing for whatever is missing.
    static func specialShape(_ c: [Int], jokers: Int) -> BritishHand? {
        guard jokers > 0 else { return specialShape(c) }
        guard c.prefix(34).reduce(0, +) + jokers == 14 else { return nil }
        let honors = (27..<34).reduce(0) { $0 + c[$1] }
        let suits = (0..<3).map { s in Array(c[(s * 9)..<(s * 9 + 9)]) }
        let used = (0..<3).filter { suits[$0].contains { $0 > 0 } }
        let majors = ChineseScorer.orphans
        let onlyMajors = (0..<34).allSatisfy { c[$0] == 0 || isMajor($0) }
        // The tile count already guarantees there are exactly enough jokers to fill each shape,
        // so it is enough that the tiles held fit inside it.
        if onlyMajors, majors.allSatisfy({ c[$0] <= 2 }), majors.filter({ c[$0] == 2 }).count <= 1 { return .thirteenWonders }
        if used.count == 1 {
            let s = suits[used[0]]
            let gates = [3, 1, 1, 1, 1, 1, 1, 1, 3]
            if honors == 0, (0..<9).reduce(0, { $0 + max(0, s[$1] - gates[$1]) }) <= 1 { return .gatesOfHeaven }
            let snake = [2, 1, 1, 1, 1, 1, 1, 1, 1]
            if (0..<9).allSatisfy({ s[$0] <= snake[$0] }), (27...30).allSatisfy({ c[$0] <= 1 }), (31...33).allSatisfy({ c[$0] == 0 }) {
                return .wrigglingSnake
            }
        }
        if onlyMajors, (0..<34).filter({ c[$0] % 2 == 1 }).count <= jokers { return .allPairHonours }
        guard honors == 0 else { return nil }
        for (a, b) in [(0, 1), (0, 2), (1, 2)] where suits[3 - a - b].allSatisfy({ $0 == 0 }) {
            if (0..<9).reduce(0, { $0 + abs(suits[a][$1] - suits[b][$1]) }) <= jokers { return .knitting }
        }
        for r in 0..<9 {
            for (a, b) in [(0, 1), (0, 2), (1, 2)] {
                var rest = suits
                var cost = 0
                for x in [a, b] {
                    if rest[x][r] > 0 { rest[x][r] -= 1 } else { cost += 1 }
                }
                var triples = 0
                for n in 0..<9 {
                    let most = max(rest[0][n], rest[1][n], rest[2][n])
                    triples += most
                    cost += 3 * most - rest[0][n] - rest[1][n] - rest[2][n]
                }
                if triples <= 4 && cost <= jokers { return .tripleKnitting }
            }
        }
        return nil
    }

    /// The special hand, if any, that fourteen concealed tiles make by shape alone.
    static func specialShape(_ c: [Int]) -> BritishHand? {
        guard c.prefix(34).reduce(0, +) == 14 else { return nil }
        if ChineseScorer.isThirteenOrphans(c) { return .thirteenWonders }
        let honors = (27..<34).reduce(0) { $0 + c[$1] }
        func suit(_ s: Int) -> [Int] { Array(c[(s * 9)..<(s * 9 + 9)]) }
        let suits = (0..<3).map(suit)
        let used = (0..<3).filter { suits[$0].contains { $0 > 0 } }
        if (0..<34).allSatisfy({ c[$0] % 2 == 0 && (c[$0] == 0 || isMajor($0)) }) { return .allPairHonours }
        if used.count == 1 {
            let s = suits[used[0]]
            if honors == 0, s[0] >= 3, s[8] >= 3, (1...7).allSatisfy({ s[$0] >= 1 }) { return .gatesOfHeaven }
            if s == [2, 1, 1, 1, 1, 1, 1, 1, 1], (27...30).allSatisfy({ c[$0] == 1 }) { return .wrigglingSnake }
        }
        guard honors == 0 else { return nil }
        if used.count == 2, suits[used[0]] == suits[used[1]] { return .knitting }
        // Triple knitting: take out a knitted pair, and what is left is the same in all three suits.
        for r in 0..<9 {
            for (a, b) in [(0, 1), (0, 2), (1, 2)] where suits[a][r] > 0 && suits[b][r] > 0 {
                var rest = suits
                rest[a][r] -= 1
                rest[b][r] -= 1
                if rest[0] == rest[1] && rest[1] == rest[2] { return .tripleKnitting }
            }
        }
        return nil
    }

    /// Whether concealed tiles with these counts, beside `melds` sets already made (`chows`
    /// of them chows), are a complete hand. In a goulash an ordinary hand may hold no chow.
    public static func isWinningShape(_ counts: [Int], melds: Int, chows: Int = 0, noChows: Bool = false, jokers: Int = 0) -> Bool {
        if jokers > 0 {
            return canFormWild(counts, need: 4 - melds, jokers: jokers) || (melds == 0 && specialShape(counts, jokers: jokers) != nil)
        }
        return canForm(counts, need: 4 - melds, chows: noChows ? 0 : max(0, 1 - chows)) || (melds == 0 && specialShape(counts) != nil)
    }

    // MARK: Scoring

    struct SetInfo {
        var chow: Bool
        var kong: Bool
        var face: Int
        var concealed: Bool
    }

    struct Tally {
        var lines: [ScoreLine] = []
        var points = 0
        var doubles = 0
        var hand: BritishHand?
        /// The fixed score of a special hand, to which only the flowers are added.
        var fixed: Int?
        /// The sets and pairs that were scored, each with its points, for the breakdown.
        var reading: [ScoredGroup]?

        var total: Int { fixed.map { $0 + min(limit, points << min(doubles, 12)) } ?? min(limit, points << min(doubles, 12)) }

        mutating func add(_ name: String, _ detail: String = "", _ n: Int) {
            guard n > 0 else { return }
            lines.append(ScoreLine(name: name, detail: detail, points: n))
            points += n
        }

        mutating func double(_ name: String, _ detail: String = "", _ n: Int = 1) {
            lines.append(ScoreLine(name: name, detail: detail, points: 0, doubles: n))
            doubles += n
        }

        func score() -> HandScore {
            // Points first, then the doubles applied to them.
            var out = lines.filter { $0.doubles == nil } + lines.filter { $0.doubles != nil }
            if let fixed, let hand {
                out.insert(ScoreLine(name: hand.name, detail: fixed == limit ? "Limit" : "Half limit", points: fixed), at: 0)
            } else if points << min(doubles, 12) > limit {
                out.append(ScoreLine(name: "Limit", detail: "No hand scores more than \(limit)", points: limit))
            }
            var score = HandScore(lines: out, points: total)
            score.reading = reading
            return score
        }
    }

    /// Points and doubles that every player scores for their flowers and seasons.
    private static func addFlowers(_ tiles: [TileFace], seat: Wind, to tally: inout Tally) {
        let flowers = tiles.filter { (34...37).contains($0.index) }
        let seasons = tiles.filter { (38...41).contains($0.index) }
        let n = flowers.count + seasons.count
        tally.add(n == 1 ? "Flower" : "Flowers and seasons ×\(n)", "4 each", 4 * n)
        if flowers.count == 4 {
            tally.double("All four flowers", "", 2)
        } else if flowers.contains(where: { $0.index - 34 == seat.rawValue }) {
            tally.double("Own flower")
        }
        if seasons.count == 4 {
            tally.double("All four seasons", "", 2)
        } else if seasons.contains(where: { $0.index - 38 == seat.rawValue }) {
            tally.double("Own season")
        }
    }

    /// Points and doubles that every player scores for their sets and pairs.
    /// The first `made` of the sets are the ones on the table.
    private static func addSets(_ sets: [SetInfo], made: Int, pairs: [Int], seat: Wind, round: Wind, to tally: inout Tally) {
        tally.reading = sets.enumerated().map { i, s in
            .set(chow: s.chow, kong: s.kong, face: s.face, melded: i < made, concealed: s.concealed,
                 value: s.chow ? 0 : setPoints(kong: s.kong, face: TileFace(index: s.face), concealed: s.concealed))
        } + pairs.map { .pair($0, value: pairPoints($0, seat: seat, round: round)) }
        for s in sets where !s.chow {
            let face = TileFace(index: s.face)
            tally.add("\(s.kong ? "Kong" : "Pung") of \(face.name())", s.concealed ? "concealed" : "exposed",
                      setPoints(kong: s.kong, face: face, concealed: s.concealed))
        }
        for p in pairs {
            tally.add("Pair of \(TileFace(index: p).name())", "", pairPoints(p, seat: seat, round: round))
        }
        for s in sets where !s.chow && s.face >= 27 {
            let face = TileFace(index: s.face)
            if s.face >= 31 { tally.double("\(face.name())s", "a set of dragons") }
            if s.face - 27 == seat.rawValue { tally.double("Own wind", "a set of \(face.name())") }
            if s.face - 27 == round.rawValue { tally.double("Wind of the round", "a set of \(face.name()) ") }
        }
    }

    private static func exposedSets(_ melds: [ChineseMeld]) -> [SetInfo] {
        melds.map { SetInfo(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index, concealed: $0.kind == .kong && $0.concealed) }
    }

    /// Scores the hand of the player who has gone out, choosing the reading worth the most.
    /// Returns nil when the tiles do not make a hand.
    public static func score(_ win: ChineseWin) -> HandScore? { best(win)?.score() }

    /// The best reading of the hand. Jokers (in a goulash) stand for whichever tiles score most.
    static func best(_ win: ChineseWin) -> Tally? {
        let jokers = win.concealed.filter(\.isJoker).count
        guard jokers > 0 else { return bestNatural(win) }
        let naturals = win.concealed.filter { !$0.isJoker }
        let held = naturals.counts34
        var best: Tally?
        if win.melds.isEmpty, let hand = specialShape(held, jokers: jokers) {
            var tally = Tally()
            tally.hand = hand
            tally.fixed = hand.value(concealed: true)
            addFlowers(win.flowerTiles, seat: win.seatWind, to: &tally)
            best = tally
        }
        // For an ordinary hand a joker is only ever worth using as a tile already held, or as
        // a dragon or a scoring wind.
        var options = Set(naturals.map(\.index))
        options.formUnion([31, 32, 33, 27 + win.seatWind.rawValue, 27 + win.prevalentWind.rawValue])
        let choices = options.sorted()
        // A joker cannot be a fifth copy of a tile: count the ones in the player's own sets too.
        var used = held
        for m in win.melds where m.kind != .chow { used[m.face.index] += m.kind == .kong ? 4 : 3 }
        var chosen: [Int] = []
        func assign(_ from: Int) {
            if chosen.count == jokers {
                var w = win
                w.concealed = naturals + chosen.map(TileFace.init(index:))
                if let tally = bestNatural(w), best == nil || tally.total > best!.total { best = tally }
                return
            }
            for i in from..<choices.count where used[choices[i]] + chosen.filter({ $0 == choices[i] }).count < 4 {
                chosen.append(choices[i])
                assign(i)
                chosen.removeLast()
            }
        }
        assign(0)
        return best
    }

    static func bestNatural(_ win: ChineseWin) -> Tally? {
        let counts = win.concealed.counts34
        let t = win.winningTile.index
        let concealedHand = win.melds.allSatisfy { $0.kind == .kong && $0.concealed }
        var best: Tally?
        func consider(_ tally: Tally) {
            if best == nil || tally.total > best!.total { best = tally }
        }
        func special(_ hand: BritishHand, concealed: Bool = true) -> Tally {
            var tally = Tally()
            tally.hand = hand
            tally.fixed = hand.value(concealed: concealed)
            // Flowers are added, with the doubles for the flowers themselves and nothing else.
            addFlowers(win.flowerTiles, seat: win.seatWind, to: &tally)
            return tally
        }
        if win.melds.isEmpty, let hand = specialShape(counts) { consider(special(hand)) }

        let meldChows = win.melds.filter { $0.kind == .chow }.count
        let allowed = win.noChows ? 0 : 1
        for d in ChineseScorer.decompositions(counts, need: 4 - win.melds.count) {
            guard meldChows + d.sets.filter(\.chow).count <= allowed else { continue }
            var sets = exposedSets(win.melds)
            var mine = d.sets.map { SetInfo(chow: $0.chow, kong: false, face: $0.face, concealed: true) }
            // A pung finished with a discard is an exposed one, unless the tile can be read
            // as finishing the pair or a chow instead.
            if !win.selfDrawn, d.pair != t, !mine.contains(where: { $0.chow && (0...2).contains(t - $0.face) }),
               let i = mine.firstIndex(where: { !$0.chow && $0.face == t }) {
                mine[i].concealed = false
            }
            sets += mine
            var tiles = [d.pair]
            for s in sets { tiles += s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face] }
            let suits = Set(tiles.filter { $0 < 27 }.map { $0 / 9 })
            let honors = tiles.contains { $0 >= 27 }
            let pungs = sets.filter { !$0.chow }
            let allPungs = pungs.count == 4

            // The limit hands that are a way of going out rather than a pattern.
            if win.isHeavenly { consider(special(.heavensBlessing)) }
            if win.isEarthly { consider(special(.earthsBlessing)) }
            if win.selfDrawn && (win.isReplacement || win.isFlowerReplacement) && t == 13 { consider(special(.plumBlossom)) }
            if win.selfDrawn && win.isLastTile && t == 9 { consider(special(.moonFromTheSea)) }
            if win.selfDrawn && win.isDoubleKong { consider(special(.twofoldFortune)) }

            if allPungs {
                if pungs.allSatisfy(\.kong) { consider(special(.fourfoldPlenty, concealed: concealedHand)) }
                if (27...30).allSatisfy({ w in pungs.contains { $0.face == w } }) { consider(special(.fourBlessings, concealed: concealedHand)) }
                if suits.isEmpty { consider(special(.allWindsAndDragons, concealed: concealedHand)) }
                if (31...33).allSatisfy({ w in pungs.contains { $0.face == w } }), d.pair < 27,
                   let other = pungs.first(where: { $0.face < 27 }), other.face / 9 == d.pair / 9 {
                    consider(special(.threeGreatScholars, concealed: concealedHand))
                }
                if tiles.allSatisfy({ $0 < 27 && isMajor($0) }) { consider(special(.headsAndTails, concealed: concealedHand)) }
                if tiles.allSatisfy(green.contains) { consider(special(.imperialJade, concealed: concealedHand)) }
                if win.melds.isEmpty && win.selfDrawn && suits.count <= 1 { consider(special(.buriedTreasure)) }
            }

            var tally = Tally()
            tally.add("Mah-Jong", "", mahjong)
            addSets(sets, made: win.melds.count, pairs: [d.pair], seat: win.seatWind, round: win.prevalentWind, to: &tally)
            if win.selfDrawn { tally.add("Winning tile from the wall", "", 2) }
            addFlowers(win.flowerTiles, seat: win.seatWind, to: &tally)
            if suits.count == 1 {
                if allPungs && !honors {
                    tally.hand = .purity
                    tally.double("Purity", "one suit, no chows, no winds or dragons", 3)
                } else {
                    tally.double("Clean hand", honors ? "one suit with winds or dragons" : "one suit")
                }
            }
            if allPungs && !win.noChows { tally.double("No chows") }
            if concealedHand { tally.double("All concealed") }
            if tiles.allSatisfy(isMajor) { tally.double("All majors", "ones, nines, winds and dragons") }
            if win.isLastTile { tally.double(win.selfDrawn ? "Last tile of the wall" : "Final discard") }
            if win.selfDrawn && (win.isReplacement || win.isFlowerReplacement) { tally.double("Tile from the kong box") }
            if win.isRobbingKong { tally.double("Robbing a kong") }
            if win.isOriginalCall { tally.double("Original call", "ready since the first discard") }
            consider(tally)
        }
        return best
    }

    /// Scores the hand of a player who did not go out: the sets and scoring pairs they hold,
    /// with the doubles everyone is entitled to. A player one tile from a special hand
    /// ("fishing") scores two fifths of it instead, if that is more.
    /// Where a hand needs `minimum` to go out, a special hand worth less is nobody's to fish for.
    public static func loserScore(concealed: [TileFace], melds: [ChineseMeld], flowers: [TileFace], seat: Wind, round: Wind,
                                  noChows: Bool = false, minimum: Int = 0) -> HandScore {
        var counts = concealed.counts34
        // A loser's jokers (in a goulash) each turn a pair into a pung, the best pairs first.
        var jokers = concealed.filter(\.isJoker).count
        for f in (0..<34).sorted(by: { (isMajor($0) ? 1 : 0, $0) > (isMajor($1) ? 1 : 0, $1) }) where jokers > 0 && counts[f] == 2 {
            counts[f] = 3
            jokers -= 1
        }
        var sets = exposedSets(melds)
        var pairs: [Int] = []
        for f in 0..<34 {
            if counts[f] >= 3 { sets.append(SetInfo(chow: false, kong: false, face: f, concealed: true)) }
            if counts[f] == 2 { pairs.append(f) }
        }
        var tally = Tally()
        addSets(sets, made: melds.count, pairs: pairs, seat: seat, round: round, to: &tally)
        addFlowers(flowers, seat: seat, to: &tally)
        var best = tally
        if let hand = fishing(concealed: concealed, melds: melds, seat: seat, round: round, noChows: noChows, minimum: minimum) {
            var fished = Tally()
            if let part = hand.fishing(concealed: melds.allSatisfy { $0.kind == .kong && $0.concealed }) {
                fished.lines = [ScoreLine(name: "Fishing for \(hand.name)", detail: "two fifths", points: part)]
                fished.hand = hand
                var bonus = Tally()
                addFlowers(flowers, seat: seat, to: &bonus)
                fished.lines += bonus.lines
                fished.fixed = part
                fished.points = bonus.points
                fished.doubles = bonus.doubles
                // `score()` would label the fixed part as a finished hand; build the line by hand.
                let total = fished.total
                if total > best.total { return HandScore(lines: fished.lines, points: total) }
            } else {
                tally.double("Fishing for Purity", "", 3)
                if tally.total > best.total { best = tally }
            }
        }
        return best.score()
    }

    /// Whether any one tile would complete the hand: a quick check before the slower search.
    private static func isWinningShapeNear(_ concealed: [TileFace], melds: [ChineseMeld], noChows: Bool) -> Bool {
        var counts = concealed.counts34
        let jokers = concealed.filter(\.isJoker).count
        let chows = melds.filter { $0.kind == .chow }.count
        for f in 0..<34 where counts[f] < 4 {
            counts[f] += 1
            defer { counts[f] -= 1 }
            if isWinningShape(counts, melds: melds.count, chows: chows, noChows: noChows, jokers: jokers) { return true }
        }
        return false
    }

    /// The best special hand that one more tile would complete, if any.
    public static func fishing(concealed: [TileFace], melds: [ChineseMeld], seat: Wind, round: Wind, noChows: Bool = false,
                               minimum: Int = 0) -> BritishHand? {
        let counts = concealed.counts34
        guard isWinningShapeNear(concealed, melds: melds, noChows: noChows) else { return nil }
        var found: (hand: BritishHand, worth: Int)?
        for f in 0..<34 where counts[f] < 4 {
            let face = TileFace(index: f)
            var w = ChineseWin(concealed: concealed + [face], melds: melds, winningTile: face, selfDrawn: false,
                               seatWind: seat, prevalentWind: round, flowers: 0)
            w.noChows = noChows
            guard let tally = best(w), let hand = tally.hand else { continue }
            // A hand of a fixed amount that is too little to go out with is not one to fish for.
            if let fixed = tally.fixed, fixed < minimum { continue }
            let worth = tally.fixed ?? 1
            if found == nil || worth > found!.worth { found = (hand, worth) }
        }
        return found?.hand
    }
}
