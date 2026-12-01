import Foundation

/// What a completed hand is worth under the rules being played, in whatever those rules count
/// in: points for Chinese Official, faan for Hong Kong.
public struct HandScore: Sendable, Hashable {
    /// The patterns scored, highest value first.
    public var lines: [ScoreLine]
    /// What counts toward the minimum needed to go out.
    public var points: Int
    /// Paid as well, but not counted toward the minimum (flowers, in Chinese Official).
    public var extra: Int
    /// Riichi: the hand's fu, and how many yakuman it holds.
    public var fu = 0
    public var yakuman = 0

    public var total: Int { points + extra }

    public init(lines: [ScoreLine], points: Int, extra: Int = 0) {
        self.lines = lines
        self.points = points
        self.extra = extra
    }

    init(_ score: ChineseScore) {
        lines = score.fans.map {
            ScoreLine(name: $0.count > 1 ? "\($0.fan.name) ×\($0.count)" : $0.fan.name,
                      detail: $0.fan.chineseName, points: $0.points)
        }
        points = score.points
        extra = score.flowerPoints
    }
}

/// A tile that would complete a waiting hand, and what the hand would then be worth.
public struct HandWait: Sendable, Equatable, Identifiable {
    public var face: TileFace
    /// The hand's value if the tile is claimed from a discard.
    public var onDiscard: Int
    /// Its value if the player draws the tile.
    public var selfDrawn: Int
    /// Copies not yet visible on the table or in the player's own hand.
    public var unseen: Int
    public var id: Int { face.index }
}

extension RuleSet {
    /// Played with chows, pungs and kongs on a draw-and-discard turn, and scored by adding up
    /// the patterns in the finished hand. Everything except American.
    public var isClassic: Bool { self != .american }

    /// The value a hand needs to go out under the standard rules.
    public var standardMinimum: Int {
        switch self {
        case .chinese: ChineseScorer.minimumPoints
        case .hongKong: HongKongScorer.minimumFaan
        case .taiwanese, .american: 0
        }
    }

    /// What hand values are counted in: "1 point", "3 faan".
    public func amount(_ n: Int) -> String {
        switch self {
        case .hongKong: "\(n) faan"
        case .taiwanese: "\(n) tai"
        default: "\(n) point\(n == 1 ? "" : "s")"
        }
    }

    /// The name of the unit alone, as in "worth too few points".
    public var unit: String {
        switch self {
        case .hongKong: "faan"
        case .taiwanese: "tai"
        default: "points"
        }
    }

    /// Sets in a complete hand, beside the pair: four, or five in the sixteen-tile game.
    public var setsInHand: Int { self == .taiwanese ? 5 : 4 }
    /// Tiles each player holds between turns.
    public var handSize: Int { setsInHand * 3 + 1 }
    /// Tiles left in the wall when the hand is declared a draw.
    public var reserve: Int { self == .taiwanese ? 16 : 0 }
    /// The dealer keeps the deal after winning or after a drawn hand.
    public var dealerRepeats: Bool { self == .taiwanese }
}
