import Foundation

/// One line of an American mahjong card.
///
/// Pattern notation: groups separated by spaces. A group is a run of tile symbols followed by an
/// optional suit letter. Symbols: `1`–`9` numbers, `0` white dragon used as zero, `F` flower,
/// `N E W S` winds, `D` dragon (it takes the suit letter: characters = red, bamboo = green,
/// dots = white). Suit letters `a b c` stand for three *different* suits; `x y z` stand for any suit.
/// A group of identical symbols is a pair, pung, kong or quint; mixed symbols are single tiles.
public struct CardHand: Codable, Sendable, Identifiable, Hashable {
    public var id: Int
    public var category: String
    public var pattern: String
    /// The numbers may all slide up together (any run, any like number).
    public var shift: Bool
    /// The hand must be kept concealed until mahjong.
    public var concealed: Bool
    public var value: Int
    public var note: String
    /// An added hand's own name. The lines of the card the game comes with have none.
    public var name: String?

    /// What to call the line: its name if it has one, or the part of the card it is in.
    public var title: String { name ?? category }

    public struct Segment: Hashable, Sendable {
        public var text: String
        /// 0, 1, 2 for the three suit colours, 3 for "any suit", nil for flowers, winds and zeros.
        public var color: Int?
    }

    public var segments: [Segment] {
        pattern.split(separator: " ").map { token in
            var body = String(token)
            var color: Int?
            if let last = body.last, let i = "abcxyz".firstIndex(of: last) {
                body.removeLast()
                color = min("abcxyz".distance(from: "abcxyz".startIndex, to: i), 3)
            }
            return Segment(text: body, color: color)
        }
    }
}

public struct CardDefinition: Codable, Sendable {
    public var name: String
    public var hands: [CardHand]
    /// Hands in this category never earn the jokerless bonus (they cannot use jokers anyway).
    public var pairsCategory: String
}

public struct CardGroup: Hashable, Sendable, Codable {
    /// American face index: 0–33 as usual, 34 for any flower.
    public var face: Int
    public var count: Int
    public init(face: Int, count: Int) {
        self.face = face
        self.count = count
    }
}

/// A card hand with its suits and numbers fixed: fourteen specific tiles.
public struct CardVariant: Sendable {
    public var handID: Int
    public var groups: [CardGroup]
    /// Per face: tiles needed in singles/pairs (no jokers allowed) and in groups of three or more.
    public var needs: [(face: Int, small: Int, big: Int)]
    var bigGroups: [CardGroup: Int]

    init(handID: Int, groups: [CardGroup]) {
        self.handID = handID
        self.groups = groups
        var small = [Int: Int](), big = [Int: Int]()
        var bigGroups = [CardGroup: Int]()
        for g in groups {
            if g.count >= 3 {
                big[g.face, default: 0] += g.count
                bigGroups[g, default: 0] += 1
            } else {
                small[g.face, default: 0] += g.count
            }
        }
        self.bigGroups = bigGroups
        self.needs = Set(small.keys).union(big.keys).sorted().map { ($0, small[$0] ?? 0, big[$0] ?? 0) }
    }

    /// Tiles still missing from singles/pairs (`small`, naturals only) and from larger groups
    /// (`big`, jokers allowed), or nil if the exposures rule this variant out.
    /// `counts` has 35 entries (natural tiles by American face index). When `unseen` is given,
    /// the variant is also ruled out if the tiles it needs can no longer be drawn.
    public func missing(counts: [Int], exposures: [CardGroup], unseen: [Int]? = nil,
                        jokersAvailable: Int = 8) -> (small: Int, big: Int)? {
        if !exposures.isEmpty {
            var taken: [CardGroup: Int] = [:]
            for e in exposures {
                let used = (taken[e] ?? 0) + 1
                guard used <= (bigGroups[e] ?? 0) else { return nil }
                taken[e] = used
            }
        }
        var missingSmall = 0, missingBig = 0, jokersForced = 0
        for n in needs {
            var have = counts[n.face]
            let s = min(have, n.small)
            let smallShort = n.small - s
            missingSmall += smallShort
            have -= s
            var bigNeed = n.big
            if !exposures.isEmpty { for e in exposures where e.face == n.face { bigNeed -= e.count } }
            let bigShort = max(0, bigNeed - have)
            missingBig += bigShort
            if let unseen {
                if smallShort > unseen[n.face] { return nil }
                jokersForced += max(0, bigShort - (unseen[n.face] - smallShort))
            }
        }
        if jokersForced > jokersAvailable { return nil }
        return (missingSmall, missingBig)
    }

    /// How many more tiles are needed to complete this variant, or nil if the exposures rule it out.
    public func distance(counts: [Int], jokers: Int, exposures: [CardGroup]) -> Int? {
        guard let m = missing(counts: counts, exposures: exposures) else { return nil }
        return m.small + max(0, m.big - jokers)
    }

    /// How many natural copies of `face` the unfinished part of this variant can use.
    public func uses(face: Int, exposures: [CardGroup]) -> Int {
        guard let n = needs.first(where: { $0.face == face }) else { return 0 }
        return n.small + n.big - exposures.filter { $0.face == face }.reduce(0) { $0 + $1.count }
    }
}

public final class AmericanCard: Sendable {
    public let definition: CardDefinition
    public let variants: [CardVariant]
    public var hands: [CardHand] { definition.hands }
    /// Lines that are on the card but not in play: left out of the game, or the same tiles as
    /// an added hand above them.
    public let off: Set<Int>
    /// Hands of the chosen sets that are not in play, with the reason.
    public let leftOut: [(name: String, set: String, why: String)]
    /// How many lines the game's own card has; the added hands are numbered after them.
    public let ownCount: Int
    /// The lines out of play because they are worth less than a hand needs to go out.
    public let underMinimum: Set<Int>

    /// The lines in play, in the order of the card.
    public var listed: [CardHand] { definition.hands.filter { !off.contains($0.id) } }

    public init(definition: CardDefinition) {
        self.definition = definition
        self.variants = definition.hands.flatMap { AmericanCard.expand($0) }
        self.off = []
        self.leftOut = []
        self.ownCount = definition.hands.count
        self.underMinimum = []
    }

    init(definition: CardDefinition, variants: [CardVariant], off: Set<Int>, leftOut: [(name: String, set: String, why: String)], ownCount: Int,
         underMinimum: Set<Int> = []) {
        self.definition = definition
        self.variants = variants
        self.off = off
        self.leftOut = leftOut
        self.ownCount = ownCount
        self.underMinimum = underMinimum
    }

    /// Whether a reading has a group of three or more, which is where jokers may go. A hand
    /// of singles and pairs cannot hold one, so it earns nothing extra for having none.
    public func takesJokers(_ match: Match) -> Bool {
        match.hand.id < ownCount ? match.hand.category != definition.pairsCategory : match.variant.groups.contains { $0.count >= 3 }
    }

    public static let standard = AmericanCard(definition: .standard)

    /// The card as it is played where a hand must be worth `minimum` to go out: the lines
    /// worth less are on it but not in play.
    public func played(atLeast minimum: Int) -> AmericanCard {
        let short = Set(definition.hands.filter { $0.value < minimum && !off.contains($0.id) }.map(\.id))
        guard !short.isEmpty else { return self }
        return AmericanCard(definition: definition, variants: variants.filter { !short.contains($0.handID) }, off: off.union(short),
                            leftOut: leftOut, ownCount: ownCount, underMinimum: underMinimum.union(short))
    }

    public func hand(_ id: Int) -> CardHand { definition.hands[id] }

    public static func americanIndex(_ face: TileFace) -> Int? {
        if face.isJoker { return nil }
        return face.isFlower ? 34 : face.index
    }

    /// Natural-tile counts (35 entries) and the number of jokers in a set of tiles.
    public static func tally(_ faces: [TileFace]) -> (counts: [Int], jokers: Int) {
        var counts = [Int](repeating: 0, count: 35)
        var jokers = 0
        for f in faces {
            if let i = americanIndex(f) { counts[i] += 1 } else { jokers += 1 }
        }
        return (counts, jokers)
    }

    static let dragonForSuit = [31, 33, 32]

    static func expand(_ hand: CardHand) -> [CardVariant] {
        struct Token { var symbols: [Character]; var suitVar: Character? }
        let tokens: [Token] = hand.pattern.split(separator: " ").map { t in
            var body = Array(t)
            var v: Character?
            if let last = body.last, "abcxyz".contains(last) { v = last; body.removeLast() }
            return Token(symbols: body, suitVar: v)
        }
        let digits = tokens.flatMap(\.symbols).compactMap(\.wholeNumberValue).filter { $0 > 0 }
        let shifts = hand.shift ? Array(0...(9 - (digits.max() ?? 9))) : [0]
        let fixedVars = ["a", "b", "c"].map(Character.init).filter { v in tokens.contains { $0.suitVar == v } }
        let freeVars = ["x", "y", "z"].map(Character.init).filter { v in tokens.contains { $0.suitVar == v } }

        var assignments: [[Character: Int]] = [[:]]
        let perms = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        if !fixedVars.isEmpty {
            var seen = Set<[Int]>()
            assignments = []
            for p in perms {
                let key = Array(p.prefix(fixedVars.count))
                guard seen.insert(key).inserted else { continue }
                assignments.append(Dictionary(uniqueKeysWithValues: zip(fixedVars, key)))
            }
        }
        for v in freeVars {
            assignments = assignments.flatMap { a in (0..<3).map { s in a.merging([v: s]) { $1 } } }
        }

        var out: [CardVariant] = []
        var seenVariants = Set<[CardGroup]>()
        for shift in shifts {
            for a in assignments {
                var groups: [CardGroup] = []
                for t in tokens {
                    let suit = t.suitVar.flatMap { a[$0] } ?? 0
                    let faces: [Int] = t.symbols.map { ch in
                        switch ch {
                        case "F": return 34
                        case "E": return 27
                        case "S": return 28
                        case "W": return 29
                        case "N": return 30
                        case "D": return dragonForSuit[suit]
                        case "0": return 33
                        default: return suit * 9 + ch.wholeNumberValue! + shift - 1
                        }
                    }
                    if Set(faces).count == 1 {
                        groups.append(CardGroup(face: faces[0], count: faces.count))
                    } else {
                        groups += faces.map { CardGroup(face: $0, count: 1) }
                    }
                }
                let key = groups.sorted { ($0.face, $0.count) < ($1.face, $1.count) }
                if seenVariants.insert(key).inserted { out.append(CardVariant(handID: hand.id, groups: groups)) }
            }
        }
        return out
    }

    public struct Match: Sendable {
        public var hand: CardHand
        public var variant: CardVariant
    }

    /// The most valuable card hand these tiles complete exactly, if any.
    public func winningHand(counts: [Int], jokers: Int, exposures: [CardGroup]) -> Match? {
        let held = counts.reduce(0, +) + jokers + exposures.reduce(0) { $0 + $1.count }
        guard held == 14 else { return nil }
        var best: Match?
        for v in variants where v.distance(counts: counts, jokers: jokers, exposures: exposures) == 0 {
            let h = hand(v.handID)
            if h.concealed && !exposures.isEmpty { continue }
            if best == nil || h.value > best!.hand.value { best = Match(hand: h, variant: v) }
        }
        return best
    }

    /// Whether exposing `group` (on top of `exposures`) still leaves at least one hand possible.
    public func allowsExposure(_ group: CardGroup, with exposures: [CardGroup]) -> Bool {
        let all = exposures + [group]
        let empty = [Int](repeating: 0, count: 35)
        return variants.contains { v in
            !hand(v.handID).concealed && v.distance(counts: empty, jokers: 0, exposures: all) != nil
        }
    }

    public struct Progress: Sendable, Identifiable {
        public var hand: CardHand
        public var variant: CardVariant
        public var distance: Int
        public var id: Int { hand.id }
    }

    /// The closest hands on the card, one entry per hand, nearest first.
    public func closest(counts: [Int], jokers: Int, exposures: [CardGroup], limit: Int) -> [Progress] {
        var bestByHand: [Int: Progress] = [:]
        for v in variants {
            guard let d = v.distance(counts: counts, jokers: jokers, exposures: exposures) else { continue }
            let h = hand(v.handID)
            if h.concealed && !exposures.isEmpty { continue }
            if let cur = bestByHand[v.handID], cur.distance <= d { continue }
            bestByHand[v.handID] = Progress(hand: h, variant: v, distance: d)
        }
        return Array(bestByHand.values.sorted { ($0.distance, -$0.hand.value, $0.hand.id) < ($1.distance, -$1.hand.value, $1.hand.id) }.prefix(limit))
    }
}

extension CardDefinition {
    /// The built-in card. Its hands are original to this app; it follows the familiar layout of
    /// American cards (categories, X/C, values) without reproducing any published card.
    public static let standard: CardDefinition = {
        var hands: [CardHand] = []
        func add(_ category: String, _ pattern: String, _ value: Int, concealed: Bool = false, shift: Bool = false, _ note: String = "") {
            hands.append(CardHand(id: hands.count, category: category, pattern: pattern, shift: shift,
                                  concealed: concealed, value: value, note: note))
        }
        let year = "2027"
        add(year, "FFFF 2027a 222b 777b", 25, "Any 2 suits")
        add(year, "222a 000 2222b 7777b", 25, "Any 2 suits")
        add(year, "FF 2222a 0000 22b 77b", 30, "Any 2 suits")
        add(year, "FF 2027a NNNN SSSS", 30, "Any suit")

        let evens = "Evens"
        add(evens, "222a 444a 6666b 8888b", 25, "Any 2 suits")
        add(evens, "FF 2222a 44b 66b 8888a", 25, "Any 2 suits")
        add(evens, "2222a 4444b 6666c 88a", 30, "3 suits, 8s match the 2s")
        add(evens, "FFFF 2468a 222b 888b", 30, "Any 2 suits")
        add(evens, "22a 44a 666a 888a DDDDa", 25, "One suit, matching dragon")
        add(evens, "222a 444a 666a 888a DDb", 30, concealed: true, "Opposite dragon")

        let odds = "Odds"
        add(odds, "11a 333a 5555a 777a 99a", 25, "One suit")
        add(odds, "FF 1111a 3333b 5555c", 25, "3 suits")
        add(odds, "FF 5555a 7777b 9999c", 25, "3 suits")
        add(odds, "FFFF 1357a 999b 999c", 30, "3 suits")
        add(odds, "111a 33a 555a 77a 9999a", 30, concealed: true, "One suit")
        add(odds, "111a 333a 555b 777b DDc", 30, "3 suits")

        let runs = "Runs"
        add(runs, "11a 222a 3333a 444a 55a", 25, shift: true, "Any 5 consecutive numbers")
        add(runs, "111a 222a 3333b 4444b", 25, shift: true, "Any 4 consecutive, 2 suits")
        add(runs, "FF 1111a 2222b 3333c", 25, shift: true, "Any 3 consecutive, 3 suits")
        add(runs, "FFFF 1111a 22a 3333a", 25, shift: true, "Any 3 consecutive, one suit")
        add(runs, "1111a 2222a 3333a 44a", 25, shift: true, "Any 4 consecutive, one suit")
        add(runs, "111a 222a 333a 444a DDb", 30, shift: true, "Any run, opposite dragon")
        add(runs, "11a 22a 333b 444b 5555c", 30, concealed: true, shift: true, "Any run, 3 suits")
        add(runs, "123a 4444a 5555a 678a", 35, concealed: true, shift: true, "Any 8 consecutive, one suit")

        let like = "Like Numbers"
        add(like, "FF 1111a 1111b 1111c", 25, shift: true, "Any like number")
        add(like, "111a 111b 1111c DDDDc", 30, shift: true, "Dragon matches the kong")
        add(like, "FFFF 11a 1111b 1111c", 30, shift: true, "Any like number")

        let threes = "Threes"
        add(threes, "333a 666a 6666b 9999b", 25, "Any 2 suits")
        add(threes, "FF 3333a 6666b 9999c", 25, "3 suits")
        add(threes, "FFFF 3333a 66a 9999a", 25, "One suit")
        add(threes, "33a 66a 99a 3333b 9999b", 30, "Any 2 suits")
        add(threes, "369a 3333b 6666b 999c", 30, "3 suits")
        add(threes, "333a 666a 999a DDDb DDc", 35, concealed: true, "Two opposite dragons")

        let winds = "Winds & Dragons"
        add(winds, "NNNN EEEE WWWW SS", 25)
        add(winds, "NNN EEE WWW SSS DDx", 30, "Any dragon")
        add(winds, "FF NNNN SSSS DDDDx", 25, "Any dragon")
        add(winds, "FF EEEE WWWW DDDDx", 25, "Any dragon")
        add(winds, "FF DDDDa DDDDb DDDDc", 30, "All three dragons")
        add(winds, "NNN SSS 1111a 1111b", 30, shift: true, "Any like number, 2 suits")
        add(winds, "EEE WWW 1111a 1111b", 30, shift: true, "Any like number, 2 suits")
        add(winds, "NN EE WW SS DDDa DDDb", 35, concealed: true, "Any 2 dragons")

        let quints = "Quints"
        add(quints, "11111a 2222a 33333a", 40, shift: true, "Any 3 consecutive, one suit")
        add(quints, "FFFFF DDDDa 11111a", 40, shift: true, "Any number, matching dragon")
        add(quints, "FF 11111a 22b 33333c", 45, shift: true, "Any 3 consecutive, 3 suits")
        add(quints, "11111a 11111b 1111c", 45, shift: true, "Any like number")

        let pairs = "Singles & Pairs"
        add(pairs, "NN EE WW SS 11a 11b 11c", 50, concealed: true, shift: true, "Any like number")
        add(pairs, "FF 11a 22a 33a 44a 55a 66a", 50, concealed: true, shift: true, "Any 6 consecutive, one suit")
        add(pairs, "11a 33a 55a 77a 99a DDb DDc", 50, concealed: true, "Two opposite dragons")
        add(pairs, "FF 22a 44a 66a 88a DDb DDc", 50, concealed: true, "Two opposite dragons")
        add(pairs, "FF 33a 66a 99a 33b 66b 99b", 50, concealed: true, "Any 2 suits")
        add(pairs, "11a 22a 33a 11b 22b 33b DDc", 50, concealed: true, shift: true, "Any 3 consecutive, 2 suits")
        add(pairs, "FF 2027a 2027b 2027c", 75, concealed: true, "3 suits")
        return CardDefinition(name: "House Card 2027", hands: hands, pairsCategory: pairs)
    }()
}
