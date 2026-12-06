import Foundation

/// A set or the pair of a scored hand, as the scorer read it. A reading lists the sets on the
/// table first, in the order they were made, then the sets in the hand, then the pair.
public struct ScoredGroup: Codable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable { case chow, pung, kong, pair, loose }

    public var kind: Kind
    /// The face indices of the tiles, with any joker already read as the tile it stands for.
    public var faces: [Int]
    /// One of the sets on the table, rather than part of the tiles in the hand.
    public var melded: Bool
    /// Made entirely from the player's own draws.
    public var concealed: Bool
    /// What the group scores by itself, where the rules give sets a value of their own
    /// (British points, riichi fu).
    public var value: Int?
    /// A name for a kind of set the usual words do not cover (Indian: a crochet).
    public var name: String?

    public init(_ kind: Kind, faces: [Int], melded: Bool = false, concealed: Bool = true, value: Int? = nil, name: String? = nil) {
        self.kind = kind
        self.faces = faces
        self.melded = melded
        self.concealed = concealed
        self.value = value
        self.name = name
    }

    /// A set of three or four: a chow starting at `face`, or a pung or kong of it.
    static func set(chow: Bool, kong: Bool = false, face: Int, melded: Bool = false, concealed: Bool = true, value: Int? = nil) -> ScoredGroup {
        ScoredGroup(chow ? .chow : kong ? .kong : .pung,
                    faces: chow ? [face, face + 1, face + 2] : [Int](repeating: face, count: kong ? 4 : 3),
                    melded: melded, concealed: concealed, value: value)
    }

    static func pair(_ face: Int, value: Int? = nil) -> ScoredGroup {
        ScoredGroup(.pair, faces: [face, face], value: value)
    }

    /// The sets on the table as they stand in a reading, before anything is known about what they score.
    static func made(_ melds: [ChineseMeld]) -> [ScoredGroup] {
        melds.map { set(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index, melded: true, concealed: $0.kind == .kong && $0.concealed) }
    }

    /// Seven pairs, lowest first.
    static func pairs(_ counts: [Int]) -> [ScoredGroup] {
        (0..<34).flatMap { f in [ScoredGroup](repeating: pair(f), count: counts[f] / 2) }
    }
}

/// A set, the pair or the loose tiles of one player's hand, in the breakdown of a finished hand.
public struct SheetGroup: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable { case chow, pung, kong, quint, sextet, pair, loose }

    public var kind: Kind
    public var tiles: [Tile]
    /// On the table: a set made with a discard, or a declared kong.
    public var melded: Bool
    /// Made entirely from the player's own draws.
    public var concealed: Bool
    /// What the group scores by itself, where the rules give sets a value of their own.
    public var value: Int?
    /// A name for a kind of set the usual words do not cover.
    public var name: String?

    public var id: Int { tiles.first?.id ?? -1 }

    public init(kind: Kind, tiles: [Tile], melded: Bool, concealed: Bool, value: Int? = nil, name: String? = nil) {
        self.kind = kind
        self.tiles = tiles
        self.melded = melded
        self.concealed = concealed
        self.value = value
        self.name = name
    }

    /// What to call the group: "Pung", "Kong", "Crochet". Loose tiles have no name.
    public var title: String? {
        if let name { return name }
        switch kind {
        case .chow: return "Chow"
        case .pung: return "Pung"
        case .kong: return "Kong"
        case .quint: return "Quint"
        case .sextet: return "Sextet"
        case .pair: return "Pair"
        case .loose: return nil
        }
    }
}

/// A hand or scoring pattern a player's tiles were close to when play stopped.
public struct NearHand: Codable, Sendable, Hashable {
    public var name: String
    /// Tiles still needed to finish it.
    public var away: Int
    /// American: the line of the card, by its number.
    public var card: Int?

    public init(name: String, away: Int, card: Int? = nil) {
        self.name = name
        self.away = away
        self.card = card
    }
}

/// One player's tiles when a hand ended, and what they scored: a row of the breakdown.
public struct HandSheet: Codable, Sendable, Hashable, Identifiable {
    public var seat: Seat
    public var wind: Wind
    public var groups: [SheetGroup]
    public var flowers: [Tile]
    public var won: Bool
    /// The tile that completed a winning hand.
    public var winningTileID: Int?
    /// What a hand that did not go out was waiting for, if it was one tile from complete.
    public var waiting: [TileFace]
    /// What the hand scored, line by line. Empty where the rules score only the winner's hand.
    public var lines: [ScoreLine]
    /// Riichi: how the fu were counted.
    public var fu: [ScoreLine]?
    /// The hand's value in the rules' own unit; nil when the hand does not score.
    public var value: Int?
    /// The value in words, where a number alone does not say it ("3 han 40 fu", "Mangan").
    public var headline: String?
    /// Anything else to say about the hand, with players written `@0` to `@3`.
    public var note: String?
    /// A hand that did not go out, under rules that score only the hand that does: what its
    /// finished sets and bonus tiles would have counted for, line by line. It was never
    /// scored or paid. Empty when nothing in the hand counted; nil when the rules have no
    /// such count, or the hand was played before the app kept one.
    public var held: [ScoreLine]?
    /// What `held` comes to, in the rules' own unit.
    public var heldValue: Int?
    /// A hand that did not go out: how many tiles it still needed to be a complete hand of
    /// any kind. Nil for a hand that went out, and for one played before this was kept.
    public var away: Int?
    /// The hands or scoring patterns it was closest to, as the strip above a player's own
    /// tiles lists them during play.
    public var nearest: [NearHand]?

    public var id: Int { seat }

    public init(seat: Seat, wind: Wind, groups: [SheetGroup], flowers: [Tile], won: Bool, winningTileID: Int? = nil,
                waiting: [TileFace] = [], lines: [ScoreLine] = [], fu: [ScoreLine]? = nil, value: Int? = nil,
                headline: String? = nil, note: String? = nil) {
        self.seat = seat
        self.wind = wind
        self.groups = groups
        self.flowers = flowers
        self.won = won
        self.winningTileID = winningTileID
        self.waiting = waiting
        self.lines = lines
        self.fu = fu
        self.value = value
        self.headline = headline
        self.note = note
    }

    /// Whether any set carries a value of its own, so that the values are worth showing.
    public var setsScore: Bool { groups.contains { $0.value != nil } }
}

/// One payment in the settling of a hand: who paid whom, how much, and what for.
public struct Transfer: Codable, Sendable, Hashable {
    /// Who pays. Nil when nobody does: points scored outright, or taken from the table.
    public var from: Seat?
    /// Who is paid. Nil when the points are left on the table, or go into what is shared out.
    public var to: Seat?
    public var amount: Int
    /// What the payment is for, with players written `@0` to `@3`.
    public var why: String

    public init(from: Seat?, to: Seat?, amount: Int, why: String) {
        self.from = from
        self.to = to
        self.amount = amount
        self.why = why
    }

    /// What each seat gains or loses over a list of payments.
    public static func net(_ transfers: [Transfer]) -> [Int] {
        var totals = [0, 0, 0, 0]
        for t in transfers {
            if let from = t.from { totals[from] -= t.amount }
            if let to = t.to { totals[to] += t.amount }
        }
        return totals
    }
}
