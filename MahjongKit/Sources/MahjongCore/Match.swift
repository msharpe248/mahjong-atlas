import Foundation

public struct MatchConfig: Codable, Sendable, Equatable {
    public var rules: RuleSet
    /// Number of hands in the match. Sixteen is a full Chinese game (four rounds).
    public var hands: Int
    /// Skill of the computer players in seats 1–3.
    public var botLevels: [BotLevel]
    public var names: [String]
    /// American only: play the Charleston before each hand.
    public var charleston: Bool
    /// What a hand needs to go out, where it is not what the rules say. Under the rules that
    /// have a minimum of their own (Chinese Official, Hong Kong, Singaporean) `nil` is that
    /// minimum and 0 is relaxed scoring, where any complete hand may go out. Under the rules
    /// that have none but let a table set one (`RuleSet.minimumChoices`) it is the amount
    /// chosen. Optional so that saved matches and settings from before this option still load.
    public var minimumPoints: Int?
    /// Optional rules switched on for the match. Only those belonging to `rules` have any
    /// effect. Optional so that saved matches and settings from before this still load.
    public var houseRules: [HouseRule]?
    /// Vietnamese: the sets of jokers in play and what the extras are worth. Nil is the
    /// Classic game with the usual values.
    public var vietnamese: VietnameseSetup?
    /// The hand lists added to the game, in order, and where the game's own hands sit among
    /// them. Nil is the game as it comes.
    public var addedHands: HandChoice?
    /// Australian: hands score their own values, and a hand with none of its own scores this.
    /// Nil is the festival count.
    public var plainHandValue: Int?

    public init(rules: RuleSet, hands: Int = 4,
                botLevels: [BotLevel] = [.intermediate, .intermediate, .intermediate],
                names: [String] = ["You", "Mei", "Arthur", "Sofia"], charleston: Bool = true,
                minimumPoints: Int? = nil, houseRules: [HouseRule]? = nil, vietnamese: VietnameseSetup? = nil) {
        self.houseRules = houseRules
        self.vietnamese = vietnamese
        self.rules = rules
        self.hands = hands
        self.botLevels = botLevels
        self.names = names
        self.charleston = charleston
        self.minimumPoints = minimumPoints
    }

    /// Whether an optional rule is switched on, for use as a toggle.
    public subscript(rule: HouseRule) -> Bool {
        get { houseRules?.contains(rule) == true }
        set {
            var all = (houseRules ?? []).filter { $0 != rule }
            if newValue { all.append(rule) }
            houseRules = all.isEmpty ? nil : all
        }
    }

    /// The optional rules that apply to the rule set being played.
    public var activeHouseRules: [HouseRule] { (houseRules ?? []).filter { $0.rules == rules } }

    /// The minimum this match is played with: the one chosen, where it means something under
    /// these rules.
    public var playedMinimum: Int? { rules.minimumToPlay(minimumPoints, byValue: plainHandValue != nil) }

    /// What a minimum chosen by the table does to the hands in play.
    public struct MinimumEffect: Sendable, Equatable {
        /// What a hand must be worth.
        public var minimum: Int
        /// The hands of the sheet, the card or the added lists that can go out, and how many
        /// there are without the minimum. Both 0 where the game has none of these.
        public var inPlay: Int
        public var whole: Int
        /// Of those in play, the hands that can go out only while no set has been claimed.
        public var concealedOnly: Int
        /// Nothing could go out: every hand of the sheet or card is worth too little.
        public var nothingCanGoOut: Bool
    }

    /// What the minimum chosen does to the hands of this match, or nil where there is none.
    public var minimumEffect: MinimumEffect? {
        guard let minimum = playedMinimum, minimum > 0, !rules.minimumChoices.isEmpty else { return nil }
        switch rules {
        case .american:
            let whole = addedHands?.isEmpty == false ? addedHands!.playedCard() : AmericanCard.standard
            let inPlay = whole.played(atLeast: minimum).listed.count
            return MinimumEffect(minimum: minimum, inPlay: inPlay, whole: whole.listed.count, concealedOnly: 0, nothingCanGoOut: inPlay == 0)
        case .australian:
            let choice = addedHands?.isEmpty == false ? addedHands : nil
            let whole = choice?.played(rules: rules, own: AustralianScorer.hands, keep: [AustralianScorer.basic]).hands ?? AustralianScorer.hands
            let inPlay = whole.played(atLeast: minimum, plain: plainHandValue)
            return MinimumEffect(minimum: minimum, inPlay: inPlay.count, whole: whole.count, concealedOnly: inPlay.filter(\.keptConcealed).count,
                                 nothingCanGoOut: inPlay.isEmpty)
        default:
            // A hand of the game's own is scored as it falls; only the added hands are fixed.
            let whole = addedHands?.isEmpty == false ? addedHands!.played(rules: rules, own: []).hands : []
            let inPlay = whole.played(atLeast: minimum, plain: nil)
            return MinimumEffect(minimum: minimum, inPlay: inPlay.count, whole: whole.count, concealedOnly: inPlay.filter(\.keptConcealed).count,
                                 nothingCanGoOut: false)
        }
    }

    /// Relaxed scoring: any complete hand may go out, whatever it is worth.
    public var relaxedScoring: Bool {
        get { minimumPoints == 0 }
        set { minimumPoints = newValue ? 0 : nil }
    }
}

public struct HandRecord: Codable, Sendable, Identifiable {
    public var number: Int
    public var dealer: Seat
    public var prevalentWind: Wind
    public var result: HandResult
    public var scoresAfter: [Int]
    /// The play of the hand, for going back over it. Nil for a hand finished before the app
    /// kept one.
    public var replay: HandReplay?
    public var id: Int { number }
}

/// Points a player paid the others for a false call (see `Match.penalise`).
public struct Penalty: Codable, Sendable, Equatable {
    /// The hand it happened in.
    public var hand: Int
    public var seat: Seat
    /// What each of the other three players received.
    public var perOpponent: Int
    public var reason: String
}

/// A series of hands with a running score. Seat 0 is the local human player.
public struct Match: Codable, Sendable {
    public let config: MatchConfig
    public private(set) var scores = [0, 0, 0, 0]
    /// 1-based number of the hand in progress.
    public private(set) var handNumber = 1
    public private(set) var history: [HandRecord] = []
    /// Penalties paid so far. Optional so that matches saved before penalties existed still load.
    public private(set) var penalties: [Penalty]?
    /// For rules in which the dealer can keep the deal: how many times it has passed on, and
    /// how many hands in a row the present dealer has kept it. Optional so older saves load.
    private var dealPasses: Int?
    public private(set) var dealerStreak: Int?
    /// Filipino jai alai: markers each player holds toward the pot, and each pot won so far.
    public private(set) var markers: [Int]?
    /// Australian: the hands on the sheet each seat has gone out with, which are crossed off.
    public private(set) var crossedOff: [[Int]]?
    /// Vietnamese: hands each seat has won in a row.
    public private(set) var winStreaks: [Int]?
    public private(set) var pots: [Pot]?
    /// A jai alai pot: `seat` reached five markers in hand `hand` and collected `each` from everyone.
    public struct Pot: Codable, Sendable, Equatable {
        public var hand: Int
        public var seat: Seat
        public var each: Int
    }
    /// Markers needed to win the jai alai pot.
    public static let markersForPot = 5
    /// Riichi: riichi stakes left on the table by a drawn hand, for the next winner.
    public private(set) var sticks: Int?
    /// Riichi: counters on the table, each adding 300 to the next win.
    public private(set) var honba: Int?
    /// The hand the player has chosen to play for in the hand in progress, if any. Optional so
    /// that matches saved before this could be chosen still load.
    public var aim: Aim?
    public var game: Game {
        didSet {
            // A hand put in place of the one dealt (a demo's set scene) is the one to go back over.
            if game.moves?.isEmpty == true, game.phase != .finished { opening = game }
        }
    }
    /// The hand in progress as it was dealt, kept until the hand is recorded so that the play
    /// can be gone back over. Nil for a match saved before this was kept.
    private var opening: Game?
    let seed: UInt64
    let firstDealer: Seat

    public init(config: MatchConfig, seed: UInt64) {
        self.config = config
        self.seed = seed
        var rng = SeededRNG(seed: seed)
        self.firstDealer = Int.random(in: 0..<4, using: &rng)
        self.game = Game(rules: config.rules, dealer: firstDealer, prevalentWind: .east, seed: seed &+ 1,
                         charleston: config.charleston, houseRules: config.activeHouseRules, vietnamese: config.vietnamese,
                         added: config.addedHands, plainHandValue: config.plainHandValue)
        self.game.minimumPoints = config.playedMinimum
        self.scores = [Int](repeating: config.rules.startingScore, count: 4)
        self.game.bank = scores
        self.opening = game
    }

    public var currentHandRecorded: Bool { history.last?.number == handNumber }
    public var isOver: Bool { handNumber >= config.hands && currentHandRecorded }

    /// Adds the finished hand to the score sheet. Safe to call more than once.
    public mutating func recordResult() {
        guard game.phase == .finished, let result = game.result, !currentHandRecorded else { return }
        for s in 0..<4 { scores[s] += result.payments[s] }
        if config.rules == .filipino, config.activeHouseRules.contains(.jaiAlai), let winner = result.winner {
            // One marker for going out, two if the tile was drawn. Five markers take the pot:
            // a full stake from each of the others. Markers beyond five are carried over.
            var held = markers ?? [0, 0, 0, 0]
            held[winner] += result.selfDrawn ? 2 : 1
            if held[winner] >= Match.markersForPot {
                held[winner] -= Match.markersForPot
                let each = FilipinoScorer.stake
                for s in 0..<4 { scores[s] += s == winner ? 3 * each : -each }
                pots = (pots ?? []) + [Pot(hand: handNumber, seat: winner, each: each)]
            }
            markers = held
        }
        if config.rules == .australian, !config.activeHouseRules.contains(.australianRepeats),
           let winner = result.winner, let hand = result.cardHandID {
            // The hand is crossed off the winner's sheet: they need a different one next time.
            var sheet = crossedOff ?? [[], [], [], []]
            sheet[winner].append(hand)
            crossedOff = sheet
        }
        if config.rules == .vietnamese, let winner = result.winner {
            // A run of wins grows with each hand the same player wins and ends when another
            // does. A drawn hand leaves it as it was.
            let before = winStreaks ?? [0, 0, 0, 0]
            winStreaks = (0..<4).map { $0 == winner ? before[$0] + 1 : 0 }
        }
        var replay: HandReplay?
        if let opening, let moves = game.moves { replay = HandReplay(opening: opening, moves: moves) }
        var record = HandRecord(number: handNumber, dealer: game.dealer, prevalentWind: game.prevalentWind,
                                result: result, scoresAfter: scores, replay: replay)
        // Kept only if it plays over to this result: a hand that was not played from the
        // deal it was recorded with (a scene set up part-way) has nothing to go back over.
        if replay != nil, record.review() == nil { record.replay = nil }
        history.append(record)
        opening = nil
    }

    /// Deals the next hand. The deal passes to the next seat every hand; the round wind changes
    /// every four hands.
    public mutating func startNextHand() {
        guard currentHandRecorded, !isOver else { return }
        let lastResult = game.result
        // Usually the deal passes on every hand. Under rules where the dealer can keep it,
        // it stays put after a dealer win or a drawn hand, and the round wind follows the deal.
        var passes = handNumber
        // Australian, where the option says so: East deals again after a drawn hand, and only then.
        let drawKeeps = config.rules == .australian && config.activeHouseRules.contains(.australianDrawKeepsDeal)
        let passesBefore = config.rules.dealerRepeats || drawKeeps ? dealPasses ?? 0 : handNumber - 1
        if config.rules.dealerRepeats {
            // The hand itself says so where the rule is subtler than "won or drew" (riichi).
            let kept = game.result?.dealerKeeps ?? (game.result?.winner == nil || game.result?.winner == game.dealer)
            passes = (dealPasses ?? 0) + (kept ? 0 : 1)
            // British: only East's own wins count toward the three times East may keep the deal.
            if !(config.rules == .british && game.result?.winner == nil) {
                dealerStreak = kept ? (dealerStreak ?? 0) + 1 : 0
            }
            dealPasses = passes
        } else if drawKeeps {
            passes = (dealPasses ?? 0) + (game.result?.winner == nil ? 0 : 1)
            dealPasses = passes
        }
        // Australian, where the option says so: with a new round every sheet is clear again.
        if config.rules == .australian, config.activeHouseRules.contains(.australianRoundSheets), passes / 4 != passesBefore / 4 {
            crossedOff = nil
        }
        handNumber += 1
        aim = nil
        let n = handNumber - 1
        // Sichuan: whoever won first deals next, and the deal stays put after a drawn hand.
        let dealer = lastResult?.nextDealer ?? (firstDealer + passes) % 4
        // British: a drawn hand is followed by a goulash, where that is played.
        // Australian: the same, as an exchange of tiles before play.
        let goulash = lastResult?.winner == nil
            && ((config.rules == .british && config.activeHouseRules.contains(.goulash))
                || (config.rules == .australian && config.activeHouseRules.contains(.australianGoulash)))
        game = Game(rules: config.rules, dealer: dealer, prevalentWind: Wind(rawValue: (passes / 4) % 4)!,
                    seed: seed &+ UInt64(n) &* 7919 &+ 1, charleston: config.charleston, houseRules: config.activeHouseRules,
                    goulash: goulash, vietnamese: config.vietnamese, added: config.addedHands, plainHandValue: config.plainHandValue)
        game.winStreaks = winStreaks
        game.minimumPoints = config.playedMinimum
        game.dealerStreak = dealerStreak
        game.crossedOff = crossedOff
        if config.rules == .riichi {
            // A counter is added whenever the deal is kept or the hand was drawn, and the
            // counters are cleared when another player wins.
            sticks = lastResult?.sticksLeft ?? 0
            let drawn = lastResult?.winner == nil
            honba = (lastResult?.dealerKeeps == true || drawn) ? (honba ?? 0) + 1 : 0
            game.honba = honba
            game.sticks = sticks
            game.bank = scores
        }
        opening = game
    }

    /// Makes `seat` pay each of the other players `perOpponent` points at once, outside the
    /// scoring of any hand.
    public mutating func penalise(_ seat: Seat, perOpponent: Int, reason: String) {
        guard perOpponent > 0 else { return }
        for s in 0..<4 { scores[s] += s == seat ? -3 * perOpponent : perOpponent }
        penalties = (penalties ?? []) + [Penalty(hand: handNumber, seat: seat, perOpponent: perOpponent, reason: reason)]
    }

    /// What each seat has gained or lost through penalties, over the whole match or in one hand.
    public func penaltyTotals(hand: Int? = nil) -> [Int] {
        var totals = [0, 0, 0, 0]
        for p in penalties ?? [] where hand == nil || p.hand == hand {
            for s in 0..<4 { totals[s] += s == p.seat ? -3 * p.perOpponent : p.perOpponent }
        }
        return totals
    }

    /// Seats ordered from first place to last.
    public var standings: [Seat] { (0..<4).sorted { (scores[$0], -$0) > (scores[$1], -$1) } }
}
