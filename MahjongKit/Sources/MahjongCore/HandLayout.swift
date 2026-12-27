import Foundation

/// A hand a player is working towards, laid out with their own tiles: each part of it with the
/// tiles already in place and the ones still to come, and the tiles the hand has no use for.
/// It is what the closest-hands strip opens when a hand in it is pressed.
public struct HandLayout: Sendable {
    public typealias Slot = AustralianLayout.Slot
    public typealias Group = AustralianLayout.Group

    public var name: String
    /// What the hand is, in a sentence or two.
    public var text: String
    /// Tiles still needed: the number the strip shows.
    public var away: Int
    public var groups: [Group]
    /// Tiles in hand that this hand has no use for.
    public var spare: [TileFace]
    /// Wild tiles shown standing in for tiles still to come.
    public var wild = 0
    /// American: the line of the card this is.
    public var card: CardHand?

    public init(name: String, text: String, away: Int, groups: [Group], spare: [TileFace]) {
        self.name = name
        self.text = text
        self.away = away
        self.groups = groups
        self.spare = spare
    }

    /// Tiles still to come across all the parts.
    var gaps: Int { groups.reduce(0) { $0 + $1.short } }

    /// Puts wild tiles into the first gaps, one each, and returns how many found a place.
    mutating func fill(with wilds: [TileFace]) -> Int {
        var used = 0
        for face in wilds {
            guard let g = groups.firstIndex(where: { !$0.onTable && $0.short > 0 && $0.either.isEmpty }) else { break }
            if let i = groups[g].slots.firstIndex(where: { if case .held = $0 { false } else { true } }) {
                groups[g].slots[i] = .held(face)
            } else {
                groups[g].anyCount -= 1
                groups[g].slots.append(.held(face))
            }
            used += 1
        }
        return used
    }

    /// Vietnamese: puts each joker into the first gap for a tile it can stand for, and
    /// returns the jokers that found no place. The jokers that stand for least go first.
    mutating func fillLimited(with wilds: [TileFace]) -> [TileFace] {
        var left: [TileFace] = []
        for face in wilds.sorted(by: { ($0.limitedJoker?.reach ?? 99) < ($1.limitedJoker?.reach ?? 99) }) {
            guard let joker = face.limitedJoker else { left.append(face); continue }
            var placed = false
            for g in groups.indices where !groups[g].onTable && groups[g].short > 0 && groups[g].either.isEmpty && !placed {
                let fits = groups[g].slots.firstIndex { slot in
                    switch slot {
                    case .missing(let f): joker.stands(for: f.index)
                    case .blank: true
                    default: false
                    }
                }
                if let i = fits {
                    groups[g].slots[i] = .held(face)
                    placed = true
                }
            }
            if !placed { left.append(face) }
        }
        return left
    }
}

extension AustralianHand.Exposure {
    /// What may be taken from the discards on the way to the hand, as a sentence.
    public var note: String {
        switch self {
        case .concealed: "Concealed: every tile comes from the wall, though the last may be a discard."
        case .pungs: "Pungs and kongs may be claimed."
        case .basic: "Pungs, kongs and one chow may be claimed."
        case .open: "Any set may be claimed."
        }
    }
}

// MARK: - The classic games

extension ChineseBrain {
    /// The goals within reach, best first, with the number of tiles each is away. The order is
    /// fixed (no two entries compare equal), so the strip and the laid-out hand agree on which
    /// of several hands of one name is meant.
    func ranked(_ s: State) -> [(goal: ChineseGoal, away: Int)] {
        goals.enumerated().compactMap { i, g in distance(g, s).map { (i, g, $0) } }
            .sorted { a, b in
                let (x, y) = (utility(a.1, a.2), utility(b.1, b.2))
                return x != y ? x > y : a.0 < b.0
            }
            .map { ($0.1, shown($0.1, s) ?? $0.2) }
    }

    /// The number shown for a goal. The count the computer players use takes it that every set
    /// still to be started has a tile to start from, which is not so when a hand allows only
    /// some tiles (one suit, say) and few of them are held. The number shown is the true one:
    /// at least the tiles the hand is short of in all.
    func shown(_ goal: ChineseGoal, _ s: State) -> Int? {
        guard let d = distance(goal, s) else { return nil }
        guard game.rules != .indian else { return d }
        // Vietnamese: a joker counts only where it can stand, so the number is read off the
        // hand as it is laid out.
        if game.rules == .vietnamese, !s.wild.isEmpty, s.counts == state.counts, let laid = layout(goal, s) { return laid.away }
        let mask: [Bool]?
        switch goal.kind {
        case .plain: mask = nil
        case .filter(let m, _): mask = m
        default: return d
        }
        guard let natural = naturalDistance(goal, s) else { return nil }
        let usable = (0..<34).reduce(0) { $0 + (mask?[$1] ?? true ? s.counts[$1] : 0) }
        let need = game.rules.setsInHand - s.melds.count
        return max(0, max(natural, 3 * need + 2 - usable) - s.jokers)
    }

    /// The hand of this name that the strip shows, laid out with the player's tiles. Nil if no
    /// hand of the name is within reach (the sets on the table rule it out).
    func layout(named name: String) -> HandLayout? {
        let s = state
        guard let goal = ranked(s).first(where: { $0.goal.name == name })?.goal else { return nil }
        return layout(goal, s)
    }

    func layout(_ goal: ChineseGoal, _ s: State) -> HandLayout? {
        guard distance(goal, s) != nil else { return nil }
        let player = game.players[seat]
        let wilds = player.hand.filter(game.isWild).map(\.face)
        var groups: [HandLayout.Group] = player.melds.map { meld in
            HandLayout.Group(word: meld.kind.rawValue, onTable: true, slots: meld.tiles.map { .held($0.face) })
        }
        // The tiles the reading may use, taken away as they are placed.
        var c = s.counts
        var wildsUsed = 0
        let need = game.rules.setsInHand - s.melds.count
        // Vietnamese: the jokers left without a place, once that is known.
        var jokersLeft: [TileFace]?

        if game.rules == .vietnamese, case .plain = goal.kind, !wilds.isEmpty, let exact = vietnameseGroups(&c, wilds: wilds, need: need) {
            groups += exact.groups
            jokersLeft = exact.left
        } else if game.rules == .indian {
            let made = indianGroups(&c, need: need, wilds: wilds)
            groups += made.groups
            wildsUsed = made.wildsUsed
        } else {
            switch goal.kind {
            case .plain:
                groups += standardGroups(&c, need: need, pungsOnly: false, maxRuns: runsLeft(s), allowed: nil)
            case .filter(let mask, let pungsOnly):
                var usable = c
                for i in 0..<34 where !mask[i] { usable[i] = 0 }
                let before = usable
                groups += standardGroups(&usable, need: need, pungsOnly: pungsOnly, maxRuns: runsLeft(s), allowed: mask)
                for i in 0..<34 { c[i] -= before[i] - usable[i] }
            case .template(let sets, let free):
                var required = sets
                var freeLeft = free
                for m in s.melds {
                    if let i = required.firstIndex(where: { $0.chow == (m.kind == .chow) && $0.face == m.face.index }) {
                        required.remove(at: i)
                    } else {
                        freeLeft -= 1
                    }
                }
                for set in required {
                    let slots: [HandLayout.Slot] = set.tiles.map { t in
                        if c[t] > 0 { c[t] -= 1; return .held(TileFace(index: t)) }
                        return .missing(TileFace(index: t))
                    }
                    groups.append(HandLayout.Group(word: set.chow == true ? "chow" : set.chow == false ? "pung" : "knitted tiles", slots: slots))
                }
                groups += standardGroups(&c, need: max(0, freeLeft), pungsOnly: false, maxRuns: runsLeft(s), allowed: nil)
            case .sevenPairs:
                var pairs = 0
                for i in 0..<34 where c[i] >= 2 && pairs < 7 {
                    c[i] -= 2; pairs += 1
                    groups.append(HandLayout.Group(word: "pair", slots: [.held(TileFace(index: i)), .held(TileFace(index: i))]))
                }
                // A pair needs a tile of a kind not already paired: that is how the count is made.
                // Any single will do, so where there are more than are wanted, the ones kept
                // are those with the most copies still to be seen.
                var singles = (0..<34).filter { s.counts[$0] == 1 }.sorted(by: livelier)
                while pairs < 7 {
                    if let i = singles.first {
                        singles.removeFirst(); c[i] -= 1
                        groups.append(HandLayout.Group(word: "pair", slots: [.held(TileFace(index: i)), .missing(TileFace(index: i))]))
                    } else {
                        groups.append(HandLayout.Group(word: "pair", slots: [.blank, .blank]))
                    }
                    pairs += 1
                }
            case .thirteenOrphans:
                let slots: [HandLayout.Slot] = ChineseScorer.orphans.map { t in
                    if c[t] > 0 { c[t] -= 1; return .held(TileFace(index: t)) }
                    return .missing(TileFace(index: t))
                }
                groups.append(HandLayout.Group(word: "one of each", slots: slots))
                if let second = ChineseScorer.orphans.first(where: { c[$0] > 0 }) {
                    c[second] -= 1
                    groups.append(HandLayout.Group(word: "a second of one", slots: [.held(TileFace(index: second))]))
                } else {
                    groups.append(HandLayout.Group(word: "a second of any one", slots: [.blank]))
                }
            case .honorsAndKnitted(let mask):
                var slots: [HandLayout.Slot] = []
                var others: [TileFace] = []
                for i in 0..<34 where mask[i] {
                    if c[i] > 0 { c[i] -= 1; slots.append(.held(TileFace(index: i))) } else { others.append(TileFace(index: i)) }
                }
                let short = 14 - slots.count
                var group = HandLayout.Group(word: "fourteen different tiles", slots: slots)
                if short > 0 && others.count <= 7 {
                    group.anyCount = short
                    group.anyOf = others
                } else if short > 0 {
                    group.slots += Array(repeating: .blank, count: short)
                }
                groups.append(group)
            case .sheet:
                return nil
            }
        }

        var layout = HandLayout(name: goal.name, text: text(goal, s), away: 0, groups: groups, spare: [])
        // A wild tile is one tile fewer to find, whichever it is.
        var spareWilds: [TileFace]
        if game.rules == .vietnamese {
            // Each of these jokers stands for one kind of tile, and fills only a gap for one.
            spareWilds = jokersLeft ?? layout.fillLimited(with: wilds)
            wildsUsed = wilds.count - spareWilds.count
        } else {
            if game.rules != .indian { wildsUsed = layout.fill(with: wilds) }
            spareWilds = Array(wilds.dropFirst(wildsUsed))
        }
        layout.wild = wildsUsed
        layout.away = layout.gaps
        // Everything in the hand that has not been given a place, a flower held back included.
        var left = player.hand.filter { !game.isWild($0) }.map(\.face).counts34
        for i in 0..<34 { left[i] -= s.counts[i] - c[i] }
        layout.spare = (0..<34).flatMap { Array(repeating: TileFace(index: $0), count: max(0, left[$0])) } + spareWilds
            + player.hand.filter { !game.isWild($0) && $0.face.index >= 34 }.map(\.face)
        return layout
    }

    /// Vietnamese: the plain hand laid out exactly when it is complete or one tile away, with
    /// every joker in the place of the tile it stands for. Nil when the hand is further off.
    private func vietnameseGroups(_ c: inout [Int], wilds: [TileFace], need: Int) -> (groups: [HandLayout.Group], left: [TileFace])? {
        let jokers = wilds.compactMap(\.limitedJoker)
        let tiles = c.reduce(0, +) + jokers.count
        var reading: VietnameseScorer.Reading?
        var awaited: Int?
        if tiles == need * 3 + 2 {
            reading = VietnameseScorer.readings(c, wild: jokers, need: need, limit: 1).first
        } else if tiles == need * 3 + 1 {
            // Of the tiles that would finish it, the one with most copies still to come.
            for w in VietnameseScorer.waits(c, melds: 4 - need, wild: jokers).sorted(by: livelier) {
                var with = c
                with[w] += 1
                if let r = VietnameseScorer.readings(with, wild: jokers, need: need, limit: 1).first {
                    reading = r
                    awaited = w
                    break
                }
            }
        }
        guard let reading else { return nil }
        var pool = jokers.sorted { $0.reach < $1.reach }
        var stillAwaited = awaited
        func slot(_ f: Int) -> HandLayout.Slot {
            if c[f] > 0 {
                c[f] -= 1
                return .held(TileFace(index: f))
            }
            if f == stillAwaited {
                stillAwaited = nil
                return .missing(TileFace(index: f))
            }
            if let i = pool.firstIndex(where: { $0.stands(for: f) }) { return .held(.joker(pool.remove(at: i))) }
            return .missing(TileFace(index: f))
        }
        var groups: [HandLayout.Group] = reading.sets.map { part in
            let faces = part.run ? [part.face, part.face + 1, part.face + 2] : [part.face, part.face, part.face]
            return HandLayout.Group(word: part.run ? "chow" : "pung", slots: faces.map(slot))
        }
        groups.append(HandLayout.Group(word: "pair", slots: [slot(reading.pair), slot(reading.pair)]))
        return (groups, pool.map { TileFace.joker($0) })
    }

    /// Of two tiles that would serve a hand equally, the one to keep: the one with more copies
    /// the player has not yet seen, and of two alike in that, the lower.
    func livelier(_ a: Int, _ b: Int) -> Bool {
        unseen[a] != unseen[b] ? unseen[a] > unseen[b] : a < b
    }

    /// The parts of `need` sets and a pair made from `c`, nearest first: whole sets, sets with
    /// a tile to come, sets still to be started, and the pair. Tiles used are taken out of `c`.
    private func standardGroups(_ c: inout [Int], need: Int, pungsOnly: Bool, maxRuns: Int, allowed: [Bool]?) -> [HandLayout.Group] {
        func face(_ i: Int) -> TileFace { TileFace(index: i) }
        func ok(_ i: Int) -> Bool { allowed?[i] ?? true }
        let reading = Shanten.reading(c, need: need, pungsOnly: pungsOnly, maxRuns: maxRuns)
        var groups: [HandLayout.Group] = []
        var runs = 0
        for set in reading.sets {
            for t in set { c[t] -= 1 }
            let chow = set[0] != set[1]
            if chow { runs += 1 }
            groups.append(HandLayout.Group(word: chow ? "chow" : "pung", slots: set.map { .held(face($0)) }))
        }
        for part in reading.partials {
            for t in part { c[t] -= 1 }
            let (a, b) = (part[0], part[1])
            if a == b {
                groups.append(HandLayout.Group(word: "pung", slots: [.held(face(a)), .held(face(a)), .missing(face(a))]))
                continue
            }
            runs += 1
            if b == a + 2 {
                groups.append(HandLayout.Group(word: "chow", slots: [.held(face(a)), .missing(face(a + 1)), .held(face(b))]))
                continue
            }
            // Two in a row: the tile below or the tile above finishes it.
            let below = a % 9 >= 1 && ok(a - 1) ? a - 1 : nil
            let above = b % 9 <= 7 && ok(b + 1) ? b + 1 : nil
            let slots: [HandLayout.Slot]
            switch (below, above) {
            case (let x?, let y?): slots = [.held(face(a)), .held(face(b)), .oneOf([face(x), face(y)])]
            case (let x?, nil): slots = [.missing(face(x)), .held(face(a)), .held(face(b))]
            case (nil, let y?): slots = [.held(face(a)), .held(face(b)), .missing(face(y))]
            case (nil, nil): slots = [.held(face(a)), .held(face(b)), .blank]
            }
            groups.append(HandLayout.Group(word: "chow", slots: slots))
        }
        if let pair = reading.pair { c[pair] -= 2 }
        // Sets not yet started: each grows from a tile that is in none of the parts above.
        func seed() -> Int? {
            guard let i = (0..<34).first(where: { c[$0] > 0 }) else { return nil }
            c[i] -= 1
            return i
        }
        let pungs = pungsOnly || runs >= maxRuns
        for _ in 0..<max(0, need - reading.sets.count - reading.partials.count) {
            if let i = seed() {
                // Winds and dragons make only pungs.
                let more: HandLayout.Slot = pungs || i >= 27 ? .missing(face(i)) : .blank
                groups.append(HandLayout.Group(word: pungs || i >= 27 ? "pung" : "set", slots: [.held(face(i)), more, more]))
            } else {
                groups.append(HandLayout.Group(word: pungs ? "pung" : "set", slots: [.blank, .blank, .blank]))
            }
        }
        if let pair = reading.pair {
            groups.append(HandLayout.Group(word: "pair", slots: [.held(face(pair)), .held(face(pair))]))
        } else if let i = (0..<34).filter({ c[$0] > 0 }).min(by: livelier) {
            // Any tile left over can grow into the pair: the one with most copies still unseen.
            c[i] -= 1
            groups.append(HandLayout.Group(word: "pair", slots: [.held(face(i)), .missing(face(i))]))
        } else {
            groups.append(HandLayout.Group(word: "pair", slots: [.blank, .blank]))
        }
        return groups
    }

    /// Indian: sets may run across the suits, and a joker finishes two thirds of a set.
    private func indianGroups(_ c: inout [Int], need: Int, wilds: [TileFace]) -> (groups: [HandLayout.Group], wildsUsed: Int) {
        func face(_ i: Int) -> TileFace { TileFace(index: i) }
        func word(_ tiles: [Int]) -> String { IndianScorer.kind(of: tiles)?.name.lowercased() ?? "set" }
        // By number first, so a chow mixed between the suits reads as the run it is.
        func inOrder(_ tiles: [Int]) -> [Int] { tiles.sorted { ($0 < 27 ? $0 % 9 : 9, $0) < ($1 < 27 ? $1 % 9 : 9, $1) } }
        let steps = IndianScorer.nearest(c, need: need, jokers: wilds.count, record: true).steps
        let wholes = steps.filter { $0.kind == .whole }.map(\.tiles)
        let parts = Array(steps.filter { $0.kind == .part }.map(\.tiles).prefix(max(0, need - wholes.count)))
        func knit(_ t: [Int]) -> Bool { t.count >= 2 && t[0] != t[1] && t[0] % 9 == t[1] % 9 && t[0] < 27 && t[1] < 27 && Set(t.map { $0 / 9 }).count == t.count }
        let crochets = (wholes + parts).filter(knit).count
        var pair = steps.first { $0.kind == .pair }?.tiles
        // A knit pair is the pair only beside a crochet.
        if let p = pair, p[0] != p[1], crochets == 0 { pair = nil }
        var groups: [HandLayout.Group] = []
        for set in wholes {
            for t in set { c[t] -= 1 }
            groups.append(HandLayout.Group(word: word(set), slots: inOrder(set).map { .held(face($0)) }))
        }
        let filled = min(wilds.count, parts.count)
        for (n, part) in parts.enumerated() {
            for t in part { c[t] -= 1 }
            // Every tile that would make these two a set.
            let finishes = (0..<34).filter { IndianScorer.kind(of: part + [$0]) != nil }
            let kinds = Set(finishes.compactMap { IndianScorer.kind(of: part + [$0]) })
            var slots: [HandLayout.Slot] = inOrder(part).map { .held(face($0)) }
            if n < filled {
                slots.append(.held(wilds[n]))
            } else if finishes.count == 1 {
                slots.append(.missing(face(finishes[0])))
            } else if (2...7).contains(finishes.count) {
                slots.append(.oneOf(finishes.map(face)))
            } else {
                slots.append(.blank)
            }
            groups.append(HandLayout.Group(word: kinds.count == 1 ? kinds.first!.name.lowercased() : "set", slots: slots))
        }
        if let p = pair { for t in p { c[t] -= 1 } }
        func seed() -> Int? {
            guard let i = (0..<34).first(where: { c[$0] > 0 }) else { return nil }
            c[i] -= 1
            return i
        }
        for _ in 0..<max(0, need - wholes.count - parts.count) {
            if let i = seed() {
                let more: HandLayout.Slot = i >= 27 ? .missing(face(i)) : .blank
                groups.append(HandLayout.Group(word: i >= 27 ? "pung" : "set", slots: [.held(face(i)), more, more]))
            } else {
                groups.append(HandLayout.Group(word: "set", slots: [.blank, .blank, .blank]))
            }
        }
        if let p = pair {
            groups.append(HandLayout.Group(word: p[0] == p[1] ? "pair" : "knit pair", slots: inOrder(p).map { .held(face($0)) }))
        } else if let i = (0..<34).filter({ c[$0] > 0 }).min(by: livelier) {
            c[i] -= 1
            groups.append(HandLayout.Group(word: "pair", slots: [.held(face(i)), .missing(face(i))]))
        } else {
            groups.append(HandLayout.Group(word: "pair", slots: [.blank, .blank]))
        }
        return (groups, filled)
    }

    // MARK: Words

    /// What the hand is, in a sentence or two.
    func text(_ goal: ChineseGoal, _ s: State) -> String {
        let count = ["No", "One", "Two", "Three", "Four", "Five"][min(5, game.rules.setsInHand)]
        let shape = "\(count) sets and a pair"
        let jokers = s.jokers > 0 ? " A joker is shown in the place of a tile still to come." : ""
        if game.rules == .indian {
            return shape + ". A set is a pung, a chow, a mixed chow (three in a row, one from each suit) or a crochet (the same number in each suit). A flower is a joker: it finishes two tiles that are two thirds of a set, and is no use to the pair."
        }
        switch goal.kind {
        case .plain:
            let chows = game.rules == .british ? " Only one of the sets may be a chow." : ""
            let closed = goal.closedOnly ? " Nothing may be called, so that riichi can be declared." : ""
            return shape + ": a set is a pung (three alike) or a chow (three in a row in one suit)." + chows + closed + jokers
        case .template(let sets, let free):
            let n = sets.count
            let fixed = n == 1 ? "The set shown first is what makes this hand" : "The \(n) sets shown first are what make this hand"
            let rest = free == 0 ? "; the pair can be anything." : free == 1 ? "; the other set and the pair can be anything." : "; the other sets and the pair can be anything."
            return fixed + rest + jokers
        case .filter(let mask, let pungsOnly):
            let sets = pungsOnly ? "\(shape), every set a pung or kong" : shape
            let only = Self.describe(mask).map { ", using only \($0)" } ?? ""
            return sets + only + "." + jokers
        case .sevenPairs:
            return "Seven pairs, with nothing on the table." + jokers
        case .thirteenOrphans:
            return "One of each one, nine, wind and dragon, and a second of any one of them. Nothing may be on the table." + jokers
        case .honorsAndKnitted:
            return "Fourteen different tiles from the winds, the dragons and one knitted set: 1-4-7 in one suit, 2-5-8 in another and 3-6-9 in the third." + jokers
        case .sheet:
            return ""
        }
    }

    /// The tiles a hand allows, in words, or nil if it allows them all.
    static func describe(_ mask: [Bool]) -> String? {
        if mask.allSatisfy({ $0 }) { return nil }
        let suitNames = ["Characters", "Dots", "Bamboo"]
        let honours = (27..<34).allSatisfy { mask[$0] }
        let noHonours = (27..<34).allSatisfy { !mask[$0] }
        let whole = (0..<3).filter { s in (0..<9).allSatisfy { mask[s * 9 + $0] } }
        let none = (0..<3).filter { s in (0..<9).allSatisfy { !mask[s * 9 + $0] } }
        if whole.count == 3 && noHonours { return "the three suits (no winds or dragons)" }
        if whole.count == 1 && none.count == 2 { return suitNames[whole[0]] + (honours ? ", winds and dragons" : "") }
        if none.count == 3 && honours { return "winds and dragons" }
        // The same numbers in every suit.
        let ranks = (0..<9).filter { mask[$0] }
        guard (0..<27).allSatisfy({ mask[$0] == mask[$0 % 9] }), let low = ranks.first, let high = ranks.last else { return nil }
        let numbers: String
        if ranks == [0, 8] {
            numbers = "ones and nines"
        } else if ranks.count == high - low + 1 {
            numbers = "the numbers \(low + 1) to \(high + 1)"
        } else {
            return nil
        }
        return numbers + (honours ? ", winds and dragons" : "")
    }
}

// MARK: - The American card

extension CardVariant {
    /// This reading of a card hand laid out with a player's tiles: the groups in the order the
    /// card writes them. Natural tiles go to the singles and pairs first, which a joker can
    /// never fill, and jokers to the larger groups.
    func layout(hand: [TileFace], melds: [Meld]) -> (groups: [HandLayout.Group], spare: [TileFace], jokersUsed: Int)? {
        var natural: [Int: [TileFace]] = [:]
        var jokers: [TileFace] = []
        for f in hand.sorted() {
            if let i = AmericanCard.americanIndex(f) { natural[i, default: []].append(f) } else { jokers.append(f) }
        }
        func wanted(_ index: Int) -> TileFace { index == 34 ? TileFace(index: TileFace.flowerIndex) : TileFace(index: index) }
        func word(_ n: Int) -> String { n == 2 ? "pair" : n >= 3 ? Meld.Kind.ofSize(n).rawValue : "" }
        var slots = [[HandLayout.Slot]?](repeating: nil, count: groups.count)
        var onTable = [Bool](repeating: false, count: groups.count)
        // Sets on the table take the groups they match.
        for meld in melds {
            guard let index = AmericanCard.americanIndex(meld.face),
                  let g = groups.indices.first(where: { slots[$0] == nil && groups[$0].count >= 3 && groups[$0].face == index && groups[$0].count == meld.tiles.count })
            else { return nil }
            slots[g] = meld.tiles.map { .held($0.face) }
            onTable[g] = true
        }
        func place(_ g: Int) {
            let group = groups[g]
            var held: [HandLayout.Slot] = []
            while held.count < group.count, let f = natural[group.face]?.first {
                natural[group.face]?.removeFirst()
                held.append(.held(f))
            }
            slots[g] = held + Array(repeating: .missing(wanted(group.face)), count: group.count - held.count)
        }
        for g in groups.indices where slots[g] == nil && groups[g].count < 3 { place(g) }
        for g in groups.indices where slots[g] == nil { place(g) }
        var used = 0
        for g in groups.indices where groups[g].count >= 3 && !onTable[g] {
            for i in slots[g]!.indices where used < jokers.count {
                if case .missing = slots[g]![i] {
                    slots[g]![i] = .held(jokers[used])
                    used += 1
                }
            }
        }
        let made = groups.indices.map { HandLayout.Group(word: word(groups[$0].count), onTable: onTable[$0], slots: slots[$0] ?? []) }
        let spare = natural.keys.sorted().flatMap { natural[$0] ?? [] } + jokers.dropFirst(used)
        return (made, spare, used)
    }
}

// MARK: - Asking a game

extension Game {
    /// A hand named in the closest-hands strip, laid out with `seat`'s tiles. Nil when the hand
    /// is out of reach: the sets on the table rule it out.
    public func handLayout(named name: String, for seat: Seat) -> HandLayout? {
        guard rules.isClassic else { return nil }
        // Australian: a hand on the sheet. (With every hand crossed off, the strip names a plain
        // complete hand, which is laid out as in the other games.)
        if let hand = (rules == .australian ? sheet : addedHands).first(where: { $0.name == name }) {
            guard let made = australianLayout(hand, for: seat) else { return nil }
            return HandLayout(name: hand.name, text: hand.text + " " + hand.exposure.note, away: made.away, groups: made.groups, spare: made.spare)
        }
        return ChineseBrain(level: .expert, game: self, seat: seat).layout(named: name)
    }

    /// American: a line of the card laid out with `seat`'s tiles, in the reading nearest to them.
    public func cardLayout(_ handID: Int, for seat: Seat) -> HandLayout? {
        let card = self.card
        guard rules == .american, card.hands.indices.contains(handID), !card.off.contains(handID) else { return nil }
        let faces = players[seat].hand.map(\.face)
        let tally = AmericanCard.tally(faces)
        let shown = exposures(of: seat)
        let line = card.hand(handID)
        if line.concealed && !shown.isEmpty { return nil }
        var best: (variant: CardVariant, away: Int)?
        for v in card.variants where v.handID == handID {
            guard let d = v.distance(counts: tally.counts, jokers: tally.jokers, exposures: shown) else { continue }
            if let cur = best, cur.away <= d { continue }
            best = (v, d)
        }
        guard let best, let made = best.variant.layout(hand: faces, melds: players[seat].melds) else { return nil }
        var text = line.note
        if !text.isEmpty && !text.hasSuffix(".") { text += "." }
        text += line.concealed ? " Concealed: nothing may be called until the tile that wins." : ""
        text += " \(line.value) points. Jokers can stand in for tiles in a pung or larger, never in a pair or a single."
        var layout = HandLayout(name: line.category, text: text.trimmingCharacters(in: .whitespaces), away: 0, groups: made.groups, spare: made.spare)
        layout.wild = made.jokersUsed
        layout.card = line
        layout.away = layout.gaps
        return layout
    }
}
