import Foundation

struct AmericanBrain {
    struct State {
        var counts: [Int]
        var jokers: Int
        var exposures: [CardGroup]
    }

    let level: BotLevel
    let game: Game
    let seat: Seat
    let card: AmericanCard
    /// The readings of the card being weighed: all of them, or those of the one line a player
    /// is aiming for.
    let variants: [CardVariant]
    /// Natural copies of each face (American index) this player has not seen yet.
    let unseen: [Int]
    let jokersUnseen: Int

    init(level: BotLevel, game: Game, seat: Seat, only: Int? = nil) {
        let card = game.card
        self.card = card
        let chosen = only.map { id in card.variants.filter { $0.handID == id } } ?? []
        self.variants = chosen.isEmpty ? card.variants : chosen
        self.level = level
        self.game = game
        self.seat = seat
        var seen = [Int](repeating: 0, count: 35)
        var jokersSeen = 0
        func see(_ t: Tile) {
            if let i = AmericanCard.americanIndex(t.face) { seen[i] += 1 } else { jokersSeen += 1 }
        }
        for p in game.players {
            p.discards.forEach(see)
            for m in p.melds { m.tiles.forEach(see) }
        }
        game.players[seat].hand.forEach(see)
        self.unseen = (0..<35).map { max(0, ($0 == 34 ? 8 : 4) - seen[$0]) }
        self.jokersUnseen = max(0, 8 - jokersSeen)
    }

    var state: State {
        let t = AmericanCard.tally(game.players[seat].hand.map(\.face))
        return State(counts: t.counts, jokers: t.jokers, exposures: game.exposures(of: seat))
    }

    // MARK: Evaluation

    /// How attractive a card variant is for this hand: closer and more valuable is better.
    func score(_ v: CardVariant, _ s: State) -> Double? {
        let hand = card.hand(v.handID)
        if hand.concealed && !s.exposures.isEmpty { return nil }
        let careful = level == .expert
        guard let m = v.missing(counts: s.counts, exposures: s.exposures, unseen: careful ? unseen : nil,
                                jokersAvailable: s.jokers + jokersUnseen) else { return nil }
        let d = Double(m.small + max(0, m.big - s.jokers))
        // Singles and pairs cannot use jokers or called discards, so they are harder than they look.
        return Double(hand.value) * 0.15 - 10 * (d + 0.3 * Double(m.small) + (hand.concealed ? 0.4 : 0))
    }

    func best(_ s: State) -> (value: Double, variant: CardVariant?) {
        var top = -1000.0
        var which: CardVariant?
        for v in variants {
            if let u = score(v, s), u > top { top = u; which = v }
        }
        return (top, which)
    }

    /// For each face, how many copies the hand's most promising variants want.
    func wanted(_ s: State) -> [Double] {
        let consider = level == .beginner ? 2 : 6
        let scored = variants.compactMap { v in score(v, s).map { (v, $0) } }
            .sorted { $0.1 > $1.1 }.prefix(consider)
        var want = [Double](repeating: 0, count: 35)
        guard let top = scored.first?.1 else { return want }
        var total = 0.0
        for (v, u) in scored {
            let w = exp((u - top) / 6)
            total += w
            for n in v.needs { want[n.face] += w * Double(min(v.uses(face: n.face, exposures: s.exposures), s.counts[n.face])) }
        }
        return want.map { $0 / total }
    }

    /// Non-joker tiles in the hand, least useful first.
    func tilesByUsefulness(_ rng: inout SeededRNG) -> [(tile: Tile, keep: Double)] {
        let s = state
        let want = wanted(s)
        var seenCopies = [Int](repeating: 0, count: 35)
        var out: [(tile: Tile, keep: Double)] = []
        for t in game.players[seat].hand {
            guard let i = AmericanCard.americanIndex(t.face) else { continue }
            var keep = min(1, max(0, want[i] - Double(seenCopies[i])))
            seenCopies[i] += 1
            if level == .beginner { keep += Double.random(in: 0..<0.5, using: &rng) }
            out.append((t, keep))
        }
        return out.sorted { $0.keep < $1.keep }
    }

    // MARK: Decisions

    func decide(_ rng: inout SeededRNG) -> Action {
        switch game.phase {
        case .charleston: return charleston(&rng)
        case .turn: return turn(&rng)
        case .claims, .robKong: return .claim(claim())
        case .finished, .voiding, .opening: return .claim(.pass)
        }
    }

    func charleston(_ rng: inout SeededRNG) -> Action {
        guard let c = game.charleston else { return .claim(.pass) }
        let ranked = tilesByUsefulness(&rng)
        switch c.step {
        case .vote:
            if level == .beginner { return .charlestonVote(Bool.random(using: &rng)) }
            // Keep trading while there is still plenty of dead wood in the hand.
            return .charlestonVote(ranked.filter { $0.keep < 0.25 }.count >= 3)
        case .courtesyOffer:
            return .courtesyOffer(min(3, ranked.filter { $0.keep < 0.25 }.count))
        case .courtesyPass:
            return .charlestonPass(ranked.prefix(c.agreed[seat]).map(\.tile.id))
        default:
            return .charlestonPass(ranked.prefix(3).map(\.tile.id))
        }
    }

    func turn(_ rng: inout SeededRNG) -> Action {
        let options = game.turnOptions(for: seat) ?? TurnOptions()
        if options.canWin { return .declareWin }
        let s = state
        let hand = game.players[seat].hand
        // A joker is nearly always worth more than the natural tile it replaces.
        for x in options.jokerExchanges {
            guard let t = hand.first(where: { $0.id == x.handTileID }), let i = AmericanCard.americanIndex(t.face) else { continue }
            var next = s
            next.counts[i] -= 1
            next.jokers += 1
            if best(next).value >= best(s).value { return .exchangeJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex) }
        }
        let want = wanted(s)
        var top: (tile: Tile, value: Double)?
        var tried = Set<Int>()
        for t in hand {
            let i = AmericanCard.americanIndex(t.face) ?? 35
            guard tried.insert(i).inserted else { continue }
            var next = s
            if i == 35 { next.jokers -= 1 } else { next.counts[i] -= 1 }
            var v = best(next).value
            if i < 35 {
                v -= min(1, want[i] / Double(max(1, s.counts[i])))
                // Tiles already on the table are less likely to be what someone is waiting for.
                if level == .expert && unseen[i] == (i == 34 ? 8 : 4) - s.counts[i] { v -= 0.5 }
            }
            if level == .beginner { v += Double.random(in: 0..<8, using: &rng) }
            if top == nil || v > top!.value { top = (t, v) }
        }
        return .discard((top?.tile ?? hand[hand.count - 1]).id)
    }

    /// The hand as it would stand once `tile` had been called and set down with these tiles.
    func after(_ option: Claim, of tile: Tile, _ s: State) -> State? {
        guard case .expose(let ids) = option, let index = AmericanCard.americanIndex(tile.face) else { return nil }
        var next = s
        for t in game.players[seat].hand where ids.contains(t.id) {
            if let i = AmericanCard.americanIndex(t.face) { next.counts[i] -= 1 } else { next.jokers -= 1 }
        }
        next.exposures.append(CardGroup(face: index, count: ids.count + 1))
        return next
    }

    /// Tiles still needed for the nearest of the readings being weighed, as the strip counts
    /// them, or nil if none can be made.
    func away(_ s: State) -> Int? {
        variants.compactMap { v -> Int? in
            if card.hand(v.handID).concealed && !s.exposures.isEmpty { return nil }
            return v.distance(counts: s.counts, jokers: s.jokers, exposures: s.exposures)
        }.min()
    }

    func claim() -> Claim {
        let options = game.claimOptions(for: seat)
        if options.contains(.win) { return .win }
        guard let tile = game.claimWindow?.tile else { return .pass }
        let s = state
        let now = best(s).value
        let margin: Double = level == .beginner ? 1 : level == .intermediate ? 4 : 6
        var choice: (claim: Claim, value: Double)?
        for option in options {
            guard let next = self.after(option, of: tile, s) else { continue }
            let after = best(next).value
            if after >= now + margin && after > (choice?.value ?? -1000) { choice = (option, after) }
        }
        return choice?.claim ?? .pass
    }
}
