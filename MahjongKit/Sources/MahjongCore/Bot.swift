import Foundation

public enum BotLevel: String, Codable, CaseIterable, Sendable, Identifiable {
    case beginner, intermediate, expert

    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var summary: String {
        switch self {
        case .beginner: "Chases simple hands, makes loose calls and the odd careless discard."
        case .intermediate: "Plans toward scoring hands and only calls tiles that help."
        case .expert: "Tracks every tile on the table, drops dead plans early and discards safely."
        }
    }
}

/// A computer player. It only looks at its own hand and what is face-up on the table.
public struct Bot: Sendable {
    public var level: BotLevel

    public init(level: BotLevel) { self.level = level }

    /// The action this bot takes for `seat`, which must be one of `game.seatsToAct`.
    public func decide(_ game: Game, seat: Seat, rng: inout SeededRNG) -> Action {
        switch game.rules {
        case .chinese: ChineseBrain(level: level, game: game, seat: seat).decide(&rng)
        case .american: AmericanBrain(level: level, game: game, seat: seat).decide(&rng)
        }
    }
}

/// Advice for a human player, produced by the expert bot.
public enum Coach {
    public static func suggestion(_ game: Game, seat: Seat) -> Action? {
        guard game.seatsToAct.contains(seat) else { return nil }
        var rng = SeededRNG(seed: 0)
        return Bot(level: .expert).decide(game, seat: seat, rng: &rng)
    }

    /// Chinese: the scoring patterns the hand is closest to.
    public static func chinesePlans(_ game: Game, seat: Seat, limit: Int = 3) -> [ChinesePlan] {
        guard game.rules == .chinese else { return [] }
        return ChineseBrain(level: .expert, game: game, seat: seat).plans(limit: limit)
    }

    /// American: the card hands the tiles are closest to.
    public static func cardProgress(_ game: Game, seat: Seat, limit: Int = 3) -> [AmericanCard.Progress] {
        guard game.rules == .american else { return [] }
        let t = AmericanCard.tally(game.players[seat].hand.map(\.face))
        return Game.card.closest(counts: t.counts, jokers: t.jokers, exposures: game.exposures(of: seat), limit: limit)
    }
}
