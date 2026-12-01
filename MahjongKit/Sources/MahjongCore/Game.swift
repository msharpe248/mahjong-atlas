import Foundation

/// One hand of mahjong, from the deal to a win or an exhausted wall.
///
/// `Game` is a deterministic state machine: the only way to change it is `apply(_:by:)`, every
/// action is `Codable`, and the shuffle comes from a seed. That is what lets the same engine sit
/// behind local play today and behind a network transport later.
public struct Game: Codable, Sendable {
    public let rules: RuleSet
    public let dealer: Seat
    public let prevalentWind: Wind
    public private(set) var players: [PlayerState]
    public private(set) var wall: [Tile]
    public private(set) var phase: Phase = .turn
    public private(set) var current: Seat
    /// The tile the current player most recently drew (or won on), for highlighting.
    public private(set) var lastDrawnID: Int?
    public private(set) var drewReplacement = false
    /// Chinese: the current player has just drawn, so may kong or win by self-draw.
    public private(set) var canDeclare = false
    public private(set) var lastDiscard: Tile?
    public private(set) var lastDiscardSeat: Seat?
    /// Tile ids of the discards still on the table, oldest first. Optional only so that games
    /// saved before it existed still load; use `pile` to read it.
    private var discardOrder: [Int]?
    /// Seats that are asked about every discard, even one they cannot claim, so that being
    /// asked gives nothing away. They answer with a claim or `.pass` like anyone else. Used for
    /// players who call tiles unprompted; `nil` means nobody.
    public var alwaysAsked: [Seat]?
    /// What a hand needs to go out, when it is not the rule set's standard minimum (see
    /// `MatchConfig.minimumPoints`).
    public var minimumPoints: Int?
    /// What a hand must be worth before it may go out: points or faan, as the rules count.
    public var pointsToGoOut: Int { minimumPoints ?? rules.standardMinimum }
    /// Whether a hand with this score may go out in this game.
    public func canGoOut(_ score: HandScore) -> Bool { score.points >= pointsToGoOut }
    /// Hands in a row the dealer had kept the deal when this one began, for rules in which
    /// that matters. Set by the match.
    public var dealerStreak: Int?
    /// No more tiles may be drawn: the wall is down to what the rules hold back.
    public var wallIsSpent: Bool { wall.count <= rules.reserve }
    /// Discards made so far this hand, including ones since claimed. Optional, like the two
    /// below, so that games saved before they were tracked still load.
    private var discardsMade: Int?
    /// Kongs declared one after another on replacement tiles, without a discard in between.
    private var kongChain: Int?
    /// The tile just drawn replaced a flower.
    private var drewAfterFlower: Bool?

    /// How many tiles have been taken from the back end of the wall (replacements for flowers
    /// and kongs). Optional so that matches saved before this was tracked still load.
    public private(set) var replacementsDrawn: Int?
    public private(set) var charleston: Charleston?
    public private(set) var claimWindow: ClaimWindow?
    public private(set) var result: HandResult?
    var rng: SeededRNG

    public static var card: AmericanCard { .standard }

    public init(rules: RuleSet, dealer: Seat = 0, prevalentWind: Wind = .east, seed: UInt64, charleston: Bool = true) {
        self.rules = rules
        self.dealer = dealer
        self.prevalentWind = prevalentWind
        self.current = dealer
        var rng = SeededRNG(seed: seed)
        var tiles = rules.makeTiles()
        tiles.shuffle(using: &rng)
        var players = [PlayerState](repeating: PlayerState(), count: 4)
        for _ in 0..<rules.handSize {
            for s in 0..<4 { players[(dealer + s) % 4].hand.append(tiles.removeLast()) }
        }
        self.players = players
        self.wall = tiles
        self.rng = rng
        start(charleston: charleston)
    }

    /// Builds a hand from explicit tiles, for tests and puzzles. `hands` are in seat order and the
    /// dealer's hand should hold 13 tiles (Chinese) or 14 (American).
    public init(rules: RuleSet, hands: [[TileFace]], wall: [TileFace], dealer: Seat = 0,
                prevalentWind: Wind = .east, charleston: Bool = false) {
        self.rules = rules
        self.dealer = dealer
        self.prevalentWind = prevalentWind
        self.current = dealer
        var nextID = 0
        func make(_ faces: [TileFace]) -> [Tile] {
            faces.map { f in defer { nextID += 1 }; return Tile(id: nextID, face: f) }
        }
        self.players = hands.map { PlayerState(hand: make($0)) }
        self.wall = make(wall)
        self.rng = SeededRNG(seed: 1)
        start(charleston: charleston, dealerHasExtraTile: true)
    }

    private mutating func start(charleston: Bool, dealerHasExtraTile: Bool = false) {
        switch rules {
        case .chinese, .hongKong, .taiwanese:
            for s in 0..<4 {
                let seat = (dealer + s) % 4
                while let i = players[seat].hand.firstIndex(where: { $0.face.isFlower }), !wall.isEmpty {
                    players[seat].flowers.append(players[seat].hand.remove(at: i))
                    players[seat].hand.append(wall.removeFirst())
                    replacementsDrawn = (replacementsDrawn ?? 0) + 1
                }
            }
            var events: [GameEvent] = []
            draw(dealer, replacement: false, &events)
        case .american:
            if !dealerHasExtraTile { players[dealer].hand.append(wall.removeLast()) }
            if charleston {
                phase = .charleston
                self.charleston = Charleston()
            } else {
                phase = .turn
                canDeclare = true
            }
        }
    }

    // MARK: Queries

    public func seatWind(_ seat: Seat) -> Wind { Wind(rawValue: (seat - dealer + 4) % 4)! }

    /// The seats that owe the game a decision right now.
    public var seatsToAct: [Seat] {
        switch phase {
        case .charleston:
            guard let c = charleston else { return [] }
            switch c.step {
            case .vote: return (0..<4).filter { c.votes[$0] == nil }
            case .courtesyOffer: return (0..<4).filter { c.offers[$0] == nil }
            default: return (0..<4).filter { c.selections[$0] == nil }
            }
        case .turn: return [current]
        case .claims, .robKong: return claimWindow?.pending ?? []
        case .finished: return []
        }
    }

    /// Every discard still on the table as one pile, oldest first, whoever threw it.
    /// Every tile in play: the wall plus everything the players hold, have exposed or thrown.
    public var tileCount: Int {
        wall.count + players.reduce(0) { $0 + $1.hand.count + $1.flowers.count + $1.discards.count + $1.melds.reduce(0) { $0 + $1.tiles.count } }
    }

    public var pile: [Tile] {
        let all = players.flatMap(\.discards)
        guard let order = discardOrder else { return all }
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        return all.sorted { (rank[$0.id] ?? .max, $0.id) < (rank[$1.id] ?? .max, $1.id) }
    }

    /// How many copies of a face are face-up on the table (discards and exposed sets).
    public func visibleCount(of face: TileFace) -> Int {
        var n = 0
        for p in players {
            n += p.discards.filter { $0.face == face }.count
            for m in p.melds where !m.concealed { n += m.tiles.filter { $0.face == face }.count }
        }
        return n
    }

    func exposures(of seat: Seat) -> [CardGroup] {
        players[seat].melds.map { CardGroup(face: AmericanCard.americanIndex($0.face)!, count: $0.tiles.count) }
    }

    /// The card hand `seat` completes, optionally with a claimed tile added.
    public func americanMatch(for seat: Seat, claimed: Tile? = nil) -> AmericanCard.Match? {
        var faces = players[seat].hand.map(\.face)
        if let t = claimed { faces.append(t.face) }
        let (counts, jokers) = AmericanCard.tally(faces)
        return Game.card.winningHand(counts: counts, jokers: jokers, exposures: exposures(of: seat))
    }

    // MARK: Scoring (every rule set except American)

    private func sets(of seat: Seat) -> [ChineseMeld] {
        players[seat].melds.map {
            ChineseMeld($0.kind == .chow ? .chow : $0.kind == .pung ? .pung : .kong, $0.face, concealed: $0.concealed)
        }
    }

    /// The facts about a finished or imagined hand that the scorers need.
    private func win(for seat: Seat, concealed: [TileFace], winning: TileFace, selfDrawn: Bool) -> ChineseWin {
        let p = players[seat]
        var w = ChineseWin(concealed: concealed, melds: sets(of: seat), winningTile: winning, selfDrawn: selfDrawn,
                           seatWind: seatWind(seat), prevalentWind: prevalentWind, flowers: p.flowers.count)
        w.flowerTiles = p.flowers.map(\.face)
        w.isDealer = seat == dealer
        w.dealerStreak = dealerStreak ?? 0
        return w
    }

    /// Scores a hand under the rules of this game. Nil if the tiles are not a complete hand.
    func score(_ win: ChineseWin) -> HandScore? {
        switch rules {
        case .chinese: ChineseScorer.score(win).map(HandScore.init)
        case .hongKong: HongKongScorer.score(win)
        case .taiwanese: TaiwaneseScorer.score(win)
        case .american: nil
        }
    }

    /// Whether concealed tiles with these counts, beside `melds` sets already made, are a
    /// complete hand in shape, whatever it would score.
    func isCompleteShape(_ counts: [Int], melds: Int) -> Bool {
        switch rules {
        case .chinese: ChineseScorer.isWinningShape(counts, melds: melds)
        case .hongKong: HongKongScorer.isWinningShape(counts, melds: melds)
        case .taiwanese: TaiwaneseScorer.isWinningShape(counts, melds: melds)
        case .american: false
        }
    }

    /// The face indices that would complete a hand of `3n + 1` concealed tiles.
    func winningFaces(_ counts: [Int], melds: Int) -> [Int] {
        var c = counts
        var out: [Int] = []
        for t in 0..<TileFace.playableCount where c[t] < 4 {
            c[t] += 1
            if isCompleteShape(c, melds: melds) { out.append(t) }
            c[t] -= 1
        }
        return out
    }

    /// What `seat`'s tiles would score if `face` completed them, for a computer player
    /// weighing its chances. `counts` are its concealed tiles without the winning one.
    func score(completing counts: [Int], melds: [ChineseMeld], with face: TileFace, for seat: Seat) -> HandScore? {
        var faces: [TileFace] = []
        for i in 0..<TileFace.playableCount { faces += Array(repeating: TileFace(index: i), count: counts[i]) }
        var w = win(for: seat, concealed: faces + [face], winning: face, selfDrawn: false)
        w.melds = melds
        return score(w)
    }

    /// The tiles that would complete `seat`'s hand and what each would score, lowest tile
    /// first. The hand must be waiting: one tile short of complete. Pass `discarding` on the
    /// player's own turn to ask what they would be waiting for after throwing that tile.
    public func waits(for seat: Seat, discarding id: Int? = nil) -> [HandWait] {
        guard rules.isClassic else { return [] }
        let p = players[seat]
        let faces = p.hand.filter { $0.id != id }.map(\.face)
        guard faces.count % 3 == 1, !faces.contains(where: { $0.isFlower }) else { return [] }
        let counts = faces.counts34
        return winningFaces(counts, melds: p.melds.count).compactMap { index in
            let face = TileFace(index: index)
            let seen = visibleCount(of: face)
            func points(selfDrawn: Bool) -> Int? {
                var w = win(for: seat, concealed: faces + [face], winning: face, selfDrawn: selfDrawn)
                w.isFourthTile = seen == 3
                return score(w)?.points
            }
            guard let claimed = points(selfDrawn: false), let drawn = points(selfDrawn: true) else { return nil }
            return HandWait(face: face, onDiscard: claimed, selfDrawn: drawn, unseen: max(0, 4 - seen - counts[index]))
        }
    }

    /// The most the tiles `seat` holds could score as a finished hand, whichever of them had
    /// been the winning tile, or `nil` if they do not make a complete hand. This is for
    /// explaining why a hand that looks complete cannot go out, not for scoring a win.
    public func valueAsHeld(for seat: Seat) -> HandScore? {
        guard rules.isClassic else { return nil }
        let faces = players[seat].hand.map(\.face)
        return Set(faces).compactMap { face in
            score(win(for: seat, concealed: faces, winning: face, selfDrawn: false))
        }.max { $0.points < $1.points }
    }

    /// The score `seat` would get by winning now: on `claimed` if given, otherwise on the tile
    /// just drawn.
    public func handScore(for seat: Seat, claimed: Tile? = nil, robbing: Bool = false) -> HandScore? {
        guard rules.isClassic else { return nil }
        let p = players[seat]
        var faces = p.hand.map(\.face)
        let winning: TileFace
        if let t = claimed {
            faces.append(t.face)
            winning = t.face
        } else {
            guard let id = lastDrawnID, let t = p.hand.first(where: { $0.id == id }) else { return nil }
            winning = t.face
        }
        let selfDrawn = claimed == nil
        let visible = visibleCount(of: winning)
        var w = win(for: seat, concealed: faces, winning: winning, selfDrawn: selfDrawn)
        w.isLastTile = wallIsSpent
        w.isReplacement = drewReplacement && selfDrawn
        w.isRobbingKong = robbing
        w.isFourthTile = !robbing && visible == (selfDrawn ? 3 : 4)
        w.isFlowerReplacement = selfDrawn && drewAfterFlower == true
        w.isDoubleKong = selfDrawn && drewReplacement && (kongChain ?? 0) >= 2
        // Nothing has been claimed or declared, and the dealer has not yet finished a turn.
        let untouched = players.allSatisfy(\.melds.isEmpty)
        w.isHeavenly = selfDrawn && seat == dealer && untouched && (discardsMade ?? 0) == 0
        w.isEarthly = !selfDrawn && !robbing && untouched && (discardsMade ?? 0) == 1 && lastDiscardSeat == dealer
        return score(w)
    }

    /// What the current player may do besides discarding. Nil if it is not `seat`'s turn.
    public func turnOptions(for seat: Seat) -> TurnOptions? {
        guard phase == .turn, seat == current else { return nil }
        var o = TurnOptions()
        let hand = players[seat].hand
        switch rules {
        case .chinese, .hongKong, .taiwanese:
            guard canDeclare else { return o }
            o.canWin = handScore(for: seat).map(canGoOut) ?? false
            if !wallIsSpent {
                let counts = hand.map(\.face).counts34
                o.concealedKongs = (0..<34).filter { counts[$0] == 4 }.map(TileFace.init(index:))
                o.addKongs = players[seat].melds.filter { $0.kind == .pung && counts[$0.face.index] > 0 }.map(\.face)
            }
        case .american:
            o.canWin = americanMatch(for: seat) != nil
            for owner in 0..<4 {
                for (i, m) in players[owner].melds.enumerated() where m.hasJoker {
                    let want = AmericanCard.americanIndex(m.face)
                    if let t = hand.first(where: { AmericanCard.americanIndex($0.face) == want }) {
                        o.jokerExchanges.append(.init(handTileID: t.id, owner: owner, meldIndex: i))
                    }
                }
            }
        }
        return o
    }

    /// The claims `seat` may make on the tile in the claim window (never includes `.pass`).
    public func claimOptions(for seat: Seat) -> [Claim] {
        guard let w = claimWindow, w.pending.contains(seat) else { return [] }
        return computeClaims(seat, w.tile, from: w.from, rob: phase == .robKong)
    }

    private func computeClaims(_ seat: Seat, _ tile: Tile, from: Seat, rob: Bool) -> [Claim] {
        var out: [Claim] = []
        let hand = players[seat].hand
        switch rules {
        case .chinese, .hongKong, .taiwanese:
            if let score = handScore(for: seat, claimed: tile, robbing: rob), canGoOut(score) { out.append(.win) }
            if rob || wallIsSpent { return out }
            let same = hand.filter { $0.face == tile.face }.count
            if same >= 2 { out.append(.pung) }
            if same >= 3 { out.append(.kong) }
            if seat == (from + 1) % 4, let rank = tile.face.rank, let suit = tile.face.suit {
                for (a, b) in [(rank - 2, rank - 1), (rank - 1, rank + 1), (rank + 1, rank + 2)] where a >= 1 && b <= 9 {
                    if let ta = hand.first(where: { $0.face == .suited(suit, a) }),
                       let tb = hand.first(where: { $0.face == .suited(suit, b) }) {
                        out.append(.chow([ta.id, tb.id]))
                    }
                }
            }
        case .american:
            guard !tile.face.isJoker else { return out }
            if americanMatch(for: seat, claimed: tile) != nil { out.append(.win) }
            if wall.isEmpty { return out }
            let index = AmericanCard.americanIndex(tile.face)
            let naturals = hand.filter { AmericanCard.americanIndex($0.face) == index }
            let jokers = hand.filter { $0.face.isJoker }
            let existing = exposures(of: seat)
            for size in 3...6 {
                let fromHand = size - 1
                let n = min(naturals.count, fromHand)
                guard fromHand - n <= jokers.count else { continue }
                guard Game.card.allowsExposure(CardGroup(face: index!, count: size), with: existing) else { continue }
                out.append(.expose((naturals.prefix(n) + jokers.prefix(fromHand - n)).map(\.id)))
            }
        }
        return out
    }

    // MARK: Actions

    /// Applies one player's action. Throws `GameError.illegal` and leaves the game untouched if
    /// the action is not allowed.
    @discardableResult
    public mutating func apply(_ action: Action, by seat: Seat) throws -> [GameEvent] {
        var copy = self
        var events: [GameEvent] = []
        try copy.perform(action, seat, &events)
        self = copy
        return events
    }

    private func illegal(_ why: String) -> GameError { .illegal(why) }

    private mutating func perform(_ action: Action, _ seat: Seat, _ ev: inout [GameEvent]) throws {
        guard (0..<4).contains(seat) else { throw illegal("no such seat") }
        switch phase {
        case .finished:
            throw illegal("the hand is over")
        case .charleston:
            try performCharleston(action, seat, &ev)
        case .turn:
            guard seat == current else { throw illegal("not your turn") }
            try performTurn(action, seat, &ev)
        case .claims, .robKong:
            guard case .claim(let c) = action, var w = claimWindow, w.pending.contains(seat) else {
                throw illegal("no claim expected from this seat")
            }
            if c != .pass && !computeClaims(seat, w.tile, from: w.from, rob: phase == .robKong).contains(c) {
                throw illegal("that claim is not available")
            }
            w.responses[seat] = c
            w.pending.removeAll { $0 == seat }
            claimWindow = w
            if w.pending.isEmpty { resolveClaims(&ev) }
        }
    }

    private mutating func performTurn(_ action: Action, _ seat: Seat, _ ev: inout [GameEvent]) throws {
        switch action {
        case .discard(let id):
            guard let i = players[seat].hand.firstIndex(where: { $0.id == id }) else { throw illegal("tile not in hand") }
            let tile = players[seat].hand.remove(at: i)
            discardOrder = pile.map(\.id) + [tile.id]
            players[seat].discards.append(tile)
            lastDiscard = tile
            lastDiscardSeat = seat
            lastDrawnID = nil
            canDeclare = false
            drewReplacement = false
            discardsMade = (discardsMade ?? 0) + 1
            kongChain = 0
            drewAfterFlower = false
            ev.append(.discarded(seat, tile.face))
            openClaims(tile, from: seat, rob: false, &ev)

        case .declareWin:
            guard turnOptions(for: seat)?.canWin == true else { throw illegal("not a winning hand") }
            finishWin(seat, claimed: nil, loser: nil, rob: false, &ev)

        case .concealedKong(let face):
            guard turnOptions(for: seat)?.concealedKongs.contains(face) == true else { throw illegal("no such kong") }
            let tiles = players[seat].hand.filter { $0.face == face }
            players[seat].hand.removeAll { $0.face == face }
            players[seat].melds.append(Meld(kind: .kong, tiles: tiles, face: face, concealed: true))
            ev.append(.kong(seat))
            kongChain = (kongChain ?? 0) + 1
            draw(seat, replacement: true, &ev)

        case .addKong(let face):
            guard turnOptions(for: seat)?.addKongs.contains(face) == true,
                  let tile = players[seat].hand.first(where: { $0.face == face }) else { throw illegal("no such kong") }
            openClaims(tile, from: seat, rob: true, &ev)

        case .exchangeJoker(let handTileID, let owner, let meldIndex):
            guard let options = turnOptions(for: seat)?.jokerExchanges,
                  options.contains(where: { $0.owner == owner && $0.meldIndex == meldIndex }),
                  let hi = players[seat].hand.firstIndex(where: { $0.id == handTileID }),
                  let ji = players[owner].melds[meldIndex].tiles.firstIndex(where: { $0.face.isJoker }),
                  AmericanCard.americanIndex(players[seat].hand[hi].face)
                    == AmericanCard.americanIndex(players[owner].melds[meldIndex].face)
            else { throw illegal("no such joker exchange") }
            let natural = players[seat].hand.remove(at: hi)
            let joker = players[owner].melds[meldIndex].tiles[ji]
            players[owner].melds[meldIndex].tiles[ji] = natural
            players[seat].hand.append(joker)
            lastDrawnID = joker.id
            ev.append(.jokerExchanged(seat))

        default:
            throw illegal("not possible during a turn")
        }
    }

    private mutating func openClaims(_ tile: Tile, from: Seat, rob: Bool, _ ev: inout [GameEvent]) {
        let asked = alwaysAsked ?? []
        let pending = (1...3).map { (from + $0) % 4 }.filter {
            asked.contains($0) || !computeClaims($0, tile, from: from, rob: rob).isEmpty
        }
        if pending.isEmpty {
            if rob { completeAddKong(from, tile, &ev) } else { draw((from + 1) % 4, replacement: false, &ev) }
            return
        }
        claimWindow = ClaimWindow(tile: tile, from: from, pending: pending, responses: [nil, nil, nil, nil])
        phase = rob ? .robKong : .claims
    }

    private mutating func resolveClaims(_ ev: inout [GameEvent]) {
        guard let w = claimWindow else { return }
        let rob = phase == .robKong
        claimWindow = nil
        var best: (seat: Seat, claim: Claim)?
        for k in 1...3 {
            let s = (w.from + k) % 4
            if let c = w.responses[s], c.priority > (best?.claim.priority ?? 0) { best = (s, c) }
        }
        guard let (seat, claim) = best else {
            if rob { completeAddKong(w.from, w.tile, &ev) } else { draw((w.from + 1) % 4, replacement: false, &ev) }
            return
        }
        if claim == .win {
            finishWin(seat, claimed: w.tile, loser: w.from, rob: rob, &ev)
            return
        }
        let handIDs: [Int]
        switch claim {
        case .chow(let ids), .expose(let ids): handIDs = ids
        case .pung: handIDs = players[seat].hand.filter { $0.face == w.tile.face }.prefix(2).map(\.id)
        default: handIDs = players[seat].hand.filter { $0.face == w.tile.face }.prefix(3).map(\.id)
        }
        players[w.from].discards.removeAll { $0.id == w.tile.id }
        discardOrder?.removeAll { $0 == w.tile.id }
        var tiles = players[seat].hand.filter { handIDs.contains($0.id) }
        players[seat].hand.removeAll { handIDs.contains($0.id) }
        tiles.append(w.tile)
        tiles.sort { ($0.face, $0.id) < ($1.face, $1.id) }
        let kind: Meld.Kind
        if case .chow = claim { kind = .chow } else { kind = .ofSize(tiles.count) }
        let face = kind == .chow ? tiles[0].face : w.tile.face
        players[seat].melds.append(Meld(kind: kind, tiles: tiles, face: face, concealed: false,
                                        from: w.from, claimedTileID: w.tile.id))
        ev.append(.claimed(seat, kind))
        current = seat
        phase = .turn
        lastDrawnID = nil
        lastDiscard = nil
        lastDiscardSeat = nil
        canDeclare = rules == .american
        if rules.isClassic && kind == .kong {
            kongChain = (kongChain ?? 0) + 1
            draw(seat, replacement: true, &ev)
        }
    }

    private mutating func completeAddKong(_ seat: Seat, _ tile: Tile, _ ev: inout [GameEvent]) {
        guard let mi = players[seat].melds.firstIndex(where: { $0.kind == .pung && $0.face == tile.face }) else { return }
        players[seat].hand.removeAll { $0.id == tile.id }
        players[seat].melds[mi].tiles.append(tile)
        players[seat].melds[mi].kind = .kong
        ev.append(.kong(seat))
        kongChain = (kongChain ?? 0) + 1
        draw(seat, replacement: true, &ev)
    }

    /// Gives `seat` a tile and starts their turn. Flowers are set aside and replaced.
    private mutating func draw(_ seat: Seat, replacement: Bool, _ ev: inout [GameEvent]) {
        current = seat
        var fromBack = replacement
        var afterFlower = false
        if !replacement { kongChain = 0 }
        while true {
            guard !wallIsSpent else {
                phase = .finished
                result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                                    headline: "The wall ran out — no winner", lines: [], points: 0,
                                    payments: [0, 0, 0, 0], cardHandID: nil)
                ev.append(.wallExhausted)
                return
            }
            let t = fromBack ? wall.removeFirst() : wall.removeLast()
            if fromBack { replacementsDrawn = (replacementsDrawn ?? 0) + 1 }
            if rules.isClassic && t.face.isFlower {
                players[seat].flowers.append(t)
                ev.append(.flower(seat))
                fromBack = true
                afterFlower = true
                continue
            }
            players[seat].hand.append(t)
            lastDrawnID = t.id
            break
        }
        drewAfterFlower = afterFlower
        drewReplacement = replacement
        canDeclare = true
        phase = .turn
        ev.append(.drew(seat))
    }

    private mutating func finishWin(_ seat: Seat, claimed: Tile?, loser: Seat?, rob: Bool, _ ev: inout [GameEvent]) {
        var lines: [ScoreLine] = []
        var payments = [0, 0, 0, 0]
        var points = 0
        var headline = ""
        var cardHandID: Int?
        let others = (0..<4).filter { $0 != seat }
        switch rules {
        case .chinese:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            points = score.total
            lines = score.lines
            for o in others {
                // Everyone pays the basic 8; that part is the same under relaxed scoring.
                let pay = ChineseScorer.minimumPoints + (loser == nil || loser == o ? points : 0)
                payments[o] -= pay
                payments[seat] += pay
            }
            headline = "\(points) points"
        case .hongKong:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            points = score.points
            lines = score.lines
            // The faan table gives what a self-drawn hand collects from each player. The
            // player who throws the winning tile pays twice that, and pays alone, which keeps
            // a self-drawn hand worth one and a half times a claimed one.
            let base = HongKongScorer.basePoints(faan: points)
            for o in others {
                let pay = loser == nil ? base : (loser == o ? 2 * base : 0)
                payments[o] -= pay
                payments[seat] += pay
            }
            headline = "\(points) faan"
        case .taiwanese:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            points = score.points
            lines = score.lines
            // Each payer owes the base and one for each tai. The dealer's tai are already in
            // the hand when the dealer wins; when someone else wins, only the dealer pays them.
            let dealerTai = TaiwaneseScorer.dealerTai(streak: dealerStreak ?? 0)
            for o in others where loser == nil || loser == o {
                let pay = TaiwaneseScorer.base + points + (o == dealer && seat != dealer ? dealerTai : 0)
                payments[o] -= pay
                payments[seat] += pay
            }
            if seat != dealer && (loser == nil || loser == dealer) {
                lines.append(ScoreLine(name: "Paid by the dealer as well", detail: "莊家", points: dealerTai))
            }
            headline = "\(points) tai"
        case .american:
            let match = americanMatch(for: seat, claimed: claimed)!
            let jokerless = !players[seat].hand.contains { $0.face.isJoker }
                && !players[seat].melds.contains { $0.hasJoker }
                && match.hand.category != Game.card.definition.pairsCategory
            points = match.hand.value * (jokerless ? 2 : 1)
            cardHandID = match.hand.id
            lines = [ScoreLine(name: match.hand.category, detail: match.hand.note, points: match.hand.value)]
            if jokerless { lines.append(ScoreLine(name: "Jokerless", detail: "Hand value doubled", points: match.hand.value)) }
            for o in others {
                let pay = points * (loser == nil || loser == o ? 2 : 1)
                payments[o] -= pay
                payments[seat] += pay
            }
            headline = "\(points)-point hand"
        }
        if let t = claimed, let from = loser {
            players[from].discards.removeAll { $0.id == t.id }
            discardOrder?.removeAll { $0 == t.id }
            players[from].hand.removeAll { $0.id == t.id }
            players[seat].hand.append(t)
            lastDrawnID = t.id
        }
        let winningTile = players[seat].hand.first { $0.id == lastDrawnID }
        result = HandResult(winner: seat, loser: loser, selfDrawn: loser == nil, winningTile: winningTile,
                            headline: headline, lines: lines, points: points, payments: payments,
                            cardHandID: cardHandID)
        claimWindow = nil
        current = seat
        phase = .finished
        ev.append(.won(seat))
    }

    // MARK: Charleston

    private mutating func performCharleston(_ action: Action, _ seat: Seat, _ ev: inout [GameEvent]) throws {
        guard var c = charleston else { throw illegal("no Charleston in progress") }
        switch (c.step, action) {
        case (.vote, .charlestonVote(let yes)):
            guard c.votes[seat] == nil else { throw illegal("already voted") }
            c.votes[seat] = yes
            if c.votes.allSatisfy({ $0 != nil }) {
                c.step = c.votes.allSatisfy { $0 == true } ? .secondLeft : .courtesyOffer
            }
        case (.courtesyOffer, .courtesyOffer(let n)):
            guard (0...3).contains(n), c.offers[seat] == nil else { throw illegal("bad courtesy offer") }
            c.offers[seat] = n
            if c.offers.allSatisfy({ $0 != nil }) {
                for s in 0..<4 { c.agreed[s] = min(c.offers[s]!, c.offers[(s + 2) % 4]!) }
                if c.agreed.allSatisfy({ $0 == 0 }) {
                    endCharleston(&ev)
                    return
                }
                c.step = .courtesyPass
                c.selections = (0..<4).map { c.agreed[$0] == 0 ? [] : nil }
            }
        case (let step, .charlestonPass(let ids)) where step.isPass:
            guard c.selections[seat] == nil else { throw illegal("already passed") }
            let hand = players[seat].hand
            guard Set(ids).count == ids.count,
                  ids.allSatisfy({ id in hand.contains { $0.id == id && !$0.face.isJoker } }) else {
                throw illegal("jokers and tiles you do not hold cannot be passed")
            }
            let required = step == .courtesyPass ? c.agreed[seat] : 3
            guard ids.count == required || (step.allowsBlind && ids.count < 3) else {
                throw illegal("pass exactly \(required) tiles")
            }
            c.selections[seat] = ids
            if c.selections.allSatisfy({ $0 != nil }) {
                charleston = c
                performPass(&ev)
                return
            }
        default:
            throw illegal("not expected at this point of the Charleston")
        }
        charleston = c
    }

    private mutating func performPass(_ ev: inout [GameEvent]) {
        guard var c = charleston else { return }
        let step = c.step
        let d = step.offset
        var own: [[Tile]] = (0..<4).map { s in
            let ids = c.selections[s] ?? []
            let tiles = players[s].hand.filter { ids.contains($0.id) }
            players[s].hand.removeAll { ids.contains($0.id) }
            return tiles
        }
        var received = [[Tile]](repeating: [], count: 4)
        if step.allowsBlind {
            // A blind pass forwards tiles from the incoming pass unseen. Someone has to put three
            // real tiles down first; if nobody did, the fullest pass is topped up at random.
            if !own.contains(where: { $0.count == 3 }) {
                let anchor = (0..<4).max { own[$0].count < own[$1].count }!
                while own[anchor].count < 3,
                      let i = players[anchor].hand.indices.filter({ !players[anchor].hand[$0].face.isJoker }).randomElement(using: &rng) {
                    own[anchor].append(players[anchor].hand.remove(at: i))
                }
            }
            var s = own.firstIndex { $0.count == 3 } ?? 0
            var outgoing = own[s]
            for _ in 0..<4 {
                let t = (s + d) % 4
                var incoming = outgoing
                incoming.shuffle(using: &rng)
                let forward = Array(incoming.prefix(max(0, 3 - own[t].count)))
                received[t] = Array(incoming.dropFirst(forward.count))
                outgoing = own[t] + forward
                s = t
            }
        } else {
            for s in 0..<4 { received[(s + d) % 4] = own[s] }
        }
        for s in 0..<4 { players[s].hand += received[s] }
        ev.append(.charlestonPassed(step))
        switch step {
        case .secondRight:
            c.step = .courtesyOffer
        case .courtesyPass:
            endCharleston(&ev)
            return
        default:
            c.step = Charleston.Step(rawValue: step.rawValue + 1)!
        }
        c.selections = [nil, nil, nil, nil]
        charleston = c
    }

    private mutating func endCharleston(_ ev: inout [GameEvent]) {
        charleston = nil
        phase = .turn
        current = dealer
        canDeclare = true
        ev.append(.charlestonEnded)
    }
}
