import Foundation

/// A scoring pattern the computer player can aim for, with a way to measure how far away it is.
struct ChineseGoal: Sendable {
    struct RequiredSet: Sendable {
        /// true = chow, false = pung, nil = loose tiles that can never be melded.
        var chow: Bool?
        var face: Int
        var tiles: [Int]
    }

    enum Kind: Sendable {
        case plain
        /// Specific sets, plus `free` unconstrained sets and a pair.
        case template([RequiredSet], free: Int)
        /// Any hand built only from the allowed tiles.
        case filter(mask: [Bool], pungsOnly: Bool)
        case sevenPairs
        case thirteenOrphans
        case honorsAndKnitted(mask: [Bool])
        /// Australian: a hand on the sheet, by its number.
        case sheet(Int)
    }

    var name: String
    /// Rough points the finished hand is worth, including the small extras that usually come along.
    var value: Int
    var kind: Kind
    /// Simple enough for a beginner to chase.
    var basic = false
    /// Only reachable with a concealed hand (riichi: a plain hand needs riichi to have a yaku).
    var closedOnly = false

    var weight: Double { value <= 1 ? 0 : 5 * log2(Double(value)) }
    var isReal: Bool { value >= 6 }

    static let all: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 1, kind: .plain, basic: true)]
        func chow(_ suit: Int, _ start: Int) -> RequiredSet {
            let f = suit * 9 + start
            return RequiredSet(chow: true, face: f, tiles: [f, f + 1, f + 2])
        }
        func pung(_ f: Int) -> RequiredSet { RequiredSet(chow: false, face: f, tiles: [f, f, f]) }
        func add(_ name: String, _ value: Int, _ sets: [RequiredSet], basic: Bool = false) {
            g.append(ChineseGoal(name: name, value: value, kind: .template(sets, free: 4 - sets.count), basic: basic))
        }
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        let perms = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]

        for r in 0...6 { add("Mixed Triple Chow", 8, [chow(0, r), chow(1, r), chow(2, r)], basic: true) }
        for p in perms { add("Mixed Straight", 8, [chow(p[0], 0), chow(p[1], 3), chow(p[2], 6)]) }
        for s in 0..<3 { add("Pure Straight", 16, [chow(s, 0), chow(s, 3), chow(s, 6)], basic: true) }
        for p in perms { for r in 0...4 { add("Mixed Shifted Chows", 6, [chow(p[0], r), chow(p[1], r + 1), chow(p[2], r + 2)]) } }
        for s in 0..<3 {
            for r in 0...4 { add("Pure Shifted Chows", 16, [chow(s, r), chow(s, r + 1), chow(s, r + 2)]) }
            for r in 0...2 { add("Pure Shifted Chows", 16, [chow(s, r), chow(s, r + 2), chow(s, r + 4)]) }
            for r in 0...6 { add("Pure Triple Chow", 24, [chow(s, r), chow(s, r), chow(s, r)]) }
            for r in 0...6 { add("Pure Shifted Pungs", 24, [pung(s * 9 + r), pung(s * 9 + r + 1), pung(s * 9 + r + 2)]) }
        }
        for p in perms { for r in 0...6 { add("Mixed Shifted Pungs", 8, [pung(p[0] * 9 + r), pung(p[1] * 9 + r + 1), pung(p[2] * 9 + r + 2)]) } }
        for r in 0...8 { add("Triple Pung", 16, [pung(r), pung(9 + r), pung(18 + r)]) }
        for set in ChineseScorer.knittedSets {
            g.append(ChineseGoal(name: "Knitted Straight", value: 12,
                                 kind: .template([RequiredSet(chow: nil, face: -1, tiles: set)], free: 1)))
            g.append(ChineseGoal(name: "Honors and Knitted Tiles", value: 12,
                                 kind: .honorsAndKnitted(mask: mask { $0 >= 27 || set.contains($0) })))
        }
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Full Flush", value: 24, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "Half Flush", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
        }
        g.append(ChineseGoal(name: "All Pungs", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true), basic: true))
        func ranks(_ r: ClosedRange<Int>) -> [Bool] { mask { $0 < 27 && r.contains($0 % 9 + 1) } }
        g.append(ChineseGoal(name: "Upper Four", value: 12, kind: .filter(mask: ranks(6...9), pungsOnly: false)))
        g.append(ChineseGoal(name: "Lower Four", value: 12, kind: .filter(mask: ranks(1...4), pungsOnly: false)))
        g.append(ChineseGoal(name: "Upper Tiles", value: 24, kind: .filter(mask: ranks(7...9), pungsOnly: false)))
        g.append(ChineseGoal(name: "Middle Tiles", value: 24, kind: .filter(mask: ranks(4...6), pungsOnly: false)))
        g.append(ChineseGoal(name: "Lower Tiles", value: 24, kind: .filter(mask: ranks(1...3), pungsOnly: false)))
        g.append(ChineseGoal(name: "All Terminals and Honors", value: 32,
                             kind: .filter(mask: mask { $0 >= 27 || $0 % 9 == 0 || $0 % 9 == 8 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "Seven Pairs", value: 24, kind: .sevenPairs, basic: true))
        g.append(ChineseGoal(name: "Thirteen Orphans", value: 88, kind: .thirteenOrphans))
        return g
    }()
}

extension ChineseGoal {
    /// What a Hong Kong hand can aim for. Values are on the same scale as the Chinese goals
    /// (so 8 is "enough to go out"), not in faan.
    static let hongKong: [ChineseGoal] = {
        // A plain hand is worth having, since a concealed hand of chows with no flowers
        // reaches three faan, but not worth opening the hand for.
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func pung(_ f: Int) -> RequiredSet { RequiredSet(chow: false, face: f, tiles: [f, f, f]) }
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All in Triplets", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Mixed One Suit", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "All One Suit", value: 24, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        for pair in [[31, 32], [31, 33], [32, 33]] {
            g.append(ChineseGoal(name: "Small Dragons", value: 16, kind: .template(pair.map(pung), free: 2)))
        }
        g.append(ChineseGoal(name: "Great Dragons", value: 48, kind: .template([31, 32, 33].map(pung), free: 1)))
        g.append(ChineseGoal(name: "Mixed Orphans", value: 12,
                             kind: .filter(mask: mask { $0 >= 27 || $0 % 9 == 0 || $0 % 9 == 8 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "All Honor Tiles", value: 64, kind: .filter(mask: mask { $0 >= 27 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "Thirteen Orphans", value: 88, kind: .thirteenOrphans))
        return g
    }()
}

extension ChineseGoal {
    /// What a Taiwanese hand can aim for. There is no minimum, so any complete hand is the
    /// usual target and the rest are worth taking when they come.
    static let taiwanese: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All Triplets", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Mixed One Suit", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "Pure One Suit", value: 16, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        return g
    }()
}

extension ChineseGoal {
    /// What a riichi hand can aim for. A concealed hand always has riichi to fall back on, so
    /// the plain hand is a real target, but only while nothing has been called. An open hand
    /// needs a yaku of its own: simples, a value pung, a flush or all pungs.
    static func riichi(seat: Wind, round: Wind) -> [ChineseGoal] {
        var g: [ChineseGoal] = [ChineseGoal(name: "Concealed hand", value: 8, kind: .plain, basic: true, closedOnly: true)]
        func pung(_ f: Int) -> RequiredSet { RequiredSet(chow: false, face: f, tiles: [f, f, f]) }
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All Simples", value: 6, kind: .filter(mask: mask { $0 < 27 && $0 % 9 != 0 && $0 % 9 != 8 }, pungsOnly: false), basic: true))
        for face in Set([31, 32, 33, 27 + seat.rawValue, 27 + round.rawValue]).sorted() {
            g.append(ChineseGoal(name: "Value Pung", value: 6, kind: .template([pung(face)], free: 3), basic: true))
        }
        g.append(ChineseGoal(name: "All Pungs", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true)))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Half Flush", value: 12, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false)))
            g.append(ChineseGoal(name: "Full Flush", value: 24, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false)))
        }
        g.append(ChineseGoal(name: "Seven Pairs", value: 8, kind: .sevenPairs))
        g.append(ChineseGoal(name: "Thirteen Orphans", value: 88, kind: .thirteenOrphans))
        return g
    }
}

extension ChineseGoal {
    /// What a Sichuan hand can aim for. Any complete hand wins, and winning early matters
    /// more than winning big, so the plain hand is the usual target.
    static let sichuan: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All Pungs", value: 6, kind: .filter(mask: mask { $0 < 27 }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Full Flush", value: 12, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        g.append(ChineseGoal(name: "Seven Pairs", value: 8, kind: .sevenPairs))
        return g
    }()
}

extension ChineseGoal {
    /// What a Singaporean hand can aim for. One tai is enough to go out and bonus tiles often
    /// supply it, so any complete hand is the usual target.
    static let singaporean: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func pung(_ f: Int) -> RequiredSet { RequiredSet(chow: false, face: f, tiles: [f, f, f]) }
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All Pungs", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Half Colour", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "Full Colour", value: 24, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        for pair in [[31, 32], [31, 33], [32, 33]] {
            g.append(ChineseGoal(name: "Small Three Dragons", value: 12, kind: .template(pair.map(pung), free: 2)))
        }
        g.append(ChineseGoal(name: "All Dragons", value: 48, kind: .template([31, 32, 33].map(pung), free: 1)))
        g.append(ChineseGoal(name: "Half Terminals", value: 16,
                             kind: .filter(mask: mask { $0 >= 27 || $0 % 9 == 0 || $0 % 9 == 8 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "Thirteen Wonders", value: 64, kind: .thirteenOrphans))
        return g
    }()
}

extension ChineseGoal {
    /// What a Filipino hand can aim for. Any complete hand goes out and the extras are small,
    /// so finishing first is what matters.
    static let filipino: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 4, kind: .plain, basic: true)]
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        g.append(ChineseGoal(name: "All Pongs", value: 5, kind: .filter(mask: mask { $0 < 27 }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Full Flush", value: 6, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        return g
    }()
}

extension ChineseGoal {
    /// What a Vietnamese hand can aim for. Any complete hand goes out, and the flowers and
    /// jokers set aside often score more than the hand does, so the plain hand is the usual
    /// target; the one-suit hands and the hands of sets are worth turning toward.
    static let vietnamese: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        func pung(_ f: Int) -> RequiredSet { RequiredSet(chow: false, face: f, tiles: [f, f, f]) }
        g.append(ChineseGoal(name: "All Sets", value: 8, kind: .filter(mask: mask { _ in true }, pungsOnly: true), basic: true))
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Half Flush", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "Full Flush", value: 32, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: false), basic: true))
        }
        g.append(ChineseGoal(name: "All Terminals and Honors", value: 32,
                             kind: .filter(mask: mask { $0 >= 27 || $0 % 9 == 0 || $0 % 9 == 8 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "All Honors", value: 128, kind: .filter(mask: mask { $0 >= 27 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "Big Three Dragons", value: 48, kind: .template([pung(31), pung(32), pung(33)], free: 1)))
        g.append(ChineseGoal(name: "Thirteen Orphans", value: 64, kind: .thirteenOrphans))
        return g
    }()
}

extension ChineseGoal {
    /// What an Indian hand can aim for: there is no scoring, so only finishing first matters.
    static let indian: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 4, kind: .plain, basic: true)]
}

extension ChineseGoal {
    /// What a British hand can aim for. Any complete hand goes out, but it may hold only one
    /// chow, so the usual target is pungs; a one-suit hand doubles, and the special hands
    /// that come up most are worth knowing.
    static let british: [ChineseGoal] = {
        var g: [ChineseGoal] = [ChineseGoal(name: "Any complete hand", value: 3, kind: .plain, basic: true)]
        func mask(_ allowed: (Int) -> Bool) -> [Bool] { (0..<34).map(allowed) }
        for s in 0..<3 {
            g.append(ChineseGoal(name: "Clean hand", value: 8, kind: .filter(mask: mask { $0 / 9 == s || $0 >= 27 }, pungsOnly: false), basic: true))
            g.append(ChineseGoal(name: "Purity", value: 24, kind: .filter(mask: mask { $0 / 9 == s }, pungsOnly: true)))
        }
        g.append(ChineseGoal(name: "All majors", value: 12,
                             kind: .filter(mask: mask { $0 >= 27 || $0 % 9 == 0 || $0 % 9 == 8 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "All Winds and Dragons", value: 64, kind: .filter(mask: mask { $0 >= 27 }, pungsOnly: true)))
        g.append(ChineseGoal(name: "The Thirteen Unique Wonders", value: 64, kind: .thirteenOrphans))
        return g
    }()
}

/// What a Chinese hand is working toward, for hints and the helper panel.
public struct ChinesePlan: Sendable, Identifiable {
    public var name: String
    public var tilesAway: Int
    public var id: String { name }
}

struct ChineseBrain {
    struct State {
        var counts: [Int]
        var melds: [ChineseMeld]
        /// Wild tiles held (a British goulash). Each one stands for a tile still needed.
        var jokers = 0
        /// Vietnamese: the jokers held, each of which stands for one kind of tile only.
        var wild: [LimitedJoker] = []
    }

    let level: BotLevel
    let game: Game
    let seat: Seat
    /// Copies of each face this player has not seen yet.
    let unseen: [Int]
    let discarded: [Int]
    let goals: [ChineseGoal]
    /// Answers already worked out during this decision.
    final class Memo { var distances: [[Int]: Int?] = [:] }
    private let memo = Memo()

    /// - Parameter only: The one hand to play for, by name: the hand a player is aiming for.
    ///   Left out, every hand of the rules is weighed.
    init(level: BotLevel, game: Game, seat: Seat, only: String? = nil) {
        self.level = level
        self.game = game
        self.seat = seat
        var seen = [Int](repeating: 0, count: 34)
        var discarded = [Int](repeating: 0, count: 34)
        for (s, p) in game.players.enumerated() {
            // Jokers (a British goulash) are not one of the 34 tiles being counted.
            for t in p.discards where t.face.index < 34 { seen[t.face.index] += 1; discarded[t.face.index] += 1 }
            for m in p.melds where !m.concealed || s == seat { for t in m.tiles where t.face.index < 34 { seen[t.face.index] += 1 } }
        }
        for t in game.players[seat].hand where t.face.index < 34 { seen[t.face.index] += 1 }
        self.unseen = seen.map { max(0, 4 - $0) }
        self.discarded = discarded
        var all: [ChineseGoal]
        switch game.rules {
        case .hongKong: all = ChineseGoal.hongKong
        case .taiwanese: all = ChineseGoal.taiwanese
        case .riichi: all = ChineseGoal.riichi(seat: game.seatWind(seat), round: game.prevalentWind)
        case .sichuan: all = ChineseGoal.sichuan
        case .singaporean: all = ChineseGoal.singaporean
        case .british: all = ChineseGoal.british
        case .filipino: all = ChineseGoal.filipino
        case .indian: all = ChineseGoal.indian
        case .vietnamese:
            all = ChineseGoal.vietnamese
            if game.plays(.vietnameseSevenPairs), game.vietnamese?.isModern != true {
                all.append(ChineseGoal(name: "Seven Pairs", value: 32, kind: .sevenPairs))
            }
        case .australian:
            // Every hand on the sheet this player has not crossed off. They are all worth the
            // same, so the nearest is the one to play for.
            let crossed = game.crossed(seat)
            let plain = game.plainHandValue
            all = game.sheet.filter { !crossed.contains($0.id) }.map { hand in
                // Where hands score their own values, a dearer hand is worth going further for.
                let worth = plain.map { min(16, max(3, 4 + (hand.value?.value ?? $0) * 4 / 1000)) } ?? 8
                return ChineseGoal(name: hand.name, value: worth, kind: .sheet(hand.id), basic: true)
            }
            if all.isEmpty { all = [ChineseGoal(name: "Any complete hand", value: 1, kind: .plain, basic: true)] }
        default: all = ChineseGoal.all
        }
        if game.plays(.sevenPairs) || game.plays(.singaporeSevenPairs) { all.append(ChineseGoal(name: "Seven Pairs", value: 8, kind: .sevenPairs)) }
        // Hands added to the game, each a goal of its own. A joker cannot stand in one, so a
        // player holding jokers leaves them alone.
        if game.rules != .australian, game.handChoice != nil, game.jokers(of: seat) == 0 {
            all += game.addedHands.map { ChineseGoal(name: $0.name, value: 12, kind: .sheet($0.id)) }
        }
        let known = level == .beginner ? all.filter(\.basic) : all
        let chosen = only.map { name in known.filter { $0.name == name } } ?? []
        self.goals = chosen.isEmpty ? known : chosen
    }

    var state: State {
        let p = game.players[seat]
        // Sichuan: tiles of the suit given up are not part of any plan; they are thrown first.
        let gone = game.voided?[seat] ?? nil
        return State(counts: game.handFaces(seat).filter { gone == nil || $0.suit != gone }.counts34, melds: p.melds.map {
            ChineseMeld($0.kind == .chow ? .chow : $0.kind == .pung ? .pung : .kong, $0.face, concealed: $0.concealed)
        }, jokers: game.jokers(of: seat), wild: game.rules == .vietnamese ? game.limitedJokers(of: seat) : [])
    }

    // MARK: Evaluation

    /// Tiles still needed to finish `goal`, or nil if it is out of reach.
    func distance(_ goal: ChineseGoal, _ s: State) -> Int? {
        if case .sheet(let id) = goal.kind {
            // The same hands are weighed against the same tiles several times in one decision.
            let key = [id, s.melds.count] + s.counts
            if let known = memo.distances[key] { return known }
            let d = game.sheetHand(id).flatMap { AustralianScorer.distance($0, counts: s.counts, melds: s.melds, seat: game.seatWind(seat)) }
            memo.distances[key] = d
            return d
        }
        // Indian: sets run across the suits and a joker fits only some of them, so the count
        // is made with the jokers in it.
        if game.rules == .indian {
            return IndianScorer.distance(s.counts, need: game.rules.setsInHand - s.melds.count, jokers: s.jokers)
        }
        if game.rules == .vietnamese, !s.wild.isEmpty {
            // Each joker stands for one kind of tile, so only those that fit the hand aimed
            // for bring it nearer. The plain hand is counted exactly when it is close.
            let least = (s.counts.reduce(0, +) + s.wild.count) % 3 == 2 ? 0 : 1
            switch goal.kind {
            case .plain:
                return VietnameseScorer.distance(s.counts, need: game.rules.setsInHand - s.melds.count, wild: s.wild)
            case .filter(let mask, _):
                let usable = s.wild.filter { j in (0..<34).contains { mask[$0] && j.stands(for: $0) } }.count
                return naturalDistance(goal, s).map { max(least, $0 - usable) }
            default:
                return naturalDistance(goal, s).map { max(least, $0 - s.wild.count) }
            }
        }
        guard s.jokers > 0 else { return naturalDistance(goal, s) }
        // Thirteen different tiles leave no room for a wild one to be a second copy, but the
        // estimate is close enough: each joker is one tile fewer to find.
        return naturalDistance(goal, s).map { max(0, $0 - s.jokers) }
    }

    func naturalDistance(_ goal: ChineseGoal, _ s: State) -> Int? {
        let careful = level == .expert
        if goal.closedOnly && s.melds.contains(where: { !$0.concealed }) { return nil }
        switch goal.kind {
        case .plain:
            return Shanten.standard(s.counts, need: game.rules.setsInHand - s.melds.count, maxRuns: runsLeft(s))
        case .template(let sets, let free):
            var required = sets
            var freeLeft = free
            for m in s.melds {
                if let i = required.firstIndex(where: { $0.chow == (m.kind == .chow) && $0.face == m.face.index }) {
                    required.remove(at: i)
                } else if freeLeft > 0 {
                    freeLeft -= 1
                } else {
                    return nil
                }
            }
            var c = s.counts
            var missing = 0
            var short: [(tile: Int, n: Int)] = []
            for set in required {
                for t in set.tiles {
                    if c[t] > 0 { c[t] -= 1; continue }
                    missing += 1
                    if let i = short.firstIndex(where: { $0.tile == t }) { short[i].n += 1 } else { short.append((t, 1)) }
                }
            }
            if missing > 5 { return nil }
            if careful && short.contains(where: { unseen[$0.tile] < $0.n }) { return nil }
            return missing + Shanten.standard(c, need: freeLeft, maxRuns: runsLeft(s))
        case .filter(let mask, let pungsOnly):
            for m in s.melds {
                if pungsOnly && m.kind == .chow { return nil }
                let f = m.face.index
                if !mask[f] || (m.kind == .chow && !(mask[f + 1] && mask[f + 2])) { return nil }
            }
            var c = s.counts
            for i in 0..<34 where !mask[i] { c[i] = 0 }
            return Shanten.standard(c, need: game.rules.setsInHand - s.melds.count, pungsOnly: pungsOnly, maxRuns: runsLeft(s))
        case .sevenPairs:
            return s.melds.isEmpty ? Shanten.sevenPairs(s.counts) : nil
        case .thirteenOrphans:
            guard s.melds.isEmpty else { return nil }
            if careful && ChineseScorer.orphans.contains(where: { s.counts[$0] == 0 && unseen[$0] == 0 }) { return nil }
            return Shanten.thirteenOrphans(s.counts)
        case .honorsAndKnitted(let mask):
            guard s.melds.isEmpty else { return nil }
            return 14 - (0..<34).reduce(0) { $0 + (mask[$1] && s.counts[$1] > 0 ? 1 : 0) }
        case .sheet:
            return nil
        }
    }

    /// How many more chows the hand may hold. British rules allow one in all.
    func runsLeft(_ s: State) -> Int {
        guard game.rules == .british else { return .max }
        return game.isGoulash || s.melds.contains { $0.kind == .chow } ? 0 : 1
    }

    /// Relaxed scoring: any complete hand can go out, so a plain hand is worth chasing.
    var relaxed: Bool { game.pointsToGoOut <= 1 }
    func counts(_ goal: ChineseGoal) -> Bool {
        if goal.isReal { return true }
        if case .plain = goal.kind { return relaxed }
        return false
    }

    func utility(_ goal: ChineseGoal, _ d: Int) -> Double {
        // Under relaxed scoring a plain hand is as good a target as an 8-point pattern.
        let weight = relaxed && !goal.isReal ? max(goal.weight, 15) : goal.weight
        return weight - 10 * Double(d)
    }

    /// Tiles that would complete the hand for at least 8 points, weighted by how many are left.
    func validOuts(_ s: State) -> Int {
        var outs = 0
        for w in game.winningFaces(s.counts, melds: s.melds.count, chows: s.melds.filter { $0.kind == .chow }.count, jokers: s.jokers, sets: s.melds, seat: seat,
                                   wild: game.rules == .vietnamese ? s.wild : nil) where unseen[w] > 0 {
            // Where there is no minimum a complete shape is enough (and scoring one with wild
            // tiles in it is slow).
            if game.pointsToGoOut <= 0 {
                outs += unseen[w]
            } else if let score = game.score(completing: s.counts, melds: s.melds, with: TileFace(index: w), for: seat),
                      game.canGoOut(score) {
                outs += unseen[w]
            }
        }
        return outs
    }

    /// How good a hand is, looking only at the given goals. Works for 13- and 14-tile hands alike.
    func value(_ s: State, goals candidates: [ChineseGoal]) -> Double {
        var best = -1000.0
        var ready = false
        var distances: [(ChineseGoal, Int)] = []
        for g in candidates {
            guard let d = distance(g, s) else { continue }
            distances.append((g, d))
            if d <= 1 { ready = true }
            best = max(best, utility(g, d))
        }
        guard ready, level != .beginner, s.counts.reduce(0, +) % 3 == 1 else { return best }
        let outs = validOuts(s)
        if outs > 0 { return 30 + Double(min(outs, 12)) }
        // Ready, but nothing left would score 8 points: treat the ready goals as further away.
        return distances.reduce(-1000.0) { max($0, utility($1.0, $1.1) - ($1.1 <= 1 ? 8 : 0)) }
    }

    /// The goals worth considering for this hand, most promising first.
    func shortlist(_ s: State, limit requested: Int = 10) -> [ChineseGoal] {
        // Australian: every hand is worth the same, so only the nearest few matter.
        let limit = game.rules == .australian ? min(requested, 6) : requested
        let scored = goals.compactMap { g in distance(g, s).map { (g, utility(g, $0)) } }
            .sorted { $0.1 > $1.1 }
        var out = Array(scored.prefix(limit).map(\.0))
        if !out.contains(where: { if case .plain = $0.kind { true } else { false } }) { out.append(goals[0]) }
        return out
    }

    func keepValue(_ f: Int, _ c: [Int]) -> Double {
        if f >= 27 {
            if c[f] >= 2 { return 1 }
            let special = f >= 31 || f == 27 + game.seatWind(seat).rawValue || f == 27 + game.prevalentWind.rawValue
            return special ? 0.3 : 0
        }
        let pos = f % 9
        var v = [0.1, 0.25, 0.4, 0.5, 0.5, 0.5, 0.4, 0.25, 0.1][pos]
        if c[f] >= 2 { v += 0.4 }
        if pos > 0 && c[f - 1] > 0 { v += 0.3 }
        if pos < 8 && c[f + 1] > 0 { v += 0.3 }
        if game.rules == .indian || game.rules == .australian {
            // The other suits count too: the same number for a crochet, a neighbour for a mixed chow.
            for suit in 0..<3 where suit != f / 9 {
                let g = suit * 9 + pos
                if c[g] > 0 { v += 0.25 }
                if pos > 0 && c[g - 1] > 0 { v += 0.15 }
                if pos < 8 && c[g + 1] > 0 { v += 0.15 }
            }
        }
        return v
    }

    /// Every distinct tile that could be discarded, best choice first.
    func rankDiscards(_ s: State, rng: inout SeededRNG) -> [(face: Int, value: Double)] {
        let candidates = shortlist(s)
        var threat = 0.0
        if level == .expert {
            if (0..<4).contains(where: { $0 != seat && game.players[$0].melds.count >= 3 }) {
                threat = 1
            } else if game.wall.count < 24 {
                threat = 0.4
            }
        }
        let far = (distance(goals[0], s) ?? 9) >= 3
        var out: [(face: Int, value: Double)] = []
        // Tiles that may not be thrown this turn (riichi, after a call), unless nothing else is left.
        let barredFaces = Set((game.turnOptions(for: seat)?.barredDiscards ?? []).map(\.index))
        let onlyBarred = (0..<34).allSatisfy { s.counts[$0] == 0 || barredFaces.contains($0) }
        for f in 0..<34 where s.counts[f] > 0 && (onlyBarred || !barredFaces.contains(f)) {
            var next = s
            next.counts[f] -= 1
            var v = value(next, goals: candidates) - keepValue(f, s.counts)
            if threat > 0 && discarded[f] == 0 { v -= threat * (far ? 4 : 1) * (f >= 27 ? 0.5 : 1) }
            // A beginner makes the odd careless discard. Under Vietnamese rules, where hands
            // are over quickly, a beginner makes more of them and an intermediate player some.
            if level == .beginner { v += Double.random(in: 0..<(game.rules == .vietnamese ? 10 : 7), using: &rng) }
            if level == .intermediate, game.rules == .vietnamese { v += Double.random(in: 0..<4, using: &rng) }
            out.append((f, v))
        }
        return out.sorted { $0.value > $1.value }
    }

    // MARK: Decisions

    func decide(_ rng: inout SeededRNG) -> Action {
        switch game.phase {
        case .turn: return turn(&rng)
        case .claims, .robKong: return .claim(claim(&rng))
        case .opening: return .setAside(asideChoice(atStart: true))
        case .voiding:
            // Give up the suit there is least of, breaking ties towards the scrappier one.
            let hand = game.players[seat].hand.map(\.face)
            let suit = Suit.allCases.min { a, b in
                let (x, y) = (hand.filter { $0.suit == a }, hand.filter { $0.suit == b })
                return (x.count, Set(x).count) < (y.count, Set(y).count)
            }
            return .voidSuit(suit ?? .characters)
        case .charleston:
            // A goulash exchange: give away the three tiles the hand would soonest throw.
            var s = state
            var faces: [Int] = []
            for _ in 0..<3 {
                guard let worst = rankDiscards(s, rng: &rng).first?.face else { break }
                faces.append(worst)
                s.counts[worst] -= 1
            }
            var ids: [Int] = []
            for f in faces {
                if let t = game.players[seat].hand.first(where: { $0.face.index == f && !ids.contains($0.id) }) { ids.append(t.id) }
            }
            // Anything will do to make up three, short of a joker.
            for t in game.players[seat].hand where ids.count < 3 && !t.face.isJoker && !ids.contains(t.id) { ids.append(t.id) }
            return .charlestonPass(ids)
        default: return .claim(.pass)
        }
    }

    func turn(_ rng: inout SeededRNG) -> Action {
        let options = game.turnOptions(for: seat) ?? TurnOptions()
        if options.canWin { return .declareWin }
        if game.rules == .vietnamese, let action = vietnameseTurn(options) { return action }
        // Nine scattered terminals and honors: call the hand off, unless there are so many
        // that thirteen orphans is in reach.
        if options.canAbort, ChineseScorer.orphans.filter({ state.counts[$0] > 0 }).count < 11 { return .abortHand }
        // Sichuan: the suit given up goes first.
        if let gone = game.voided?[seat] ?? nil, let tile = game.players[seat].hand.last(where: { $0.face.suit == gone }) {
            return .discard(tile.id)
        }
        // After riichi the hand is locked: kong if that is allowed (it turns up another dora),
        // otherwise the drawn tile goes straight back out.
        if let must = options.mustDiscard {
            if let kong = options.concealedKongs.first { return .concealedKong(kong) }
            return .discard(must)
        }
        let s = state
        let ranked = rankDiscards(s, rng: &rng)
        let bestNow = ranked.first?.value ?? -1000
        let candidates = shortlist(s)
        for face in options.concealedKongs {
            var next = s
            next.counts[face.index] = 0
            next.melds.append(ChineseMeld(.kong, face, concealed: true))
            if value(next, goals: candidates) >= bestNow - 1 { return .concealedKong(face) }
        }
        for face in options.addKongs {
            var next = s
            next.counts[face.index] -= 1
            if value(next, goals: candidates) >= bestNow - 1 { return .addKong(face) }
        }
        // Indian: take a joker back from the table when the hand is nearer for it.
        if !options.jokerExchanges.isEmpty, let far = distance(goals[0], s) {
            var best: (swap: TurnOptions.JokerExchange, distance: Int)?
            let held = game.players[seat].hand
            for x in options.jokerExchanges {
                var next = s
                for id in [x.handTileID] + x.with {
                    if let f = held.first(where: { $0.id == id })?.face.index, f < 34 { next.counts[f] -= 1 }
                }
                next.melds.append(ChineseMeld(.pung, TileFace(index: 0)))
                if let d = distance(goals[0], next), d < min(far, best?.distance ?? .max) { best = (x, d) }
            }
            if let best {
                return .recoverJoker(handTileID: best.swap.handTileID, owner: best.swap.owner, meldIndex: best.swap.meldIndex, with: best.swap.with)
            }
        }
        let hand = game.players[seat].hand
        // With nothing but jokers left to choose from, any tile that may be thrown will do.
        let spare = hand.last { !options.barredDiscards.contains($0.face) } ?? hand[hand.count - 1]
        let face = ranked.first.map { TileFace(index: $0.face) } ?? spare.face
        let tile = hand.last { $0.face == face }!
        // Riichi whenever the chosen discard leaves a ready concealed hand. A beginner
        // sometimes forgets.
        if options.riichiDiscards.contains(where: { id in hand.contains { $0.id == id && $0.face == face } }),
           level != .beginner || Bool.random(using: &rng) {
            return .riichi(tile.id)
        }
        return .discard(tile.id)
    }

    func claim(_ rng: inout SeededRNG) -> Claim {
        let options = game.claimOptions(for: seat)
        if options.contains(.win) { return .win }
        guard let tile = game.claimWindow?.tile, game.phase == .claims else { return .pass }
        // Playing to win by throwing flowers and jokers: a set with a joker in it would end that.
        if throwing { return .pass }
        let s = state
        let candidates = shortlist(s, limit: 12)
        let now = value(s, goals: candidates)
        if now >= 30 { return .pass }   // already waiting on a valid win
        let before = candidates.map { distance($0, s) }
        let margin: Double = level == .beginner ? 2 : 5
        var best: (claim: Claim, value: Double)?
        for option in options {
            guard let next = self.after(option, of: tile, s) else { continue }
            var after = -1000.0
            for (i, g) in candidates.enumerated() {
                // A beginner will happily open the hand for no points; better players will not.
                guard counts(g) || level == .beginner else { continue }
                guard let was = before[i], let d = distance(g, next), d < was else { continue }
                var u = utility(g, d)
                if g.value < 8 && !relaxed { u -= 3 }
                after = max(after, u)
            }
            if after >= now + margin && after > (best?.value ?? -1000) { best = (option, after) }
        }
        return best?.claim ?? .pass
    }

    /// The hand as it would stand once `tile` had been called for a set. Nil for a call that
    /// makes no set (a pass, or the tile that wins).
    func after(_ option: Claim, of tile: Tile, _ s: State) -> State? {
        var next = s
        let f = tile.face.index
        if game.rules == .vietnamese {
            // The tiles from the hand: real ones come out of the count, jokers out of those held.
            func take(_ ids: [Int]) -> [TileFace] {
                var reals: [TileFace] = []
                for t in game.players[seat].hand where ids.contains(t.id) {
                    if let j = t.face.limitedJoker {
                        if let i = next.wild.firstIndex(of: j) { next.wild.remove(at: i) }
                        next.jokers -= 1
                    } else if t.face.index < 34 {
                        next.counts[t.face.index] -= 1
                        reals.append(t.face)
                    }
                }
                return reals
            }
            let called: [TileFace] = f < 34 ? [tile.face] : []
            switch option {
            case .pung, .kong:
                guard f < 34 else { return nil }
                next.counts[f] -= option == .pung ? 2 : 3
                next.melds.append(ChineseMeld(option == .pung ? .pung : .kong, tile.face))
            case .expose(let ids):
                guard let face = (called + take(ids)).first else { return nil }
                next.melds.append(ChineseMeld(.pung, face))
            case .chow(let ids):
                let faces = called + take(ids)
                guard let low = faces.min(), let high = faces.max() else { return nil }
                // With a joker in it the run starts wherever leaves room for its real tiles.
                let base = low.index / 9 * 9
                next.melds.append(ChineseMeld(.chow, TileFace(index: min(low.index, max(base, min(high.index - 2, base + 6))))))
            default:
                return nil
            }
            return next
        }
        switch option {
        case .pung, .kong:
            // The player's own tiles first, then jokers for any that are missing.
            let want = option == .pung ? 2 : 3
            let own = min(want, next.counts[f])
            next.counts[f] -= own
            next.jokers -= want - own
            next.melds.append(ChineseMeld(option == .pung ? .pung : .kong, tile.face))
        case .chow(let ids):
            let used = game.players[seat].hand.filter { ids.contains($0.id) }
            // Indian: one of the two may be a joker.
            next.jokers -= used.filter(game.isWild).count
            let faces = used.filter { !game.isWild($0) }.map(\.face)
            for x in faces { next.counts[x.index] -= 1 }
            next.melds.append(ChineseMeld(.chow, min(tile.face, faces.min() ?? tile.face)))
        default:
            return nil
        }
        return next
    }

    // MARK: Vietnamese

    /// Playing for a hand won by throwing flowers and jokers, or for True No Flowers, No
    /// Leaves: nothing has been laid down, and enough flowers and jokers have come already
    /// to make three of them likely. A beginner does not try it.
    var throwing: Bool {
        guard game.rules == .vietnamese, level != .beginner, game.mayThrowSpecial(seat) else { return false }
        let thrown = game.thrownSpecial?[seat].count ?? 0
        if thrown >= 3 { return true }
        let held = game.players[seat].hand.filter { game.isWild($0) || game.isBonusTile($0.face) }.count
        let have = thrown + held
        // A flower thrown can be gone out on by anyone who is waiting, and whoever threw it
        // pays for everybody. So the first ones go early, while few hands can be ready, and
        // the play is given up if it has not got far by the middle of the hand.
        let left = game.tilesToDraw
        if thrown == 2 { return left >= 40 }
        return have >= 2 ? left >= 58 : have == 1 && level == .expert && left >= 70
    }

    /// The jokers to set aside as bonus tiles now, and a flower held back if there is one.
    /// An expert weighs each joker: one that stands for anything is worth more set aside
    /// before play than in a hand that is still far off, and one for winds or dragons is no
    /// use without two alike for it to join.
    func asideChoice(atStart: Bool) -> [Int] {
        let hand = game.players[seat].hand
        if throwing { return [] }
        var ids = hand.filter { game.isBonusTile($0.face) }.map(\.id)
        // The lower levels make less of their jokers, which is most of what makes a hand
        // quick under these rules. A beginner sets every one aside for its points and plays
        // none. An intermediate player sets aside the ones dealt, and of those drawn later
        // keeps one at a time to play with.
        let jokers = hand.filter { $0.face.limitedJoker != nil }.map(\.id)
        switch level {
        case .beginner: return ids + jokers
        case .intermediate: return ids + (atStart ? jokers : Array(jokers.dropFirst()))
        case .expert: break
        }
        let s = state
        let away = distance(goals[0], s) ?? 9
        for t in hand {
            guard let joker = t.face.limitedJoker else { continue }
            switch joker {
            case .anything, .number:
                // Worth three phán set aside before play: more than it is likely to add to a
                // hand that is still far off.
                if atStart && away >= 3 { ids.append(t.id) }
            case .wind, .dragon, .honor:
                // No use without two winds or dragons alike for it to join.
                if !(27...33).contains(where: { joker.stands(for: $0) && s.counts[$0] >= 2 }) { ids.append(t.id) }
            default:
                break
            }
        }
        return ids
    }

    /// What the turn calls for before a discard is chosen, if anything: a flower or joker to
    /// set aside or throw, or a joker to push out of a pung.
    func vietnameseTurn(_ options: TurnOptions) -> Action? {
        let hand = game.players[seat].hand
        if throwing {
            // Flowers and jokers go first, one a turn, then the winds and dragons: the hand
            // may hold none of them when it goes out.
            if let t = hand.first(where: { game.isBonusTile($0.face) }) ?? hand.first(where: game.isWild) { return .discard(t.id) }
            if let t = hand.last(where: { $0.face.isHonor }) { return .discard(t.id) }
            return nil
        }
        let aside = asideChoice(atStart: false).filter(options.setAside.contains)
        if !aside.isEmpty { return .setAside(aside) }
        if let flower = options.heldFlower { return .discard(flower) }
        if let bounce = options.bounces.first { return .bounce(handTileID: bounce.handTileID, meldIndex: bounce.meldIndex) }
        return nil
    }

    /// The patterns this hand is closest to, for the helper panel.
    func plans(limit: Int) -> [ChinesePlan] {
        var seen = Set<String>()
        var out: [ChinesePlan] = []
        // The goals of the rules being played (this is always asked of an expert, who has them all).
        for (g, d) in ranked(state) where seen.insert(g.name).inserted {
            out.append(ChinesePlan(name: g.name, tilesAway: d))
            if out.count == limit { break }
        }
        return out
    }
}
