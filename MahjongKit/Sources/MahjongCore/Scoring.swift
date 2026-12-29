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
    /// How the tiles were read to reach this score: the sets on the table, the sets in the
    /// hand, then the pair. Nil for a hand that is not sets and a pair.
    public var reading: [ScoredGroup]?
    /// Riichi: how the fu were counted, line by line.
    public var fuLines: [ScoreLine]?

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
        reading = score.reading
    }
}

/// A rule that some tables play and others do not, switched on for a match when it is dealt.
public enum HouseRule: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Hong Kong: seven pairs are a winning hand, worth four faan.
    case sevenPairs
    /// Riichi: one five in each suit is red and counts as a dora.
    case redFives
    /// Riichi: a hand can be called off early: nine different terminals and honors on the
    /// first turn, four identical first wind discards, four riichi, or four kongs.
    case abortiveDraws
    /// Singaporean: seven pairs are a complete hand.
    case singaporeSevenPairs
    /// Singaporean: setting down pungs of all three dragons, or of all four winds, wins at once.
    case instantSets
    /// British: a drawn hand is followed by a goulash, with wild tiles and no chows.
    case goulash
    /// Filipino: a pot that goes to the first player to collect five markers.
    case jaiAlai
    /// Filipino: two dice are rolled for each hand, and a double doubles every payment in it.
    case doubleDice
    /// Filipino: a tile turned up after the deal makes every tile like it a joker.
    case filipinoJoker
    /// Indian: the flowers and seasons are left out, so there are no jokers.
    case indianNoJokers
    /// Australian: a drawn hand is followed by a goulash, an exchange of tiles before play.
    case australianGoulash
    /// Australian: the exchanges of a goulash are swaps between pairs of players.
    case australianGoulashPairs
    /// Australian: a hand on the sheet may be won with more than once in a match.
    case australianRepeats
    /// Australian: crossed-off hands come back when the round wind changes.
    case australianRoundSheets
    /// Australian: East deals again after a drawn hand.
    case australianDrawKeepsDeal
    /// Australian: fishing scores nothing in a hand nobody won.
    case australianDrawScoresNoFishing
    /// Vietnamese, Classic game: seven pairs are a complete hand when self-drawn.
    case vietnameseSevenPairs
    /// Vietnamese: three flowers thrown safely, and no joker, win at once.
    case vietnameseDiscardingFlowers
    /// Vietnamese: a player's sixth win in a row, and each one after, scores a mủn more.
    case vietnameseSixWins
    /// Vietnamese: a player other than the dealer going out on their first draw scores 2 mủn.
    case vietnameseBlessingOfMan
    /// Vietnamese: eight flowers or more score a mủn, ten or more two.
    case vietnameseEightFlowers
    /// Vietnamese: all four flowers with the same number are a bouquet too.
    case vietnameseNumberBouquet
    /// Vietnamese: the tile used to push a joker out of a pung can be gone out on.
    case vietnameseRobBounce

    public var id: String { rawValue }

    public var rules: RuleSet {
        switch self {
        case .sevenPairs: .hongKong
        case .redFives, .abortiveDraws: .riichi
        case .singaporeSevenPairs, .instantSets: .singaporean
        case .goulash: .british
        case .jaiAlai, .doubleDice, .filipinoJoker: .filipino
        case .indianNoJokers: .indian
        case .australianGoulash, .australianGoulashPairs, .australianRepeats, .australianRoundSheets, .australianDrawKeepsDeal, .australianDrawScoresNoFishing: .australian
        case .vietnameseSevenPairs, .vietnameseDiscardingFlowers, .vietnameseSixWins, .vietnameseBlessingOfMan,
             .vietnameseEightFlowers, .vietnameseNumberBouquet, .vietnameseRobBounce: .vietnamese
        }
    }

    public var title: String {
        switch self {
        case .sevenPairs: "Seven pairs win"
        case .redFives: "Red fives"
        case .abortiveDraws: "Abortive draws"
        case .singaporeSevenPairs: "Seven pairs win"
        case .instantSets: "Dragon and wind sets win at once"
        case .goulash: "Goulash after a drawn hand"
        case .jaiAlai: "Jai alai pot"
        case .doubleDice: "Doubles double the hand"
        case .filipinoJoker: "Joker"
        case .indianNoJokers: "Play without jokers"
        case .australianGoulash: "Goulash after a drawn hand"
        case .australianGoulashPairs: "Goulash exchanges are between pairs"
        case .australianRepeats: "Hands can be won again"
        case .australianRoundSheets: "Crossing off starts again each round"
        case .australianDrawKeepsDeal: "East stays after a drawn hand"
        case .australianDrawScoresNoFishing: "No fishing points in a drawn hand"
        case .vietnameseSevenPairs: "Seven pairs win"
        case .vietnameseDiscardingFlowers: "Discarding Flowers"
        case .vietnameseSixWins: "Six wins in a row"
        case .vietnameseBlessingOfMan: "Blessing of Man"
        case .vietnameseEightFlowers: "Eight Flowers"
        case .vietnameseNumberBouquet: "Bouquets by number"
        case .vietnameseRobBounce: "Robbing a bounce"
        }
    }

    public var summary: String {
        switch self {
        case .sevenPairs: "Seven pairs count as a complete hand, worth 4 faan."
        case .redFives: "One five in each suit is red, and each red five in a winning hand is a dora."
        case .singaporeSevenPairs: "Seven pairs count as a complete hand. They score nothing themselves, so the tai must come from bonus tiles or a one-suit hand."
        case .instantSets: "Setting down pungs or kongs of all three dragons, or of all four winds, wins the hand on the spot, whatever the other tiles are. Otherwise the player who feeds the last of them pays for everyone."
        case .jaiAlai: "Every hand won earns a marker, or two if the winning tile was drawn. The first player to five markers collects a full stake from each of the others."
        case .filipinoJoker: "After the deal a tile is turned up from the back of the wall. For that hand, every tile like it is a joker and can stand for any suit tile. Holding all four wins at once."
        case .indianNoJokers: "The eight flowers and seasons are left out, which leaves 136 tiles and no jokers. Every set has to be made of real tiles."
        case .australianGoulash: "When nobody goes out, the next hand opens with a goulash: before play, everyone exchanges three tiles with the player opposite, then with the player on the right, then with the player on the left."
        case .australianGoulashPairs: "In a goulash the second and third exchanges usually go round the table: everyone passes three tiles to the right, then three to the left. With this on they are swaps between two players, as the first is: East with South and West with North, then East with North and South with West."
        case .australianRepeats: "Normally each hand on the sheet is crossed off once you have gone out with it, and you need a different one next time. With this on, nothing is crossed off."
        case .australianRoundSheets: "A hand you have gone out with is crossed off for the rest of the round only. When the round wind changes, every player's sheet is clear again."
        case .australianDrawKeepsDeal: "Normally East passes to the next player after every hand. With this on, the same player is East again when nobody went out."
        case .australianDrawScoresNoFishing: "Normally a player one tile from a hand scores for fishing even when nobody goes out. With this on, fishing scores only in a hand somebody won."
        case .doubleDice: "Two dice are rolled for each hand. If they show the same number, every payment in that hand is doubled."
        case .goulash: "When nobody goes out, the next hand is a goulash: four jokers that stand for any tile join the set, everyone exchanges three tiles across, right and left before play, and no chows are allowed."
        case .vietnameseSevenPairs: "Classic game only: seven pairs count as a complete hand worth 1 mủn, when the last tile is drawn from the wall. It has no effect with more than one set of jokers."
        case .vietnameseDiscardingFlowers: "After throwing three flowers safely, and no joker, you may win at once for 1 mủn. Each flower thrown after the third adds a mủn."
        case .vietnameseSixWins: "A player's sixth win in a row, and every win after it while the run lasts, scores 1 mủn more."
        case .vietnameseBlessingOfMan: "A player other than the dealer who goes out on their own first draw scores 2 mủn."
        case .vietnameseEightFlowers: "Eight or more flowers set aside score 1 mủn, and ten or more 2 mủn, on top of what the flowers score themselves."
        case .vietnameseNumberBouquet: "All four flowers with the same number count as a bouquet, worth 1 mủn, as the four of one kind do."
        case .vietnameseRobBounce: "When a player uses a tile to push a joker out of a pung, anyone waiting for that tile may go out on it, as with a tile added to a pung to make a kong."
        case .abortiveDraws: "A hand is called off, with no payment, on four identical first wind discards, four riichi, or four kongs between players; and a player dealt nine different terminals and honors may call it off."
        }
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
        case .riichi: 1
        case .singaporean: SingaporeScorer.minimumTai
        case .taiwanese, .sichuan, .vietnamese, .british, .filipino, .indian, .australian, .american: 0
        }
    }

    /// What hand values are counted in: "1 point", "3 faan".
    public func amount(_ n: Int) -> String {
        switch self {
        case .hongKong: "\(n) faan"
        case .taiwanese, .singaporean: "\(n) tai"
        case .riichi: "\(n) han"
        case .sichuan: "\(n) fan"
        case .vietnamese: VietnameseScorer.amount(n)
        default: "\(n) point\(n == 1 ? "" : "s")"
        }
    }

    /// The name of the unit alone, as in "worth too few points".
    public var unit: String {
        switch self {
        case .hongKong: "faan"
        case .taiwanese, .singaporean: "tai"
        case .riichi: "han"
        case .sichuan: "fan"
        case .vietnamese: "phán"
        default: "points"
        }
    }

    /// The rules under which a hand that did not go out is still counted for the breakdown:
    /// what its finished sets and bonus tiles would have brought to it. These are the rules
    /// that score only the hand that goes out, and under which finished sets can be worth
    /// something by themselves. British and Australian play score every hand as it is; the
    /// Indian game adds nothing up, and the American card pays only for a whole hand.
    public static let countsHeld: Set<RuleSet> = [.chinese, .hongKong, .taiwanese, .singaporean, .vietnamese, .riichi, .sichuan, .filipino]

    /// Whether a match may drop the minimum (relaxed scoring). Riichi cannot: its minimum is
    /// having a yaku at all, and its points are worked out from the yaku.
    public var allowsRelaxed: Bool { standardMinimum > 0 && self != .riichi }
    /// Whether a table may say what a hand must be worth to go out: the rules that set no
    /// minimum of their own but give a hand a plain worth. A British hand adds up to a score,
    /// and the Australian sheet (where hands score their own values) and the American card
    /// give each hand an amount.
    public var takesTableMinimum: Bool { self == .british || self == .australian || self == .american }

    /// British: the amounts offered for a minimum. A British score has no steps of its own to
    /// offer, as the values of a sheet or a card have.
    public var usualMinimums: [Int] { self == .british ? [100, 200, 500, 1000] : [] }

    /// The minimum a match of these rules is played with, given the one chosen for it: the
    /// choice where these rules take one, and nothing where they do not. `byValue` says
    /// whether Australian hands score their own values; where they all score the same there
    /// is nothing for a minimum to tell apart.
    public func minimumToPlay(_ chosen: Int?, byValue: Bool = true) -> Int? {
        guard let chosen else { return nil }
        if allowsRelaxed { return chosen == 0 ? 0 : nil }
        guard takesTableMinimum, chosen > 0, !(self == .australian && !byValue) else { return nil }
        return chosen
    }
    /// The score every player starts a match with.
    public var startingScore: Int { self == .riichi ? 25_000 : 0 }

    /// Sets in a complete hand, beside the pair: four, or five in the sixteen-tile game.
    public var setsInHand: Int { self == .taiwanese || self == .filipino ? 5 : 4 }
    /// Tiles each player holds between turns.
    public var handSize: Int { setsInHand * 3 + 1 }
    /// Tiles left in the wall when the hand is declared a draw.
    public var reserve: Int {
        switch self {
        case .taiwanese: 16
        case .singaporean: 15
        // The four replacement tiles for kongs. The ten indicator tiles of the dead wall are
        // set aside at the deal and are not in the wall at all.
        case .riichi: 4
        case .vietnamese: VietnameseScorer.deadWall
        default: 0
        }
    }
    /// The dealer can keep the deal: after winning, and after a drawn hand (in riichi, only
    /// a drawn hand the dealer was ready in).
    /// Singaporean: the hand itself says whether the deal moves (see `HandResult.dealerKeeps`).
    public var dealerRepeats: Bool {
        self == .taiwanese || self == .riichi || self == .singaporean || self == .british || self == .filipino || self == .vietnamese
    }
}
