import Foundation

/// A hand a player has chosen to play for, out of the closest-hands strip. It lasts until they
/// let it go, the hand is over, or the sets on the table put it out of reach.
public enum Aim: Codable, Sendable, Hashable {
    /// A hand by the name the strip gives it.
    case named(String)
    /// American: a line of the card.
    case card(Int)
}

/// A player's tiles put in order for the hand they are aiming for.
public struct AimedHand: Sendable {
    /// A tile the hand still needs, and how many of it the player has not yet seen.
    public struct Wanted: Sendable, Equatable, Identifiable {
        public var face: TileFace
        public var unseen: Int
        public var id: Int { face.index }
    }

    public var aim: Aim
    public var layout: HandLayout
    /// Every tile in the hand: the ones the hand uses, part by part as the layout has them,
    /// then the ones it has no use for.
    public var order: [Int]
    /// The tiles in the hand that the hand has no use for.
    public var spare: Set<Int>
    /// The tiles still to come. A place that a great many tiles would fill is not listed.
    public var wanted: [Wanted]
}

/// What calling a discard would do to the hand a player is aiming for.
public enum AimEffect: Sendable, Equatable {
    /// One tile fewer to find.
    case nearer
    /// The hand can still be made, but is no nearer for the call.
    case noNearer
    /// The hand could no longer be made.
    case rulesOut
}

extension Game {
    /// The hand `aim` names, laid out with `seat`'s tiles. Nil when it is out of reach.
    public func layout(for aim: Aim, seat: Seat) -> HandLayout? {
        switch aim {
        case .named(let name): handLayout(named: name, for: seat)
        case .card(let id): cardLayout(id, for: seat)
        }
    }

    /// `seat`'s tiles in order for the hand they are aiming for, with the ones it cannot use
    /// picked out. Nil when the hand is out of reach, or the hand is over.
    public func aimed(_ aim: Aim, for seat: Seat) -> AimedHand? {
        guard phase != .finished, let layout = layout(for: aim, seat: seat) else { return nil }
        var pool = players[seat].hand
        // The tile just drawn is the last to be given a place: of two tiles alike, where only
        // one is wanted, it is the new one that is spare.
        if phase == .turn, current == seat, let drawn = lastDrawnID, let i = pool.firstIndex(where: { $0.id == drawn }) {
            pool.append(pool.remove(at: i))
        }
        var order: [Int] = []
        for group in layout.groups where !group.onTable {
            for slot in group.slots {
                guard case .held(let face) = slot, let i = pool.firstIndex(where: { $0.face == face }) else { continue }
                order.append(pool.remove(at: i).id)
            }
        }
        let spare = pool.sorted { ($0.face, $0.id) < ($1.face, $1.id) }.map(\.id)

        var faces: [TileFace] = []
        for group in layout.groups where !group.onTable {
            for slot in group.slots {
                switch slot {
                case .missing(let face): faces.append(face)
                case .oneOf(let any): faces += any
                case .held, .blank: break
                }
            }
            if group.anyCount > 0 { faces += group.anyOf }
            faces += group.either.flatMap { $0 }
        }
        var listed = Set<TileFace>()
        let unseen = unseenCounts(by: seat)
        let wanted = faces.filter { listed.insert($0).inserted }.map { AimedHand.Wanted(face: $0, unseen: unseen($0)) }
        return AimedHand(aim: aim, layout: layout, order: order + spare, spare: Set(spare), wanted: wanted)
    }

    /// How many copies of a tile `seat` has not yet seen: not in their hand, not discarded and
    /// not in a set on the table.
    private func unseenCounts(by seat: Seat) -> (TileFace) -> Int {
        if rules == .american {
            let brain = AmericanBrain(level: .expert, game: self, seat: seat)
            return { face in AmericanCard.americanIndex(face).map { brain.unseen[$0] } ?? brain.jokersUnseen }
        }
        let brain = ChineseBrain(level: .expert, game: self, seat: seat)
        return { face in face.index < 34 ? brain.unseen[face.index] : 0 }
    }
}

extension Coach {
    /// What calling the discard on offer would do to the hand `seat` is aiming for. Nil for a
    /// call that makes no set, or where the hand was already out of reach.
    public static func effect(of claim: Claim, on aim: Aim, game: Game, seat: Seat) -> AimEffect? {
        guard let tile = game.claimWindow?.tile else { return nil }
        let before: Int?, after: Int?
        switch aim {
        case .named(let name):
            guard game.rules.isClassic else { return nil }
            let brain = ChineseBrain(level: .expert, game: game, seat: seat, only: name)
            guard brain.goals.allSatisfy({ $0.name == name }) else { return nil }
            let s = brain.state
            guard let next = brain.after(claim, of: tile, s) else { return nil }
            before = brain.goals.compactMap { brain.distance($0, s) }.min()
            after = brain.goals.compactMap { brain.distance($0, next) }.min()
        case .card(let id):
            guard game.rules == .american else { return nil }
            let brain = AmericanBrain(level: .expert, game: game, seat: seat, only: id)
            let s = brain.state
            guard let next = brain.after(claim, of: tile, s) else { return nil }
            before = brain.away(s)
            after = brain.away(next)
        }
        guard let before else { return nil }
        guard let after else { return .rulesOut }
        return after < before ? .nearer : .noNearer
    }

    /// The expert's advice for a player who is aiming for one hand: the same advice, weighing
    /// that hand alone. A tile to throw, or to pass on, is one the hand has no use for
    /// whenever there is one.
    static func suggestion(_ game: Game, seat: Seat, aimingFor aim: Aim) -> Action? {
        guard let aimed = game.aimed(aim, for: seat) else { return nil }
        var rng = SeededRNG(seed: 0)
        let hand = game.players[seat].hand
        let spare = hand.filter { aimed.spare.contains($0.id) }
        switch aim {
        case .named(let name):
            guard game.rules.isClassic else { return nil }
            let brain = ChineseBrain(level: .expert, game: game, seat: seat, only: name)
            let action = brain.decide(&rng)
            guard case .discard(let id) = action, !spare.isEmpty, !aimed.spare.contains(id) else { return action }
            // The tiles the hand has no use for, in the order the expert would let them go.
            for candidate in brain.rankDiscards(brain.state, rng: &rng) {
                if let tile = spare.last(where: { $0.face.index == candidate.face }) { return .discard(tile.id) }
            }
            return action
        case .card(let id):
            guard game.rules == .american else { return nil }
            let brain = AmericanBrain(level: .expert, game: game, seat: seat, only: id)
            let action = brain.decide(&rng)
            switch action {
            case .discard(let id) where !spare.isEmpty && !aimed.spare.contains(id):
                let ranked = brain.tilesByUsefulness(&rng).map(\.tile)
                return .discard((ranked.first { aimed.spare.contains($0.id) } ?? spare[0]).id)
            case .charlestonPass(let ids) where !ids.isEmpty:
                // The same number of tiles, the spare ones first. A joker is never passed.
                let ranked = brain.tilesByUsefulness(&rng).map(\.tile)
                let first = ranked.filter { aimed.spare.contains($0.id) }
                let rest = ranked.filter { !aimed.spare.contains($0.id) }
                return .charlestonPass(Array((first + rest).prefix(ids.count).map(\.id)))
            default:
                return action
            }
        }
    }
}
