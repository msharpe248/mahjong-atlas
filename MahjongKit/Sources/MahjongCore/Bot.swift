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
        case .american: AmericanBrain(level: level, game: game, seat: seat).decide(&rng)
        default: ChineseBrain(level: level, game: game, seat: seat).decide(&rng)
        }
    }
}

/// Advice for a human player, produced by the expert bot.
public enum Coach {
    /// - Parameter aim: The hand the player has chosen to play for, if any: the advice is then
    ///   for that hand, not for whichever is nearest.
    public static func suggestion(_ game: Game, seat: Seat, aim: Aim? = nil) -> Action? {
        guard game.seatsToAct.contains(seat) else { return nil }
        if let aim, let action = suggestion(game, seat: seat, aimingFor: aim) { return action }
        var rng = SeededRNG(seed: 0)
        return Bot(level: .expert).decide(game, seat: seat, rng: &rng)
    }

    /// Chinese: the scoring patterns the hand is closest to.
    public static func chinesePlans(_ game: Game, seat: Seat, limit: Int = 3) -> [ChinesePlan] {
        guard game.rules.isClassic else { return [] }
        return ChineseBrain(level: .expert, game: game, seat: seat).plans(limit: limit)
    }

    /// American: the card hands the tiles are closest to.
    public static func cardProgress(_ game: Game, seat: Seat, limit: Int = 3) -> [AmericanCard.Progress] {
        guard game.rules == .american else { return [] }
        let t = AmericanCard.tally(game.players[seat].hand.map(\.face))
        return Game.card.closest(counts: t.counts, jokers: t.jokers, exposures: game.exposures(of: seat), limit: limit)
    }

    /// How many tiles `seat` still needs for a complete hand of any kind, and the hands or
    /// scoring patterns the tiles are closest to, in the order the closest-hands strip lists
    /// them. Nil if no hand is within reach at all.
    public static func closest(_ game: Game, seat: Seat, limit: Int = 3) -> (away: Int, nearest: [NearHand])? {
        if game.rules == .american {
            let progress = cardProgress(game, seat: seat, limit: limit)
            guard let away = progress.map(\.distance).min() else { return nil }
            return (away, progress.map { NearHand(name: $0.hand.category, away: $0.distance, card: $0.hand.id) })
        }
        let brain = ChineseBrain(level: .expert, game: game, seat: seat)
        let ranked = brain.ranked(brain.state)
        guard let away = ranked.map(\.away).min() else { return nil }
        var seen = Set<String>()
        let nearest = ranked.filter { seen.insert($0.goal.name).inserted }.prefix(limit).map { NearHand(name: $0.goal.name, away: $0.away) }
        return (away, Array(nearest))
    }
}
