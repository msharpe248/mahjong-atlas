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
    /// The least a hand must be worth to go out where the table set the amount (British,
    /// Australian, American), or 0 where it set none. A hand on a sheet or a card that can
    /// never be worth it is out of play, and so is nobody's to aim for or to fish for.
    public var tableMinimum: Int { rules.takesTableMinimum ? max(0, minimumPoints ?? 0) : 0 }
    /// Hands in a row the dealer had kept the deal when this one began, for rules in which
    /// that matters. Set by the match.
    public var dealerStreak: Int?
    /// No more tiles may be drawn: the wall is down to what the rules hold back.
    public var wallIsSpent: Bool { wall.count <= reserve }
    /// Tiles that can still be drawn in turn before the hand is a draw.
    public var tilesToDraw: Int { max(0, wall.count - reserve) }
    /// Tiles at the back of the wall that are not drawn in turn. British: the kong box, which
    /// shrinks as flowers and kongs are replaced from it and is never topped up.
    public var reserve: Int {
        rules == .british ? max(0, BritishScorer.kongBox - (replacementsDrawn ?? 0)) : rules.reserve
    }
    // Riichi. All optional, so that other rule sets' saved games are unaffected.

    /// The dead wall's indicator tiles, set aside at the deal, in pairs: a dora indicator and
    /// the ura-dora indicator beneath it.
    public private(set) var indicators: [Tile]?
    /// Each seat's riichi declaration.
    public private(set) var riichi: [RiichiState]?
    /// Every tile each seat has thrown, including ones since claimed by someone else.
    private var thrown: [[TileFace]]?
    /// Seats that let a tile they could have won on go by. They cannot win on a discard until
    /// they next draw, or for the rest of the hand once they have declared riichi.
    private var missed: [Bool]?
    /// Counters on the table from earlier hands (each adds 300 to a win), and riichi stakes
    /// left unclaimed from earlier hands. Set by the match.
    public var honba: Int?
    public var sticks: Int?
    /// Each seat's score when the hand began, set by the match: riichi needs 1,000 to stake.
    public var bank: [Int]?
    /// The tiles the player who has just called may not discard this turn (see `TurnOptions`).
    private var barred: [TileFace]?

    // Sichuan. All optional, so that other rule sets' saved games are unaffected.

    /// The suit each seat has given up for the hand, once chosen.
    public private(set) var voided: [Suit?]?
    /// The seats that have already won, in order. They take no further part in the hand.
    public private(set) var wonSeats: [Seat]?
    /// Points that have changed hands so far this hand (kongs and wins are paid at once).
    public private(set) var ledger: [Int]?
    private struct KongPayment: Codable, Sendable {
        var to: Seat
        var payers: [Seat]
        var each: Int
    }
    /// Kong payments made, in case they have to be handed back at the end.
    private var kongMoney: [KongPayment]?
    private var winRecords: [OtherWinner]?
    /// The last discard was thrown straight after a kong.
    private var thrownAfterKong: Bool?

    // Filipino. All optional again.

    /// The tile turned up after the deal, where the joker is played: every tile like it is wild.
    public private(set) var wildFace: TileFace?
    /// Whether this tile can stand for another: a joker, or a copy of the tile turned up.
    public func isWild(_ tile: Tile) -> Bool {
        tile.face.isJoker || (wildFace != nil && tile.face == wildFace) || (rules == .indian && tile.face.isFlower)
            || (rules == .vietnamese && tile.face.isLimitedJoker)
    }
    /// A tile as the scorers see it: a wild tile is a joker. The Vietnamese jokers keep their
    /// own faces, since each stands for something different.
    func scoringFace(_ tile: Tile) -> TileFace {
        rules != .vietnamese && isWild(tile) ? .joker : tile.face
    }
    /// A player's tiles as the scorers see them, with wild tiles as jokers.
    func handFaces(_ seat: Seat, without id: Int? = nil) -> [TileFace] {
        players[seat].hand.filter { $0.id != id }.map(scoringFace)
    }

    /// The two dice rolled for the hand, where a double doubles every payment in it.
    public private(set) var dice: [Int]?
    /// What every payment in the hand is multiplied by: 2 after a roll of doubles.
    public var payoutMultiplier: Int?

    /// Set aside and replaced when drawn. In the Filipino game that is every wind and dragon
    /// as well as the flowers, which leaves only the three suits to play with.
    /// In the Indian game nothing is: the flowers and seasons are jokers, and stay in the hand.
    public func isBonusTile(_ face: TileFace) -> Bool {
        rules != .indian && (face.isBonus || (rules == .filipino && face.isHonor))
    }

    // British. All optional again.

    /// The hand is a goulash: four jokers stand for any tile, three tiles are exchanged
    /// across, right and left before play, and there are no chows.
    public private(set) var goulash: Bool?
    public var isGoulash: Bool { goulash == true }
    /// The seats that are one tile from going out, which they have to say. Indian: the seats
    /// that are fishing.
    public private(set) var calling: [Bool]?
    /// Australian: the hands on the sheet each seat has already gone out with in this match,
    /// which they cannot use again. The match fills it in when it deals.
    public var crossedOff: [[Int]]?
    public func crossed(_ seat: Seat) -> Set<Int> { Set(crossedOff?[seat] ?? []) }
    /// The hands added to this game from hand lists, in order, and where the game's own hands
    /// sit among them. Nil is the game as it comes.
    public private(set) var handChoice: HandChoice?
    /// Australian: hands score their own values, and a hand with none of its own scores this.
    /// Nil is the festival count, in which every hand is worth the same.
    public private(set) var plainHandValue: Int?
    /// Indian: the player to move has just taken a joker back from a set on the table, and
    /// may go out if that finished the hand.
    private var jokerTaken: Bool?
    /// Ready since the first discard and unchanged since: the original call.
    private var steady: [Bool]?
    private var thrownCount: [Int]?

    // Singaporean. All optional again.

    /// Tiles thrown since each seat last drew or called, which that seat may not win or pung on.
    private var letGo: [[Int]]?
    /// The tile each seat discarded last, which it may not chow straight back.
    private var lastThrown: [Int?]?
    /// The player who must pay for everyone if this seat wins by self-draw or on their discard.
    public private(set) var payAll: [Seat?]?
    /// What has been paid on the spot this hand, for kongs and bonus tiles.
    public private(set) var sidePaid: [SidePayment]?
    private var kongDeclared: Bool?

    // Vietnamese. All optional again.

    /// How the match is set up: the sets of jokers in play, and what the extras are worth.
    public private(set) var vietnamese: VietnameseSetup?
    /// The jokers each seat has set aside as bonus tiles.
    public private(set) var asideJokers: [[AsideJoker]]?
    private var asideBatch: Int?
    /// The flowers and jokers each seat has thrown without anyone going out on them.
    public private(set) var thrownSpecial: [[TileFace]]?
    /// Before play: the seats that have finished setting jokers aside, and the tile the dealer
    /// drew last, which is their first draw.
    private var openingDone: [Bool]?
    private var firstDrawID: Int?
    /// Tiles each seat let go by that it could have called for a pung, or gone out on. It may
    /// not call a tile like it for that again until it has drawn and discarded.
    private var missedPung: [[Int]]?
    private var missedWin: [[Int]]?
    /// Hands each seat had won in a row when this one began. Set by the match.
    public var winStreaks: [Int]?
    /// The set on the table a joker is being pushed out of, while others may go out on the tile.
    private var bouncing: Int?
    /// The player to move began the turn by calling a tile, not by drawing.
    private var calledThisTurn: Bool?
    /// A set made by calling a tile that was dangerous to throw: who threw it, and whether
    /// they had nothing safer.
    private struct Feed: Codable, Sendable {
        var to: Seat
        var meld: Int
        var from: Seat
        var forced: Bool
    }
    private var feeds: [Feed]?

    // The breakdown of the hand. Optional, so that games saved before it was kept still load.

    /// Every payment made so far in this hand, one by one, with what it was for.
    private var paidSoFar: [Transfer]?
    /// The hands already scored: the winners', and the losers' where the rules score them.
    private var sheetsSoFar: [HandSheet]?

    public func hasWon(_ seat: Seat) -> Bool { wonSeats?.contains(seat) == true }

    /// The next seat in turn after `seat` that is still playing.
    private func next(after seat: Seat) -> Seat {
        for k in 1...4 where !hasWon((seat + k) % 4) { return (seat + k) % 4 }
        return (seat + 1) % 4
    }

    /// The optional rules this hand is played with.
    public private(set) var houseRules: [HouseRule]?
    public func plays(_ rule: HouseRule) -> Bool { houseRules?.contains(rule) == true }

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
    /// Every action taken so far, in order: with the game as it was dealt, enough to play the
    /// hand over again. Nil for a game saved before this was kept.
    public private(set) var moves: [Move]?
    var rng: SeededRNG

    public static var card: AmericanCard { .standard }
    /// American: the card this game is played from: the game's own, with any added hands.
    public var card: AmericanCard { rules == .american ? HandCache.shared.card(handChoice, atLeast: tableMinimum) : .standard }
    /// American: the card with the lines a minimum has put out of play still on it.
    var wholeCard: AmericanCard { rules == .american ? handChoice?.playedCard() ?? .standard : .standard }

    public init(rules: RuleSet, dealer: Seat = 0, prevalentWind: Wind = .east, seed: UInt64, charleston: Bool = true,
                houseRules: [HouseRule] = [], goulash: Bool = false, vietnamese: VietnameseSetup? = nil,
                added: HandChoice? = nil, plainHandValue: Int? = nil) {
        self.rules = rules
        self.handChoice = added?.isEmpty == false ? added : nil
        self.plainHandValue = rules == .australian ? plainHandValue : nil
        self.goulash = goulash && (rules == .british || rules == .australian) ? true : nil
        self.houseRules = houseRules.isEmpty ? nil : houseRules
        self.dealer = dealer
        self.prevalentWind = prevalentWind
        self.current = dealer
        var rng = SeededRNG(seed: seed)
        var tiles = rules.makeTiles(redFives: rules == .riichi && houseRules.contains(.redFives))
        if rules == .vietnamese {
            let setup = vietnamese ?? VietnameseSetup()
            self.vietnamese = setup
            tiles += RuleSet.vietnameseJokers(sets: setup.sets, honorFor: setup.honorJoker, firstID: tiles.count)
        }
        // Indian, without jokers: the flowers and seasons stay in the box.
        if rules == .indian && houseRules.contains(.indianNoJokers) { tiles.removeAll { $0.face.isFlower } }
        if goulash && rules == .british { tiles += (0..<4).map { Tile(id: tiles.count + $0, face: .joker) } }
        tiles.shuffle(using: &rng)
        var players = [PlayerState](repeating: PlayerState(), count: 4)
        for _ in 0..<rules.handSize {
            for s in 0..<4 { players[(dealer + s) % 4].hand.append(tiles.removeLast()) }
        }
        self.players = players
        self.wall = tiles
        self.rng = rng
        self.moves = []
        start(charleston: charleston)
        closeHand()
    }

    /// Builds a hand from explicit tiles, for tests and puzzles. `hands` are in seat order and the
    /// dealer's hand should hold 13 tiles (Chinese) or 14 (American).
    public init(rules: RuleSet, hands: [[TileFace]], wall: [TileFace], dealer: Seat = 0,
                prevalentWind: Wind = .east, charleston: Bool = false, houseRules: [HouseRule] = [], goulash: Bool = false,
                vietnamese: VietnameseSetup? = nil, added: HandChoice? = nil, plainHandValue: Int? = nil) {
        self.rules = rules
        self.handChoice = added?.isEmpty == false ? added : nil
        self.plainHandValue = rules == .australian ? plainHandValue : nil
        self.goulash = goulash && (rules == .british || rules == .australian) ? true : nil
        self.houseRules = houseRules.isEmpty ? nil : houseRules
        self.dealer = dealer
        self.prevalentWind = prevalentWind
        self.current = dealer
        if rules == .vietnamese { self.vietnamese = vietnamese ?? VietnameseSetup() }
        var nextID = 0
        // Vietnamese: each further copy of a joker has the next frame.
        var copies: [TileFace: Int] = [:]
        func make(_ faces: [TileFace]) -> [Tile] {
            faces.map { f in
                defer { nextID += 1 }
                guard f.index >= 55 else { return Tile(id: nextID, face: f) }
                defer { copies[f, default: 0] += 1 }
                return Tile(id: nextID, face: f, frame: copies[f, default: 0])
            }
        }
        self.players = hands.map { PlayerState(hand: make($0)) }
        self.wall = make(wall)
        self.rng = SeededRNG(seed: 1)
        self.moves = []
        start(charleston: charleston, dealerHasExtraTile: true)
        closeHand()
    }

    private mutating func start(charleston: Bool, dealerHasExtraTile: Bool = false) {
        if rules == .vietnamese {
            startVietnamese()
            return
        }
        switch rules {
        case .chinese, .hongKong, .taiwanese, .riichi, .sichuan, .singaporean, .vietnamese, .british, .filipino, .indian, .australian:
            if rules == .filipino {
                ledger = [0, 0, 0, 0]
                sidePaid = []
                if plays(.doubleDice) {
                    let roll = [Int.random(in: 1...6, using: &rng), Int.random(in: 1...6, using: &rng)]
                    dice = roll
                    payoutMultiplier = roll[0] == roll[1] ? 2 : 1
                }
            }
            if rules == .indian || rules == .australian { calling = [false, false, false, false] }
            if rules == .british {
                calling = [false, false, false, false]
                steady = [false, false, false, false]
                thrownCount = [0, 0, 0, 0]
            }
            if rules == .singaporean {
                ledger = [0, 0, 0, 0]
                letGo = [[], [], [], []]
                lastThrown = [nil, nil, nil, nil]
                payAll = [nil, nil, nil, nil]
                sidePaid = []
                kongDeclared = false
            }
            if rules == .sichuan {
                voided = [nil, nil, nil, nil]
                wonSeats = []
                ledger = [0, 0, 0, 0]
                kongMoney = []
                winRecords = []
            }
            if rules == .riichi {
                // The dead wall: four replacement tiles stay at the back of the wall, and the
                // ten indicator tiles behind them are set aside.
                riichi = [RiichiState](repeating: RiichiState(), count: 4)
                thrown = [[], [], [], []]
                missed = [false, false, false, false]
                if wall.count >= 14 + 4 {
                    indicators = Array(wall[4..<14])
                    wall.removeSubrange(4..<14)
                } else {
                    indicators = []
                }
            }
            if rules == .taiwanese {
                // A ready hand may be declared with the first discard, which then locks it.
                riichi = [RiichiState](repeating: RiichiState(), count: 4)
                thrown = [[], [], [], []]
            }
            for s in 0..<4 {
                let seat = (dealer + s) % 4
                while let i = players[seat].hand.firstIndex(where: { isBonusTile($0.face) }), !wall.isEmpty {
                    players[seat].flowers.append(players[seat].hand.remove(at: i))
                    players[seat].hand.append(wall.removeFirst())
                    replacementsDrawn = (replacementsDrawn ?? 0) + 1
                }
            }
            var events: [GameEvent] = []
            // Singaporean: a pair of bonus tiles in the deal is paid double.
            for s in 0..<4 { payBonuses((dealer + s) % 4, initial: true, &events) }
            if rules == .filipino {
                // A hand dealt no flowers at all is paid for at once; so is a thirteenth flower.
                for s in 0..<4 where players[(dealer + s) % 4].flowers.isEmpty {
                    sidePay((dealer + s) % 4, FilipinoBonus.noFlowers.value, FilipinoBonus.noFlowers.name, &events)
                }
                for s in 0..<4 { payThirteenFlowers((dealer + s) % 4, &events) }
                // The joker: the first suit tile from the back of the wall is turned up.
                if plays(.filipinoJoker) { wildFace = wall.first { $0.face.isSuited }?.face }
            }
            if settleFlowerWin(&events) { return }
            if settlePopEye(&events) { return }
            draw(dealer, replacement: false, &events)
            // Before anything is played, everyone names the suit they will do without.
            if rules == .sichuan && phase == .turn { phase = .voiding }
            // A goulash starts with three exchanges of three tiles.
            if isGoulash && phase == .turn {
                phase = .charleston
                self.charleston = Charleston(step: .firstAcross, goulash: true)
            }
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
        case .voiding: return (0..<4).filter { voided?[$0] == nil }
        case .turn, .opening: return [current]
        case .claims, .robKong: return claimWindow?.pending ?? []
        case .finished: return []
        }
    }

    /// Every discard still on the table as one pile, oldest first, whoever threw it.
    /// Every tile in play: the wall plus everything the players hold, have exposed or thrown.
    public var tileCount: Int {
        wall.count + (indicators?.count ?? 0)
            + players.reduce(0) { $0 + $1.hand.count + $1.flowers.count + $1.discards.count + $1.melds.reduce(0) { $0 + $1.tiles.count } }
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
        return card.winningHand(counts: counts, jokers: jokers, exposures: exposures(of: seat))
    }

    // MARK: Riichi

    private var kongsMade: Int { players.reduce(0) { $0 + $1.melds.filter { $0.kind == .kong }.count } }

    /// The dora indicators showing: one, and one more for every kong.
    public var doraIndicators: [TileFace] {
        guard let all = indicators else { return [] }
        return stride(from: 0, to: all.count, by: 2).prefix(1 + kongsMade).map { all[$0].face }
    }

    /// The indicators beneath them, which count only for a player who wins after riichi.
    public var uraIndicators: [TileFace] {
        guard let all = indicators else { return [] }
        return stride(from: 1, to: all.count, by: 2).prefix(1 + kongsMade).map { all[$0].face }
    }

    public func hasDeclaredRiichi(_ seat: Seat) -> Bool { riichi?[seat].declared == true }

    /// The tiles that would complete `seat`'s hand in shape, whatever it would score.
    public func waitingFaces(for seat: Seat) -> [TileFace] {
        let p = players[seat]
        guard p.hand.count % 3 == 1 else { return [] }
        // Vietnamese: a hand that has thrown its way to a win goes out on any suit tile.
        if rules == .vietnamese, canWinByDiscarding(seat) { return (0..<27).map(TileFace.init(index:)) }
        return winningFaces(handFaces(seat).counts34, melds: p.melds.count, chows: chows(of: seat), jokers: jokers(of: seat), seat: seat)
            .map(TileFace.init(index:))
    }

    /// The wild tiles in `seat`'s hand (a British goulash).
    func jokers(of seat: Seat) -> Int {
        isGoulash || wildFace != nil || rules == .indian || rules == .vietnamese ? players[seat].hand.filter(isWild).count : 0
    }

    /// The tiles `seat` could put with a claimed `face`: that tile, then jokers in a goulash.
    private func matching(_ face: TileFace, in seat: Seat) -> [Tile] {
        let hand = players[seat].hand
        return hand.filter { $0.face == face && !isWild($0) } + hand.filter(isWild)
    }

    /// How many of `seat`'s sets on the table are chows. British rules allow one in a hand.
    func chows(of seat: Seat) -> Int { players[seat].melds.filter { $0.kind == .chow }.count }

    /// Riichi: `seat` cannot win on a discard, because one of the tiles it is waiting for is
    /// among its own discards, or because it let a winning tile go by.
    public func isFuriten(_ seat: Seat) -> Bool {
        guard rules == .riichi else { return false }
        if missed?[seat] == true { return true }
        let own = Set(thrown?[seat] ?? [])
        return waitingFaces(for: seat).contains(where: own.contains)
    }

    private func doraCount(_ faces: [TileFace], _ shown: [TileFace]) -> Int {
        shown.map(RiichiScorer.dora(for:)).reduce(0) { n, dora in n + faces.filter { $0 == dora }.count }
    }

    /// Anyone waiting for this tile who does not win on it has let a winning tile go by.
    private mutating func noteMissedWins(on tile: Tile, from: Seat, winner: Seat?) {
        guard rules == .riichi else { return }
        for s in 0..<4 where s != from && s != winner {
            if waitingFaces(for: s).contains(tile.face) { missed?[s] = true }
        }
    }

    /// A call of any kind ends everyone's chance of ippatsu.
    private mutating func endIppatsu() {
        guard riichi != nil else { return }
        for s in 0..<4 { riichi?[s].ippatsu = false }
    }

    // MARK: Scoring (every rule set except American)

    func sets(of seat: Seat) -> [ChineseMeld] {
        players[seat].melds.map {
            ChineseMeld($0.kind == .chow ? .chow : $0.kind == .pung ? .pung : .kong, $0.face, concealed: $0.concealed)
        }
    }

    /// The facts about a finished or imagined hand that the scorers need.
    private func win(for seat: Seat, concealed: [TileFace], winning: TileFace, selfDrawn: Bool, claimed: Tile? = nil, without: Int? = nil) -> ChineseWin {
        let p = players[seat]
        var w = ChineseWin(concealed: concealed, melds: sets(of: seat), winningTile: winning, selfDrawn: selfDrawn,
                           seatWind: seatWind(seat), prevalentWind: prevalentWind, flowers: p.flowers.count)
        w.flowerTiles = p.flowers.map(\.face)
        w.isDealer = seat == dealer
        w.dealerStreak = dealerStreak ?? 0
        w.allowsSevenPairs = plays(.sevenPairs) || plays(.singaporeSevenPairs)
        w.isOriginalCall = steady?[seat] == true
        w.noChows = isGoulash
        w.isQuickWin = rules == .filipino && (discardsMade ?? 0) <= 5
        w.voidSuit = voided?[seat] ?? nil
        w.crossedOff = crossed(seat)
        if rules == .riichi {
            let all = concealed + p.melds.flatMap { $0.tiles.map(\.face) }
            // Each red five the player actually holds is a dora as well.
            let held = p.hand.filter { $0.id != without } + p.melds.flatMap(\.tiles) + [claimed].compactMap { $0 }
            w.dora = doraCount(all, doraIndicators) + held.filter(\.isRed).count
        }
        if let state = riichi?[seat], state.declared {
            w.isRiichi = true
            w.isDoubleRiichi = state.double
            w.isIppatsu = state.ippatsu
        }
        if rules == .vietnamese {
            var v = VietnameseHand()
            v.setup = vietnamese ?? VietnameseSetup()
            v.options = Set(houseRules ?? [])
            v.meldJokers = p.melds.map { $0.tiles.filter(isWild).count }
            v.meldCalled = p.melds.map { $0.from != nil }
            let own = p.hand.filter { $0.id != without } + p.melds.flatMap(\.tiles) + [claimed].compactMap { $0 }
            v.held = own.filter(\.face.isLimitedJoker).map { JokerTile($0.face, frame: $0.frame ?? 0) }
            v.aside = asideJokers?[seat] ?? []
            v.bigFlowers = p.flowers.filter(\.face.isBigFlower).map { $0.frame ?? 0 }
            v.thrown = thrownSpecial?[seat] ?? []
            v.winStreak = winStreaks?[seat] ?? 0
            v.isManly = selfDrawn && seat != dealer && p.melds.isEmpty && (thrown?[seat].isEmpty ?? true)
            w.flowerTiles = p.flowers.map(\.face).filter(\.isFlower)
            w.vietnamese = v
        }
        return w
    }

    /// Scores a hand under the rules of this game. Nil if the tiles are not a complete hand.
    /// Where hands have been added to a game with no sheet of its own, the tiles may be one of
    /// those instead, worth the amount its set gives; if the game's own rules count the tiles
    /// as a hand too, the larger amount stands.
    func score(_ win: ChineseWin) -> HandScore? {
        let usual = usualScore(win)
        guard let added = addedScore(win) else { return usual }
        guard let usual else { return added }
        if rules == .riichi {
            let a = RiichiScorer.basicPoints(han: added.total, fu: added.fu, yakuman: added.yakuman)
            let u = RiichiScorer.basicPoints(han: usual.total, fu: usual.fu, yakuman: usual.yakuman)
            return a > u ? added : usual
        }
        return added.total > usual.total ? added : usual
    }

    /// What an added hand makes of these tiles. Jokers and other wild tiles do not stand in
    /// for the tiles of an added hand.
    private func addedScore(_ win: ChineseWin) -> HandScore? {
        guard handChoice != nil, rules != .australian else { return nil }
        let added = addedHands
        guard !added.isEmpty, !win.concealed.contains(where: { $0.index >= TileFace.playableCount }) else { return nil }
        if let gone = win.voidSuit, win.concealed.contains(where: { $0.suit == gone }) { return nil }
        guard let hand = AustralianScorer.made(win.concealed.counts34, melds: win.melds, sheet: added, seat: win.seatWind,
                                               selfDrawn: win.selfDrawn, valued: true),
              let value = hand.value else { return nil }
        let claimed = win.melds.contains { !($0.kind == .kong && $0.concealed) }
        let worth = value.won(exposed: claimed)
        var score = HandScore(lines: [ScoreLine(name: hand.name, detail: "an added hand, from \(hand.section)", points: worth)], points: worth)
        if rules == .riichi {
            // Counted at thirty fu; thirteen han or more is a yakuman.
            score.fu = 30
            score.yakuman = worth / 13
        }
        return score
    }

    /// The added hand `seat`'s tiles are one tile from that gives most for being left there,
    /// under the rules where a loser scores for it.
    func addedFishing(for seat: Seat, without id: Int? = nil) -> (points: Int, name: String)? {
        guard handChoice != nil else { return nil }
        let faces = players[seat].hand.filter { $0.id != id }.map(\.face)
        guard !faces.contains(where: { $0.index >= TileFace.playableCount }) else { return nil }
        let melds = sets(of: seat)
        let claimed = melds.contains { !($0.kind == .kong && $0.concealed) }
        var best: (points: Int, name: String)?
        for hand in addedHands {
            guard let value = hand.value,
                  AustralianScorer.distance(hand, counts: faces.counts34, melds: melds, seat: seatWind(seat)) == 1 else { continue }
            let worth = value.fished(exposed: claimed) ?? value.won(exposed: claimed) * 2 / 5
            if worth > (best?.points ?? -1) { best = (worth, hand.name) }
        }
        return best
    }

    private func usualScore(_ win: ChineseWin) -> HandScore? {
        switch rules {
        case .chinese: ChineseScorer.score(win).map(HandScore.init)
        case .hongKong: HongKongScorer.score(win)
        case .taiwanese: TaiwaneseScorer.score(win)
        case .riichi: RiichiScorer.score(win)
        case .sichuan: SichuanScorer.score(win)
        case .singaporean: SingaporeScorer.score(win)
        case .vietnamese: VietnameseScorer.score(win)
        case .british: BritishScorer.score(win)
        case .filipino: FilipinoScorer.score(win)
        case .indian: IndianScorer.score(win)
        case .australian: AustralianScorer.score(win, sheet: sheet, plain: plainHandValue)
        case .american: nil
        }
    }

    /// Whether concealed tiles with these counts, beside `melds` sets already made, are a
    /// complete hand in shape, whatever it would score.
    /// `sets` are the sets on the table and `seat` whose hand it is, for the rules where a
    /// complete hand depends on them (Australian).
    /// `wild` are the Vietnamese jokers held: left out, they are taken from `seat`'s hand.
    func isCompleteShape(_ counts: [Int], melds: Int, chows: Int = 0, jokers: Int = 0, sets: [ChineseMeld]? = nil, seat: Seat? = nil,
                         wild: [LimitedJoker]? = nil) -> Bool {
        // A hand added to a game with no sheet of its own: complete if the tiles make it. The
        // sets on the table have to be known, and no joker can stand in.
        if handChoice != nil, rules != .australian, rules != .american, jokers == 0,
           let known = sets ?? seat.map(self.sets(of:)) ?? (melds == 0 ? [] : nil),
           AustralianScorer.isWinningShape(counts, melds: known, sheet: addedHands, seat: seat.map(seatWind) ?? .east) {
            return true
        }
        return usualShape(counts, melds: melds, chows: chows, jokers: jokers, sets: sets, seat: seat, wild: wild)
    }

    private func usualShape(_ counts: [Int], melds: Int, chows: Int, jokers: Int, sets: [ChineseMeld]?, seat: Seat?, wild: [LimitedJoker]?) -> Bool {
        switch rules {
        case .vietnamese:
            VietnameseScorer.isWinningShape(counts, melds: melds, wild: wild ?? seat.map(limitedJokers(of:)) ?? [],
                                            sevenPairs: plays(.vietnameseSevenPairs) && vietnamese?.isModern != true)
        case .british: BritishScorer.isWinningShape(counts, melds: melds, chows: chows, noChows: isGoulash, jokers: jokers)
        case .chinese: ChineseScorer.isWinningShape(counts, melds: melds)
        case .hongKong: HongKongScorer.isWinningShape(counts, melds: melds, sevenPairs: plays(.sevenPairs))
        case .taiwanese: TaiwaneseScorer.isWinningShape(counts, melds: melds)
        case .riichi: RiichiScorer.isWinningShape(counts, melds: melds)
        case .sichuan: SichuanScorer.isWinningShape(counts, melds: melds)
        case .singaporean: SingaporeScorer.isWinningShape(counts, melds: melds, sevenPairs: plays(.singaporeSevenPairs))
        case .filipino: FilipinoScorer.isWinningShape(counts, melds: melds, jokers: jokers)
        case .indian: IndianScorer.isWinningShape(counts, melds: melds, jokers: jokers)
        case .australian:
            AustralianScorer.isWinningShape(counts, melds: sets ?? seat.map(self.sets(of:)) ?? [], crossed: seat.map(crossed) ?? [],
                                            sheet: sheet, seat: seat.map(seatWind) ?? .east)
        case .american: false
        }
    }

    /// The face indices that would complete a hand of `3n + 1` concealed tiles.
    func winningFaces(_ counts: [Int], melds: Int, chows: Int = 0, jokers: Int = 0, sets: [ChineseMeld]? = nil, seat: Seat? = nil,
                      wild: [LimitedJoker]? = nil) -> [Int] {
        var c = counts
        var out: [Int] = []
        for t in 0..<TileFace.playableCount where c[t] < 4 {
            c[t] += 1
            if isCompleteShape(c, melds: melds, chows: chows, jokers: jokers, sets: sets, seat: seat, wild: wild) { out.append(t) }
            c[t] -= 1
        }
        return out
    }

    /// What `seat`'s tiles would score if `face` completed them, for a computer player
    /// weighing its chances. `counts` are its concealed tiles without the winning one.
    func score(completing counts: [Int], melds: [ChineseMeld], with face: TileFace, for seat: Seat) -> HandScore? {
        var faces: [TileFace] = []
        for i in 0..<TileFace.playableCount { faces += Array(repeating: TileFace(index: i), count: counts[i]) }
        // The Vietnamese jokers go in as themselves: each stands for something different.
        faces += rules == .vietnamese ? limitedJokers(of: seat).map(TileFace.joker) : [TileFace](repeating: .joker, count: jokers(of: seat))
        var w = win(for: seat, concealed: faces + [face], winning: face, selfDrawn: false)
        w.melds = melds
        // A concealed ready hand can always declare riichi, which is a yaku in itself.
        if rules == .riichi && melds.allSatisfy(\.concealed) { w.isRiichi = true }
        return score(w)
    }

    /// The tiles that would complete `seat`'s hand and what each would score, lowest tile
    /// first. The hand must be waiting: one tile short of complete. Pass `discarding` on the
    /// player's own turn to ask what they would be waiting for after throwing that tile.
    public func waits(for seat: Seat, discarding id: Int? = nil) -> [HandWait] {
        guard rules.isClassic else { return [] }
        let p = players[seat]
        let faces = handFaces(seat, without: id)
        guard faces.count % 3 == 1, !faces.contains(where: isBonusTile) else { return [] }
        let counts = faces.counts34
        return winningFaces(counts, melds: p.melds.count, chows: chows(of: seat), jokers: faces.filter(\.isJoker).count, seat: seat,
                            wild: faces.compactMap(\.limitedJoker)).compactMap { index in
            let face = TileFace(index: index)
            let seen = visibleCount(of: face)
            func points(selfDrawn: Bool) -> Int? {
                var w = win(for: seat, concealed: faces + [face], winning: face, selfDrawn: selfDrawn, without: id)
                w.isFourthTile = seen == 3
                return score(w)?.points
            }
            // An added hand may be one that must be finished from the wall: it has no worth on a discard.
            guard let drawn = points(selfDrawn: true) else { return nil }
            let claimed = points(selfDrawn: false)
            guard claimed != nil || handChoice != nil else { return nil }
            return HandWait(face: face, onDiscard: claimed ?? 0, selfDrawn: drawn, unseen: max(0, 4 - seen - counts[index]))
        }
    }

    /// The most the tiles `seat` holds could score as a finished hand, whichever of them had
    /// been the winning tile, or `nil` if they do not make a complete hand. This is for
    /// explaining why a hand that looks complete cannot go out, not for scoring a win.
    public func valueAsHeld(for seat: Seat) -> HandScore? {
        guard rules.isClassic else { return nil }
        let faces = handFaces(seat)
        return Set(faces).compactMap { face in
            score(win(for: seat, concealed: faces, winning: face, selfDrawn: false))
        }.max { $0.points < $1.points }
    }

    /// The score `seat` would get by winning now: on `claimed` if given, otherwise on the tile
    /// just drawn.
    public func handScore(for seat: Seat, claimed: Tile? = nil, robbing: Bool = false, revealUra: Bool = false) -> HandScore? {
        guard rules.isClassic else { return nil }
        let p = players[seat]
        var faces = handFaces(seat)
        let winning: TileFace
        if let t = claimed {
            // Vietnamese: a flower that is thrown can be gone out on as an Anything Joker.
            let face = rules == .vietnamese && isBonusTile(t.face) ? TileFace.joker(.anything) : t.face
            faces.append(face)
            winning = face
        } else {
            // Indian: after taking a joker back, any tile left will do as the last one.
            let drawn = p.hand.first { $0.id == lastDrawnID } ?? (jokerTaken == true || rules == .vietnamese ? p.hand.last : nil)
            guard let t = drawn else { return nil }
            winning = scoringFace(t)
        }
        let selfDrawn = claimed == nil
        let visible = visibleCount(of: winning)
        var w = win(for: seat, concealed: faces, winning: winning, selfDrawn: selfDrawn, claimed: claimed)
        w.isLastTile = wallIsSpent
        w.isReplacement = drewReplacement && selfDrawn
        w.isRobbingKong = robbing
        w.isFourthTile = !robbing && visible == (selfDrawn ? 3 : 4)
        w.isFlowerReplacement = selfDrawn && drewAfterFlower == true
        w.isKongDiscard = !selfDrawn && !robbing && thrownAfterKong == true
        w.isDoubleKong = selfDrawn && drewReplacement && (kongChain ?? 0) >= 2
        // Nothing has been claimed or declared, and the dealer has not yet finished a turn.
        let untouched = players.allSatisfy(\.melds.isEmpty)
        w.isHeavenly = selfDrawn && seat == dealer && untouched && (discardsMade ?? 0) == 0
        w.isEarthly = !selfDrawn && !robbing && untouched && (discardsMade ?? 0) == 1 && lastDiscardSeat == dealer
        if rules == .riichi {
            // Here the blessing of earth is a non-dealer's win on their own first draw.
            w.isEarthly = selfDrawn && seat != dealer && untouched && (thrown?[seat].isEmpty ?? true)
            // The ura dora stay hidden until someone who declared riichi actually wins.
            if revealUra && w.isRiichi {
                let all = faces + p.melds.flatMap { $0.tiles.map(\.face) }
                w.uraDora = doraCount(all, uraIndicators)
            }
        }
        return score(w)
    }

    /// What the current player may do besides discarding. Nil if it is not `seat`'s turn.
    public func turnOptions(for seat: Seat) -> TurnOptions? {
        guard phase == .turn, seat == current else { return nil }
        var o = TurnOptions()
        let hand = players[seat].hand
        switch rules {
        case .vietnamese:
            return vietnameseTurnOptions(seat)
        case .chinese, .hongKong, .taiwanese, .riichi, .sichuan, .singaporean, .british, .filipino, .indian, .australian:
            if hasDeclaredRiichi(seat) {
                // The hand is locked: win, or throw the tile just drawn.
                o.mustDiscard = lastDrawnID
                if canDeclare { o.canWin = handScore(for: seat).map(canGoOut) ?? false }
                // A concealed kong is still allowed with the tile just drawn, as long as it
                // leaves the hand waiting for exactly the same tiles.
                if canDeclare, !wallIsSpent, let id = lastDrawnID, let face = hand.first(where: { $0.id == id })?.face {
                    var counts = hand.map(\.face).counts34
                    if counts[face.index] == 4 {
                        let melds = players[seat].melds.count
                        counts[face.index] = 3
                        let before = winningFaces(counts, melds: melds)
                        counts[face.index] = 0
                        let after = winningFaces(counts, melds: melds + 1)
                        if !before.isEmpty && before == after { o.concealedKongs = [face] }
                    }
                }
                return o
            }
            o.barredDiscards = barred ?? []
            let gone = voided?[seat] ?? nil
            if let gone, hand.contains(where: { $0.face.suit == gone }) {
                // Sichuan: the suit given up has to go before anything else may be thrown.
                o.barredDiscards = Array(Set(hand.map(\.face).filter { $0.suit != gone }))
            }
            if rules == .riichi, plays(.abortiveDraws), canDeclare, players.allSatisfy(\.melds.isEmpty), thrown?[seat].isEmpty == true {
                // Nine different terminals and honors in the opening hand.
                let counts = hand.map(\.face).counts34
                o.canAbort = ChineseScorer.orphans.filter { counts[$0] > 0 }.count >= 9
            }
            if rules == .taiwanese, players.allSatisfy(\.melds.isEmpty), thrown?[seat].isEmpty == true {
                // A ready hand may be declared with the first discard, before anyone has called.
                var seen = Set<TileFace>()
                for t in hand where seen.insert(t.face).inserted {
                    var counts = hand.map(\.face).counts34
                    counts[t.face.index] -= 1
                    if !winningFaces(counts, melds: 0).isEmpty { o.riichiDiscards.append(t.id) }
                }
            }
            if rules == .riichi, players[seat].melds.allSatisfy(\.concealed), wall.count - reserve >= 4,
               (bank?[seat] ?? 1000) >= 1000 {
                // Riichi may be declared on any discard that leaves the hand ready.
                var seen = Set<TileFace>()
                for t in hand where seen.insert(t.face).inserted {
                    var counts = hand.map(\.face).counts34
                    counts[t.face.index] -= 1
                    if !winningFaces(counts, melds: players[seat].melds.count).isEmpty { o.riichiDiscards.append(t.id) }
                }
            }
            if rules == .indian {
                o.jokerExchanges = jokerRecoveries(for: seat)
                // A joker taken back may have finished the hand.
                if jokerTaken == true { o.canWin = handScore(for: seat) != nil }
            }
            guard canDeclare else { return o }
            o.canWin = handScore(for: seat).map(canGoOut) ?? false
            // Riichi allows four kongs in a hand and no more.
            // Singaporean: the last tile may still be used for a kong, though nothing replaces it.
            if (!wallIsSpent || rules == .singaporean) && !(rules == .riichi && kongsMade >= 4) {
                let counts = hand.map(\.face).counts34
                o.concealedKongs = (0..<34).filter { counts[$0] == 4 }.map(TileFace.init(index:)).filter { $0.suit != gone || gone == nil }
                o.addKongs = players[seat].melds.filter { $0.kind == .pung && counts[$0.face.index] > 0 }.map(\.face)
                // Indian: a kong is four real tiles, so a pung with a joker in it cannot grow.
                if rules == .indian {
                    o.addKongs = players[seat].melds.filter { m in
                        m.kind == .pung && counts[m.face.index] > 0 && !m.tiles.contains(where: isWild)
                    }.map(\.face)
                }
            }
            if rules == .australian {
                // Four of a kind are only worth setting down where a hand has a pung of them.
                o.concealedKongs.removeAll { !AustralianScorer.canStillMake(sets(of: seat) + [ChineseMeld(.kong, $0, concealed: true)], crossed: crossed(seat), sheet: sheet, seat: seatWind(seat)) }
            }
            o.mustWin = rules == .sichuan && wall.count <= 4 && o.canWin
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
        case .vietnamese:
            return vietnameseClaims(seat, tile, from: from, rob: rob)
        case .chinese, .hongKong, .taiwanese, .riichi, .sichuan, .singaporean, .british, .filipino, .indian, .australian:
            if hasWon(seat) { return out }
            // A discarded joker is dead: nobody may take it.
            if isWild(tile) { return out }
            // Singaporean: a tile that has gone by since the player last drew or called (their
            // own discard included) cannot be won or punged until they have moved again.
            let goneBy = !rob && (letGo?[seat].contains(tile.face.index) ?? false)
            if !goneBy, let score = handScore(for: seat, claimed: tile, robbing: rob), canGoOut(score), !isFuriten(seat) { out.append(.win) }
            if rob || wallIsSpent || hasDeclaredRiichi(seat) { return out }
            // Sichuan: a tile of the suit given up is no use, and there are no chows.
            if let gone = voided?[seat] ?? nil, tile.face.suit == gone { return out }
            // In a goulash a joker can stand in for either of the tiles needed.
            var same = hand.filter { $0.face == tile.face }.count + jokers(of: seat)
            if rules == .indian {
                // One joker at most in a pung, beside a real tile; none in a kong.
                let real = hand.filter { $0.face == tile.face }.count
                if real >= 1 && real + min(jokers(of: seat), 1) >= 2 { out.append(.pung) }
                if real >= 3 { out.append(.kong) }
                same = 0
            }
            if same >= 2 && !goneBy { out.append(.pung) }
            if same >= 3 && !(rules == .riichi && kongsMade >= 4) { out.append(.kong) }
            // Nor may a player chow the tile they themselves threw last.
            let ownLast = (lastThrown?[seat] ?? nil) == tile.face.index
            // British: a hand may hold one chow and no more.
            let chowUsed = (rules == .british && (chows(of: seat) > 0 || isGoulash)) || (rules == .australian && chows(of: seat) > 0)
            if rules != .sichuan, !ownLast, !chowUsed, seat == (from + 1) % 4, let rank = tile.face.rank, let suit = tile.face.suit {
                for (a, b) in [(rank - 2, rank - 1), (rank - 1, rank + 1), (rank + 1, rank + 2)] where a >= 1 && b <= 9 {
                    if let ta = hand.first(where: { $0.face == .suited(suit, a) }),
                       let tb = hand.first(where: { $0.face == .suited(suit, b) }) {
                        out.append(.chow([ta.id, tb.id]))
                    }
                }
                // Indian: or one tile of the run and a joker for the other.
                if rules == .indian, let wild = hand.first(where: isWild) {
                    for r in [rank - 2, rank - 1, rank + 1, rank + 2] where (1...9).contains(r) {
                        if let t = hand.first(where: { $0.face == .suited(suit, r) }) { out.append(.chow([t.id, wild.id])) }
                    }
                }
            }
            if rules == .australian {
                // A set on the table narrows the sheet. A claim that would leave no hand at
                // all to play for is not offered.
                out.removeAll { claim in
                    let meld: ChineseMeld
                    switch claim {
                    case .pung: meld = ChineseMeld(.pung, tile.face)
                    case .kong: meld = ChineseMeld(.kong, tile.face)
                    case .chow(let ids):
                        let low = ([tile.face] + hand.filter { ids.contains($0.id) }.map(\.face)).min() ?? tile.face
                        meld = ChineseMeld(.chow, low)
                    default: return false
                    }
                    return !AustralianScorer.canStillMake(sets(of: seat) + [meld], crossed: crossed(seat), sheet: sheet, seat: seatWind(seat))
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
                guard card.allowsExposure(CardGroup(face: index!, count: size), with: existing) else { continue }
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
        copy.moves?.append(Move(seat: seat, action: action, asked: alwaysAsked))
        copy.closeHand()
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
        case .voiding:
            guard case .voidSuit(let suit) = action, voided?[seat] == nil else { throw illegal("choose a suit to give up") }
            voided?[seat] = suit
            if voided?.allSatisfy({ $0 != nil }) == true {
                phase = .turn
                ev.append(.suitsVoided)
            }
        case .opening:
            guard seat == current, case .setAside(let ids) = action else { throw illegal("say which jokers to set aside") }
            let hand = players[seat].hand
            guard Set(ids).count == ids.count,
                  ids.allSatisfy({ id in hand.contains { $0.id == id && (isWild($0) || isBonusTile($0.face)) } }) else {
                throw illegal("only jokers can be set aside")
            }
            if ids.isEmpty {
                openingDone?[seat] = true
            } else if !layDown(seat, ids, atStart: true, &ev) {
                drawnHand(&ev)
                return
            }
            advanceOpening(&ev)
        case .turn:
            guard seat == current else { throw illegal("not your turn") }
            try performTurn(action, seat, &ev)
        case .claims, .robKong:
            guard case .claim(let c) = action, var w = claimWindow, w.pending.contains(seat) else {
                throw illegal("no claim expected from this seat")
            }
            let offered = computeClaims(seat, w.tile, from: w.from, rob: phase == .robKong)
            if c != .pass && !offered.contains(c) {
                throw illegal("that claim is not available")
            }
            if c != .win && rules == .sichuan && wall.count <= 4 && offered.contains(.win) {
                throw illegal("with four tiles or fewer left, a hand that can win must")
            }
            w.responses[seat] = c
            w.pending.removeAll { $0 == seat }
            claimWindow = w
            if w.pending.isEmpty { resolveClaims(&ev) }
        }
    }

    private mutating func performTurn(_ action: Action, _ seat: Seat, _ ev: inout [GameEvent]) throws {
        switch action {
        case .discard(let id), .riichi(let id):
            guard let i = players[seat].hand.firstIndex(where: { $0.id == id }) else { throw illegal("tile not in hand") }
            let options = turnOptions(for: seat)
            if options?.mustWin == true { throw illegal("with four tiles or fewer left, a hand that can win must") }
            if let must = options?.mustDiscard, must != id { throw illegal("after riichi only the tile just drawn may be discarded") }
            if options?.barredDiscards.contains(players[seat].hand[i].face) == true, players[seat].hand.contains(where: { !(options?.barredDiscards.contains($0.face) ?? false) }) {
                if rules == .vietnamese {
                    throw illegal(options?.heldFlower != nil ? "a flower cannot stay in the hand: throw it or set it aside"
                                  : "a joker cannot be thrown once a flower or joker has been laid down")
                }
                throw illegal("that tile would only swap with the one just called")
            }
            // Vietnamese: having drawn and now discarding, the player may again call the tiles
            // they let go by.
            if rules == .vietnamese, canDeclare {
                missedPung?[seat] = []
                missedWin?[seat] = []
            }
            barred = nil
            jokerTaken = nil
            if rules == .singaporean && wallIsSpent {
                // The last tile is never thrown: if it did not win, the hand ends there.
                singaporeDraw(&ev)
                return
            }
            lastThrown?[seat] = players[seat].hand[i].face.index
            let threwDrawn = lastDrawnID == id
            if case .riichi = action {
                let face = players[seat].hand[i].face
                guard let ready = options?.riichiDiscards, ready.contains(where: { rid in players[seat].hand.contains { $0.id == rid && $0.face == face } }) else {
                    throw illegal("riichi needs a concealed hand that is ready after the discard")
                }
                // On the very first turn, before anyone has called, it is a double riichi.
                let first = players.allSatisfy(\.melds.isEmpty) && (thrown?[seat].isEmpty ?? true)
                riichi?[seat] = RiichiState(declared: true, double: first, ippatsu: true, tileID: id)
                ev.append(.riichi(seat))
            } else if hasDeclaredRiichi(seat) {
                // A turn has gone round since declaring.
                riichi?[seat].ippatsu = false
            }
            thrown?[seat].append(players[seat].hand[i].face)
            let tile = players[seat].hand.remove(at: i)
            discardOrder = pile.map(\.id) + [tile.id]
            players[seat].discards.append(tile)
            lastDiscard = tile
            lastDiscardSeat = seat
            lastDrawnID = nil
            canDeclare = false
            thrownAfterKong = drewReplacement
            drewReplacement = false
            discardsMade = (discardsMade ?? 0) + 1
            kongChain = 0
            drewAfterFlower = false
            ev.append(.discarded(seat, tile.face))
            if rules == .british { noteCalling(seat, threwDrawn: threwDrawn, &ev) }
            if rules == .indian || rules == .australian { noteFishing(seat, &ev) }
            if plays(.abortiveDraws), discardsMade == 4, tile.face.isWind, players.allSatisfy(\.melds.isEmpty),
               let all = thrown, all.allSatisfy({ $0 == [tile.face] }) {
                abortHand("All four players discarded the \(tile.face.name()) first", &ev)
                return
            }
            openClaims(tile, from: seat, rob: false, &ev)

        case .abortHand:
            guard turnOptions(for: seat)?.canAbort == true else { throw illegal("the hand cannot be called off") }
            abortHand("Nine different terminals and honors were dealt to @\(seat)", &ev)

        case .declareWin:
            guard turnOptions(for: seat)?.canWin == true else { throw illegal("not a winning hand") }
            finishWin(seat, claimed: nil, loser: nil, rob: false, &ev)

        case .concealedKong(let face):
            guard turnOptions(for: seat)?.concealedKongs.contains(face) == true else { throw illegal("no such kong") }
            let tiles = players[seat].hand.filter { $0.face == face }
            players[seat].hand.removeAll { $0.face == face }
            players[seat].melds.append(Meld(kind: .kong, tiles: tiles, face: face, concealed: true))
            ev.append(.kong(seat))
            steady?[seat] = false
            payForKong(to: seat, from: (0..<4).filter { $0 != seat && !hasWon($0) }, each: 2, face: face, &ev)
            if settleSetWin(seat, from: nil, &ev) { return }
            endIppatsu()
            kongChain = (kongChain ?? 0) + 1
            draw(seat, replacement: true, &ev)

        case .addKong(let face):
            guard turnOptions(for: seat)?.addKongs.contains(face) == true,
                  let tile = players[seat].hand.first(where: { $0.face == face }) else { throw illegal("no such kong") }
            openClaims(tile, from: seat, rob: true, &ev)

        case .setAside(let ids):
            guard let allowed = turnOptions(for: seat)?.setAside, !ids.isEmpty, Set(ids).count == ids.count,
                  ids.allSatisfy(allowed.contains) else { throw illegal("those tiles cannot be set aside now") }
            guard layDown(seat, ids, atStart: false, &ev) else {
                drawnHand(&ev)
                return
            }
            drewReplacement = true
            canDeclare = true
            ev.append(.drew(seat))

        case .bounce(let handTileID, let meldIndex):
            guard turnOptions(for: seat)?.bounces.contains(.init(handTileID: handTileID, meldIndex: meldIndex)) == true,
                  let tile = players[seat].hand.first(where: { $0.id == handTileID }) else { throw illegal("no joker to push out") }
            if plays(.vietnameseRobBounce) {
                // Where it is played, anyone waiting for the tile may go out on it first.
                bouncing = meldIndex
                openClaims(tile, from: seat, rob: true, &ev)
            } else {
                completeBounce(seat, tile, meldIndex, &ev)
            }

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

        case .recoverJoker(let handTileID, let owner, let meldIndex, let with):
            guard let options = turnOptions(for: seat)?.jokerExchanges,
                  options.contains(where: { $0.handTileID == handTileID && $0.owner == owner && $0.meldIndex == meldIndex && Set($0.with) == Set(with) }),
                  let hi = players[seat].hand.firstIndex(where: { $0.id == handTileID }),
                  let ji = players[owner].melds[meldIndex].tiles.firstIndex(where: isWild)
            else { throw illegal("no such joker to take back") }
            // The real tile takes the joker's place in the set on the table.
            let natural = players[seat].hand.remove(at: hi)
            let joker = players[owner].melds[meldIndex].tiles[ji]
            players[owner].melds[meldIndex].tiles[ji] = natural
            players[owner].melds[meldIndex].tiles.sort { ($0.face, $0.id) < ($1.face, $1.id) }
            if players[owner].melds[meldIndex].kind == .chow {
                players[owner].melds[meldIndex].face = players[owner].melds[meldIndex].tiles[0].face
            }
            // And the joker goes straight back down in a new set from the hand.
            let own = players[seat].hand.filter { with.contains($0.id) }
            players[seat].hand.removeAll { with.contains($0.id) }
            if own[0].face == own[1].face {
                players[seat].melds.append(Meld(kind: .pung, tiles: own + [joker], face: own[0].face, concealed: false))
            } else {
                let (tiles, face) = IndianScorer.arrange(chow: own, joker: joker)
                players[seat].melds.append(Meld(kind: .chow, tiles: tiles, face: face, concealed: false))
            }
            jokerTaken = true
            ev.append(.jokerExchanged(seat))

        default:
            throw illegal("not possible during a turn")
        }
    }

    /// Indian: the ways `seat` could take a joker back from a set on the table. They need the
    /// real tile the joker stands for, and two more tiles to put down with the joker at once
    /// as a new pung or chow.
    private func jokerRecoveries(for seat: Seat) -> [TurnOptions.JokerExchange] {
        let hand = players[seat].hand.filter { !isWild($0) }
        var out: [TurnOptions.JokerExchange] = []
        for owner in 0..<4 {
            for (mi, m) in players[owner].melds.enumerated() where !m.concealed && m.tiles.count == 3 && m.tiles.filter(isWild).count == 1 {
                let real = m.tiles.filter { !isWild($0) }.map(\.face)
                for want in IndianScorer.replacements(for: real, chow: m.kind == .chow) {
                    guard let give = hand.first(where: { $0.face == want }) else { continue }
                    let rest = hand.filter { $0.id != give.id }
                    var seen = Set<[TileFace]>()
                    for (i, a) in rest.enumerated() {
                        for b in rest[(i + 1)...] where IndianScorer.exposable(a.face, b.face) != nil {
                            if seen.insert([min(a.face, b.face), max(a.face, b.face)]).inserted {
                                out.append(.init(handTileID: give.id, owner: owner, meldIndex: mi, with: [a.id, b.id]))
                            }
                        }
                    }
                }
            }
        }
        return out
    }

    private mutating func openClaims(_ tile: Tile, from: Seat, rob: Bool, _ ev: inout [GameEvent]) {
        let asked = alwaysAsked ?? []
        var pending = (1...3).map { (from + $0) % 4 }.filter {
            !hasWon($0) && (asked.contains($0) || !computeClaims($0, tile, from: from, rob: rob).isEmpty)
        }
        // Vietnamese: a player who has thrown enough flowers or jokers may win on their own
        // discard, if nobody goes out on it.
        if rules == .vietnamese, !rob, !computeClaims(from, tile, from: from, rob: false).isEmpty { pending.append(from) }
        if pending.isEmpty {
            noteMissedWins(on: tile, from: from, winner: nil)
            if !rob { noteSafeThrow(tile, from) }
            if !rob { noteGoneBy(tile) }
            if rob { completeAddKong(from, tile, &ev) } else { draw(next(after: from), replacement: false, &ev) }
            return
        }
        claimWindow = ClaimWindow(tile: tile, from: from, pending: pending, responses: [nil, nil, nil, nil])
        phase = rob ? .robKong : .claims
    }

    private mutating func resolveClaims(_ ev: inout [GameEvent]) {
        guard let w = claimWindow else { return }
        let rob = phase == .robKong
        claimWindow = nil
        noteMissedCalls(w, rob: rob)
        if !rob { noteGoneBy(w.tile) }
        var best: (seat: Seat, claim: Claim)?
        for k in 1...3 {
            let s = (w.from + k) % 4
            guard let c = w.responses[s] else { continue }
            if rules == .vietnamese {
                // A kong comes before a pung, and of two pungs the one made with fewer jokers,
                // or with jokers that stand for less.
                if c != .pass, best.map({ callRank(c, s) > callRank($0.claim, $0.seat) }) ?? true { best = (s, c) }
            } else if c.priority > (best?.claim.priority ?? 0) {
                best = (s, c)
            }
        }
        if rules == .vietnamese, !rob, best?.claim != .win {
            // Nobody went out on it: a flower or joker thrown counts as thrown safely, and the
            // player who threw it may win at once if that was enough of them.
            noteSafeThrow(w.tile, w.from)
            if w.responses[w.from] == .win {
                finishImmediateWin(w.from, &ev)
                return
            }
        }
        // Anyone waiting for the tile who did not claim the win has let it go by.
        if rules == .riichi {
            for s in 0..<4 where s != w.from && w.responses[s] != .win {
                if waitingFaces(for: s).contains(w.tile.face) { missed?[s] = true }
            }
        }
        guard let (seat, claim) = best else {
            if rob { completeAddKong(w.from, w.tile, &ev) } else { draw(next(after: w.from), replacement: false, &ev) }
            return
        }
        // Everyone else who called for the tile, in turn order: their calls lost to this one.
        var beaten = (1...3).map { (w.from + $0) % 4 }.compactMap { s -> BeatenClaim? in
            guard s != seat, let c = w.responses[s], c != .pass else { return nil }
            return BeatenClaim(seat: s, claim: c)
        }
        if claim == .win {
            // In riichi everyone who claims the win gets it; the nearest in turn is paid the
            // counters and the stakes. Elsewhere only the nearest wins.
            let all = (1...3).map { (w.from + $0) % 4 }.filter { w.responses[$0] == .win }
            let also = rules == .riichi || rules == .sichuan ? all.filter { $0 != seat } : []
            finishWin(seat, claimed: w.tile, loser: w.from, rob: rob, also: also, &ev)
            beaten.removeAll { also.contains($0.seat) }
            if !beaten.isEmpty { result?.beaten = beaten }
            for b in beaten { ev.append(.outranked(b.seat, b.claim, by: seat, claim)) }
            return
        }
        let handIDs: [Int]
        switch claim {
        case .chow(let ids), .expose(let ids): handIDs = ids
        // The player's own tiles first, then jokers (in a goulash) for any that are missing.
        case .pung: handIDs = matching(w.tile.face, in: seat).prefix(2).map(\.id)
        default: handIDs = matching(w.tile.face, in: seat).prefix(3).map(\.id)
        }
        players[w.from].discards.removeAll { $0.id == w.tile.id }
        discardOrder?.removeAll { $0 == w.tile.id }
        var tiles = players[seat].hand.filter { handIDs.contains($0.id) }
        players[seat].hand.removeAll { handIDs.contains($0.id) }
        tiles.append(w.tile)
        tiles.sort { ($0.face, $0.id) < ($1.face, $1.id) }
        let kind: Meld.Kind
        if case .chow = claim { kind = .chow } else { kind = .ofSize(tiles.count) }
        var face = kind == .chow ? tiles[0].face : w.tile.face
        if rules == .vietnamese {
            // The set is named for its real tiles; the jokers take the places left.
            if kind == .chow {
                (tiles, face) = Game.vietnameseRun(tiles)
            } else if let real = tiles.first(where: { !$0.face.isLimitedJoker }) {
                face = real.face
            }
        } else if kind == .chow, let wild = tiles.first(where: isWild) {
            // A chow with a joker in it: put the joker where the missing tile would be.
            (tiles, face) = IndianScorer.arrange(chow: tiles.filter { !isWild($0) }, joker: wild)
        }
        players[seat].melds.append(Meld(kind: kind, tiles: tiles, face: face, concealed: false,
                                        from: w.from, claimedTileID: w.tile.id))
        ev.append(.claimed(seat, kind))
        for b in beaten { ev.append(.outranked(b.seat, b.claim, by: seat, claim)) }
        if rules == .vietnamese { noteFeed(to: seat, tile: w.tile, from: w.from) }
        steady?[seat] = false
        letGo?[seat] = []
        if kind != .chow { noteFeeder(seat, of: w.tile.face, from: w.from) }
        endIppatsu()
        if rules == .riichi {
            // Having called a tile, the player may not throw the same tile straight back, nor,
            // after a chow, the tile at the other end of the run.
            var swap = [w.tile.face]
            if kind == .chow, let rank = w.tile.face.rank, let suit = w.tile.face.suit, let low = tiles.first?.face.rank {
                if rank == low, rank + 3 <= 9 { swap.append(.suited(suit, rank + 3)) }
                if rank == low + 2, rank - 3 >= 1 { swap.append(.suited(suit, rank - 3)) }
            }
            barred = swap
        }
        current = seat
        phase = .turn
        lastDrawnID = nil
        lastDiscard = nil
        lastDiscardSeat = nil
        canDeclare = rules == .american
        if kind == .pung, settleSetWin(seat, from: w.from, &ev) { return }
        if rules.isClassic && kind == .kong {
            // Sichuan: a kong made on a discard is paid for by the player who threw the tile.
            payForKong(to: seat, from: [w.from], each: 2, face: w.tile.face, &ev)
            if settleSetWin(seat, from: w.from, &ev) { return }
            kongChain = (kongChain ?? 0) + 1
            draw(seat, replacement: true, &ev)
        }
    }

    private mutating func completeAddKong(_ seat: Seat, _ tile: Tile, _ ev: inout [GameEvent]) {
        if let index = bouncing {
            bouncing = nil
            completeBounce(seat, tile, index, &ev)
            return
        }
        guard let mi = players[seat].melds.firstIndex(where: { $0.kind == .pung && $0.face == tile.face }) else { return }
        players[seat].hand.removeAll { $0.id == tile.id }
        players[seat].melds[mi].tiles.append(tile)
        players[seat].melds[mi].kind = .kong
        steady?[seat] = false
        ev.append(.kong(seat))
        payForKong(to: seat, from: (0..<4).filter { $0 != seat && !hasWon($0) }, each: 1, face: tile.face, &ev)
        endIppatsu()
        kongChain = (kongChain ?? 0) + 1
        draw(seat, replacement: true, &ev)
    }

    /// Gives `seat` a tile and starts their turn. Flowers are set aside and replaced.
    private mutating func draw(_ seat: Seat, replacement: Bool, _ ev: inout [GameEvent]) {
        current = seat
        letGo?[seat] = []
        calledThisTurn = false
        var fromBack = replacement
        var afterFlower = false
        if !replacement { kongChain = 0 }
        if !replacement, rules == .riichi, plays(.abortiveDraws) {
            // Checked once the discard that might have been won on has gone by.
            if riichi?.allSatisfy(\.declared) == true {
                abortHand("All four players declared riichi", &ev)
                return
            }
            let kongs = players.map { $0.melds.filter { $0.kind == .kong }.count }
            if kongs.reduce(0, +) == 4 && !kongs.contains(4) {
                abortHand("Four kongs were declared between the players", &ev)
                return
            }
        }
        while true {
            guard !wallIsSpent else {
                if rules == .singaporean {
                    singaporeDraw(&ev)
                    return
                }
                if rules == .sichuan {
                    // Whoever is still in settles up; anyone who already won keeps their win.
                    endSichuanHand(&ev)
                    ev.append(.wallExhausted)
                    return
                }
                phase = .finished
                result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                                    headline: "The wall ran out — no winner", lines: [], points: 0,
                                    payments: [0, 0, 0, 0], cardHandID: nil)
                if rules == .riichi { settleExhaustiveDraw() }
                // British: nothing is scored, and East deals again.
                if rules == .british { result?.dealerKeeps = true }
                // Australian: flowers and fishing score even though nobody went out.
                if rules == .australian {
                    let points = australianPoints(winner: nil, worth: 0)
                    let fishing = (0..<4).filter { calling?[$0] == true }
                    for s in 0..<4 { notePayment(from: nil, to: s, points[s], australianFishingScores(drawn: true) ? "Flowers and fishing" : "Flowers") }
                    result?.payments = points
                    result?.readySeats = fishing
                }
                // Filipino: what was paid at once during the hand stands, and it is dealt again.
                if rules == .filipino {
                    result?.payments = ledger ?? [0, 0, 0, 0]
                    result?.sidePayments = sidePaid
                    result?.dealerKeeps = true
                }
                ev.append(.wallExhausted)
                return
            }
            let t = fromBack ? wall.removeFirst() : wall.removeLast()
            if fromBack { replacementsDrawn = (replacementsDrawn ?? 0) + 1 }
            if rules == .vietnamese && isBonusTile(t.face) && mayThrowSpecial(seat) {
                // A player with nothing laid down may throw the flower instead of setting it
                // aside, so it comes into the hand for them to say which.
                players[seat].hand.append(t)
                lastDrawnID = t.id
                break
            }
            if rules.isClassic && isBonusTile(t.face) {
                players[seat].flowers.append(t)
                ev.append(.flower(seat))
                payBonuses(seat, initial: false, &ev)
                payThirteenFlowers(seat, &ev)
                if settleFlowerWin(&ev) { return }
                fromBack = true
                afterFlower = true
                continue
            }
            players[seat].hand.append(t)
            lastDrawnID = t.id
            if settlePopEye(&ev) { return }
            break
        }
        drewAfterFlower = afterFlower
        // Drawing ends a passing furiten, unless the player is locked into riichi.
        if !hasDeclaredRiichi(seat) { missed?[seat] = false }
        drewReplacement = replacement
        canDeclare = true
        phase = .turn
        ev.append(.drew(seat))
    }

    private mutating func finishWin(_ seat: Seat, claimed: Tile?, loser: Seat?, rob: Bool, also others2: [Seat] = [], _ ev: inout [GameEvent]) {
        if rules == .sichuan {
            sichuanWin([seat] + others2, claimed: claimed, loser: loser, rob: rob, &ev)
            return
        }
        var alsoWon: [OtherWinner] = []
        var lines: [ScoreLine] = []
        var payments = [0, 0, 0, 0]
        var points = 0
        var headline = ""
        var cardHandID: Int?
        var cardWay: Int?
        var riichiOutcome: (dealerKeeps: Bool, sticksLeft: Int)?
        var handScores: [Int]?
        // For the breakdown: how the winner's tiles were read, and any other hand scored here.
        var read: HandScore?
        var readNote: String?
        var alsoRead: [(seat: Seat, score: HandScore, won: Bool)] = []
        let others = (0..<4).filter { $0 != seat }
        switch rules {
        case .chinese:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.total
            lines = score.lines
            for o in others {
                // Everyone pays the basic 8; that part is the same under relaxed scoring.
                let whole = loser == nil || loser == o
                let pay = ChineseScorer.minimumPoints + (whole ? points : 0)
                payments[o] -= pay
                payments[seat] += pay
                notePayment(from: o, to: seat, pay, whole ? "The basic \(ChineseScorer.minimumPoints) + the hand's \(points)" : "The basic \(ChineseScorer.minimumPoints)")
            }
            headline = "\(points) points"
        case .hongKong:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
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
                notePayment(from: o, to: seat, pay, loser == nil ? "\(points) faan is \(base) from each player when the tile is drawn"
                     : "\(points) faan is \(base), doubled for throwing the winning tile")
            }
            headline = "\(points) faan"
        case .filipino:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            // Whoever threw the winning tile pays double; if it was drawn, everyone does.
            let doubled = payoutMultiplier ?? 1
            for o in others {
                let pay = points * (loser == nil || loser == o ? 2 : 1) * doubled
                payments[o] -= pay
                payments[seat] += pay
                notePayment(from: o, to: seat, pay, "The hand's \(points)"
                     + (loser == nil ? ", doubled for a tile drawn from the wall" : loser == o ? ", doubled for throwing the winning tile" : "")
                     + (doubled > 1 ? ", doubled for the dice" : ""))
            }
            if doubled > 1 { lines.append(ScoreLine(name: "Doubles rolled", detail: "every payment in the hand", points: 0, doubles: 1)) }
            for s in 0..<4 { payments[s] += ledger?[s] ?? 0 }
            headline = "\(points) point\(points == 1 ? "" : "s")\(loser == nil ? ", bunot" : "")"
        case .indian:
            // Nothing is added up and nothing is paid: the hand is won, and counts one.
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            payments[seat] = points
            notePayment(from: nil, to: seat, points, "A hand won")
            headline = "Mahjong"
        case .australian:
            // Points go on each player's own score; nobody pays anybody.
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            payments = australianPoints(winner: seat, worth: points)
            for s in 0..<4 { notePayment(from: nil, to: s, payments[s], s == seat ? "Went out" : "Flowers and fishing") }
            let faces = handFaces(seat) + [claimed?.face].compactMap { $0 }
            let hand = AustralianScorer.made(faces.counts34, melds: sets(of: seat), crossed: crossed(seat), sheet: sheet, seat: seatWind(seat),
                                             selfDrawn: claimed == nil, valued: plainHandValue != nil)
            cardHandID = hand?.id
            cardWay = hand.flatMap { AustralianScorer.way(of: $0, counts: faces.counts34, melds: sets(of: seat), seat: seatWind(seat)) }
            headline = hand?.name ?? "Mahjong"
        case .british:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            // Every hand is scored. The losers each pay the winner the winner's score, and
            // then settle the difference between their own scores. East pays and is paid double.
            var scores = [0, 0, 0, 0]
            scores[seat] = points
            for o in others {
                let p = players[o]
                var theirs = BritishScorer.loserScore(concealed: p.hand.filter { $0.id != claimed?.id }.map(\.face), melds: sets(of: o),
                                                      flowers: p.flowers.map(\.face), seat: seatWind(o), round: prevalentWind,
                                                      minimum: tableMinimum)
                // One tile from an added hand scores what its set gives for that, if it is more.
                if let fished = addedFishing(for: o, without: claimed?.id), fished.points > theirs.points {
                    theirs = HandScore(lines: [ScoreLine(name: "Fishing for \(fished.name)", detail: "an added hand", points: fished.points)],
                                       points: fished.points)
                }
                scores[o] = theirs.points
                alsoRead.append((o, theirs, false))
            }
            func stake(_ a: Seat, _ b: Seat) -> Int { a == dealer || b == dealer ? 2 : 1 }
            let cannon = britishCannon(seat, claimed: claimed, loser: loser, rob: rob)
            for o in others {
                let pay = points * stake(seat, o)
                payments[cannon?.seat ?? o] -= pay
                payments[seat] += pay
                let east = stake(seat, o) == 2 ? ", doubled for East" : ""
                if let cannon, cannon.seat != o {
                    notePayment(from: cannon.seat, to: seat, pay, "The winning hand's \(points)\(east), which @\(o) would have paid")
                } else {
                    notePayment(from: o, to: seat, pay, "The winning hand's \(points)\(east)")
                }
            }
            if let cannon {
                // Whoever threw so dangerous a tile pays the winner for all three, and the
                // losers do not settle with each other.
                lines.append(ScoreLine(name: "Paid for by @\(cannon.seat)", detail: cannon.why, points: 0))
            } else {
                for (i, a) in others.enumerated() {
                    for b in others[(i + 1)...] {
                        let difference = (scores[a] - scores[b]) * stake(a, b)
                        payments[a] += difference
                        payments[b] -= difference
                        let (high, low) = difference >= 0 ? (a, b) : (b, a)
                        notePayment(from: low, to: high, abs(difference), "The difference between their hands, \(scores[high]) and \(scores[low])"
                             + (stake(a, b) == 2 ? ", doubled for East" : ""))
                    }
                }
            }
            handScores = scores
            headline = "\(points) points"
        case .singaporean:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            // One point, doubled for each tai. Whoever throws the winning tile pays double, and
            // so does everyone when the tile is self-drawn. Thirteen Wonders is always paid
            // as if self-drawn.
            let base = SingaporeScorer.base(tai: points)
            let wonders = lines.contains { $0.name == SingaporeTai.thirteenWonders.name }
            for o in others {
                let pay = loser == nil || wonders || loser == o ? 2 * base : base
                payments[o] -= pay
                payments[seat] += pay
            }
            let liable = singaporeLiable(seat, claimed: claimed, loser: loser, rob: rob, score)
            for o in others {
                let pay = -payments[o]
                let doubled = pay == 2 * base ? (wonders ? ", doubled as Thirteen Wonders always is" : loser == nil ? ", doubled for a tile drawn from the wall"
                                                 : ", doubled for throwing the winning tile") : ""
                if let liable, liable.0 != o {
                    notePayment(from: liable.0, to: seat, pay, "\(points) tai is \(base)\(doubled), which @\(o) would have paid")
                } else {
                    notePayment(from: o, to: seat, pay, "\(points) tai is \(base)\(doubled)")
                }
            }
            if let (liable, why) = liable {
                let total = payments[seat]
                payments = [0, 0, 0, 0]
                payments[seat] = total
                payments[liable] = -total
                lines.append(ScoreLine(name: "Paid for by @\(liable)", detail: why, points: 0))
            }
            for s in 0..<4 { payments[s] += ledger?[s] ?? 0 }
            headline = "\(points) tai"
        case .riichi:
            let score = handScore(for: seat, claimed: claimed, robbing: rob, revealUra: true)!
            read = score
            points = score.total
            lines = score.lines
            let basic = RiichiScorer.basicPoints(han: score.total, fu: score.fu, yakuman: score.yakuman)
            payments = RiichiScorer.payments(basic: basic, winner: seat, dealer: dealer, loser: loser, honba: honba ?? 0)
            // Whoever fed the last set of a big three dragons or big four winds answers for
            // it: they pay a self-drawn hand alone, and half of one won on another's discard.
            if let liable = liableSeat(for: seat, score), liable != loser {
                let total = payments[seat]
                payments = [0, 0, 0, 0]
                payments[seat] = total
                if let loser {
                    payments[liable] = -(total / 2)
                    payments[loser] = -(total - total / 2)
                } else {
                    payments[liable] = -total
                }
                lines.append(ScoreLine(name: "Paid for by @\(liable)", detail: "責任払い", points: 0))
                for s in others { notePayment(from: s, to: seat, -payments[s], s == liable ? "Answers for the hand, having fed the set that made it" : "Half the hand, for throwing the winning tile") }
            } else {
                for s in others { notePayment(from: s, to: seat, -payments[s], riichiWhy(basic: basic, winner: seat, payer: s, loser: loser, honba: honba ?? 0)) }
            }
            // Riichi stakes: each declarer puts in 1,000, and the winner takes everything on
            // the table. A riichi whose own discard is won on never took effect.
            var pot = sticks ?? 0
            notePayment(from: nil, to: seat, 1000 * pot, "Riichi stakes left on the table by earlier hands")
            for s in 0..<4 where riichi?[s].declared == true {
                if s == loser, let id = riichi?[s].tileID, id == claimed?.id { continue }
                payments[s] -= 1000
                pot += 1
                if s != seat { notePayment(from: s, to: seat, 1000, "Riichi stake") }
            }
            payments[seat] += 1000 * pot
            let name = RiichiScorer.limitName(han: score.total, fu: score.fu, yakuman: score.yakuman)
            headline = name ?? "\(score.total) han \(score.fu) fu"
            readNote = riichiBasis(score, basic: basic)
            // Anyone else winning on the same discard is paid for their own hand, without the
            // counters or the stakes.
            for other in others2 {
                guard let theirs = handScore(for: other, claimed: claimed, robbing: rob, revealUra: true) else { continue }
                let theirBasic = RiichiScorer.basicPoints(han: theirs.total, fu: theirs.fu, yakuman: theirs.yakuman)
                let pay = RiichiScorer.payments(basic: theirBasic, winner: other, dealer: dealer, loser: loser)
                for s in 0..<4 { payments[s] += pay[s] }
                for s in 0..<4 where s != other { notePayment(from: s, to: other, -pay[s], riichiWhy(basic: theirBasic, winner: other, payer: s, loser: loser, honba: 0)) }
                alsoRead.append((other, theirs, true))
                let theirName = RiichiScorer.limitName(han: theirs.total, fu: theirs.fu, yakuman: theirs.yakuman)
                alsoWon.append(OtherWinner(seat: other, headline: theirName ?? "\(theirs.total) han \(theirs.fu) fu", lines: theirs.lines, points: theirs.total))
            }
            riichiOutcome = (seat == dealer || others2.contains(dealer), 0)
        case .sichuan:
            break   // settled in sichuanWin
        case .vietnamese:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            let setup = vietnamese ?? VietnameseSetup()
            let quads = players[seat].melds.filter { $0.kind == .kong }.count
            // Whoever throws the winning tile pays double; if it was drawn, everyone does.
            var owed = VietnameseScorer.payment(points, quads: quads, setup: setup)
            var pay = [0, 0, 0, 0]
            var why = ["", "", "", ""]
            func settle() {
                for o in others {
                    let doubled = loser == nil || loser == o
                    pay[o] = doubled ? owed.double : owed.single
                    why[o] = "\(VietnameseScorer.amount(points)) is \(doubled ? owed.double : owed.single)"
                        + (points == 0 || !doubled ? "" : loser == nil ? ", doubled for a tile drawn from the wall" : ", doubled for throwing the winning tile")
                }
            }
            settle()
            let liable = vietnameseLiable(seat, claimed: claimed, loser: loser, rob: rob, score)
            if rob, let loser, points > 0 {
                // The hand is paid as on a discard, but the player whose kong was robbed
                // covers what the extra phán for robbing it adds for everyone.
                let less = VietnameseScorer.payment(points - 1, quads: quads, setup: setup)
                let whole = pay.reduce(0, +)
                for o in others where o != loser {
                    pay[o] = less.single
                    why[o] = "\(VietnameseScorer.amount(points - 1)), the hand without the phán for robbing the kong, is \(less.single)"
                }
                pay[loser] = whole - others.filter { $0 != loser }.reduce(0) { $0 + pay[$1] }
                why[loser] = "The rest of the hand's \(whole): the kong was theirs"
            } else if let liable {
                // One player answers for the whole hand, and for a mủn more if they threw a
                // flower or joker that was gone out on.
                if liable.extra > 0 {
                    owed = VietnameseScorer.payment(points + liable.extra, quads: quads, setup: setup)
                    settle()
                }
                let whole = pay.reduce(0, +)
                for o in others {
                    if o != liable.seat { notePayment(from: liable.seat, to: seat, pay[o], why[o] + ", which @\(o) would have paid") }
                }
                notePayment(from: liable.seat, to: seat, pay[liable.seat], why[liable.seat])
                payments[liable.seat] = -whole
                payments[seat] = whole
                lines.append(ScoreLine(name: "Paid for by @\(liable.seat)", detail: liable.why, points: liable.extra))
                pay = [0, 0, 0, 0]
            }
            for o in others where pay[o] > 0 {
                payments[o] -= pay[o]
                payments[seat] += pay[o]
                notePayment(from: o, to: seat, pay[o], why[o])
            }
            points += liable?.extra ?? 0
            headline = VietnameseScorer.amount(points)
        case .taiwanese:
            let score = handScore(for: seat, claimed: claimed, robbing: rob)!
            read = score
            points = score.points
            lines = score.lines
            // Each payer owes the base and one for each tai. The dealer's tai are already in
            // the hand when the dealer wins; when someone else wins, only the dealer pays them.
            let dealerTai = TaiwaneseScorer.dealerTai(streak: dealerStreak ?? 0)
            for o in others where loser == nil || loser == o {
                let extra = o == dealer && seat != dealer ? dealerTai : 0
                let pay = TaiwaneseScorer.base + points + extra
                payments[o] -= pay
                payments[seat] += pay
                notePayment(from: o, to: seat, pay, "The base of \(TaiwaneseScorer.base) + \(points) tai" + (extra > 0 ? " + \(extra) as the dealer" : ""))
            }
            if seat != dealer && (loser == nil || loser == dealer) {
                lines.append(ScoreLine(name: "Paid by the dealer as well", detail: "莊家", points: dealerTai))
            }
            headline = "\(points) tai"
        case .american:
            let match = americanMatch(for: seat, claimed: claimed)!
            let jokerless = !players[seat].hand.contains { $0.face.isJoker }
                && !players[seat].melds.contains { $0.hasJoker }
                && card.takesJokers(match)
            points = match.hand.value * (jokerless ? 2 : 1)
            cardHandID = match.hand.id
            lines = [ScoreLine(name: match.hand.title, detail: match.hand.note, points: match.hand.value)]
            if jokerless { lines.append(ScoreLine(name: "Jokerless", detail: "Hand value doubled", points: match.hand.value)) }
            for o in others {
                let pay = points * (loser == nil || loser == o ? 2 : 1)
                payments[o] -= pay
                payments[seat] += pay
                notePayment(from: o, to: seat, pay, "The hand's \(points)"
                     + (loser == nil ? ", doubled for a tile drawn from the wall" : loser == o ? ", doubled for throwing the winning tile" : ""))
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
        noteSheet(seat, won: true, score: read, lines: read == nil ? lines : nil, value: points, headline: headline, note: readNote)
        for other in alsoRead {
            // British: a loser's hand, scored too. Riichi: another winner on the same discard.
            let name = RiichiScorer.limitName(han: other.score.total, fu: other.score.fu, yakuman: other.score.yakuman)
            let basic = RiichiScorer.basicPoints(han: other.score.total, fu: other.score.fu, yakuman: other.score.yakuman)
            noteSheet(other.seat, won: other.won, score: other.score, value: other.won ? other.score.total : other.score.points,
                      headline: other.won ? name ?? "\(other.score.total) han \(other.score.fu) fu" : nil,
                      note: other.won ? riichiBasis(other.score, basic: basic) : nil, with: other.won ? claimed : nil)
        }
        result = HandResult(winner: seat, loser: loser, selfDrawn: loser == nil, winningTile: winningTile,
                            headline: headline, lines: lines, points: points, payments: payments,
                            cardHandID: cardHandID)
        result?.cardWay = cardWay
        result?.dealerKeeps = riichiOutcome?.dealerKeeps
        result?.handScores = handScores
        if rules == .indian {
            let groups = arrangement(of: seat)
            result?.arrangement = groups
        }
        if rules == .australian {
            let groups = australianArrangement(of: seat)
            result?.arrangement = groups
            let fishing = (0..<4).filter { $0 != seat && calling?[$0] == true }
            result?.readySeats = fishing
        }
        if rules == .filipino { result?.sidePayments = sidePaid }
        if rules == .british {
            // East keeps the deal by going out, up to three times running.
            let keeps = seat == dealer && (dealerStreak ?? 0) < 3
            result?.dealerKeeps = keeps
        }
        if rules == .singaporean {
            // The deal moves on after any win.
            result?.dealerKeeps = false
            result?.sidePayments = sidePaid
        }
        result?.sticksLeft = riichiOutcome?.sticksLeft
        result?.otherWinners = alsoWon.isEmpty ? nil : alsoWon
        claimWindow = nil
        current = seat
        phase = .finished
        ev.append(.won(seat))
        for other in alsoWon { ev.append(.won(other.seat)) }
    }

    /// Taiwanese: a player holding all eight flowers wins at once from everyone, and a player
    /// holding seven wins at once from whoever holds the eighth. Returns true if the hand ended.
    private mutating func settleFlowerWin(_ ev: inout [GameEvent]) -> Bool {
        if rules == .singaporean { return settleSingaporeFlowers(&ev) }
        guard rules == .taiwanese, phase != .finished else { return false }
        guard let winner = (0..<4).first(where: { players[$0].flowers.count >= 7 }) else { return false }
        var loser: Seat?
        if players[winner].flowers.count == 7 {
            // The eighth has to be in someone's hands, not still in the wall.
            guard let holder = (0..<4).first(where: { $0 != winner && !players[$0].flowers.isEmpty }) else { return false }
            loser = holder
        }
        let element: TaiwaneseTai = loser == nil ? .eightFlowers : .sevenFlowers
        var lines = [ScoreLine(name: element.name, detail: element.chineseName, points: element.tai)]
        var points = element.tai
        let dealerTai = TaiwaneseScorer.dealerTai(streak: dealerStreak ?? 0)
        if winner == dealer {
            points += dealerTai
            lines.append(ScoreLine(name: TaiwaneseTai.dealer.name, detail: TaiwaneseTai.dealer.chineseName, points: dealerTai))
        }
        var payments = [0, 0, 0, 0]
        for o in 0..<4 where o != winner && (loser == nil || loser == o) {
            let extra = o == dealer && winner != dealer ? dealerTai : 0
            let pay = TaiwaneseScorer.base + points + extra
            payments[o] -= pay
            payments[winner] += pay
            notePayment(from: o, to: winner, pay, "The base of \(TaiwaneseScorer.base) + \(points) tai" + (extra > 0 ? " + \(extra) as the dealer" : ""))
        }
        result = HandResult(winner: winner, loser: loser, selfDrawn: loser == nil, winningTile: nil,
                            headline: "\(points) tai", lines: lines, points: points, payments: payments, cardHandID: nil)
        claimWindow = nil
        current = winner
        phase = .finished
        ev.append(.won(winner))
        return true
    }

    // MARK: Filipino

    /// Filipino, with the joker: a player holding all four jokers wins on the spot ("pop eye"),
    /// paid as a plain hand drawn from the wall.
    private mutating func settlePopEye(_ ev: inout [GameEvent]) -> Bool {
        guard rules == .filipino, wildFace != nil, phase != .finished,
              let winner = (0..<4).first(where: { jokers(of: $0) == 4 }) else { return false }
        let points = FilipinoScorer.stake
        var payments = ledger ?? [0, 0, 0, 0]
        for o in 0..<4 where o != winner {
            let pay = 2 * points * (payoutMultiplier ?? 1)
            payments[o] -= pay
            payments[winner] += pay
            notePayment(from: o, to: winner, pay, "Pop eye: \(points), doubled as for a tile drawn from the wall" + ((payoutMultiplier ?? 1) > 1 ? ", doubled for the dice" : ""))
        }
        result = HandResult(winner: winner, loser: nil, selfDrawn: true, winningTile: nil, headline: "Pop eye",
                            lines: [ScoreLine(name: "Pop eye", detail: "all four jokers", points: points)],
                            points: points, payments: payments, cardHandID: nil)
        result?.sidePayments = sidePaid
        claimWindow = nil
        current = winner
        phase = .finished
        ev.append(.won(winner))
        return true
    }

    /// Filipino: a thirteenth flower is paid for by everyone at once, the one time.
    private mutating func payThirteenFlowers(_ seat: Seat, _ ev: inout [GameEvent]) {
        guard rules == .filipino, players[seat].flowers.count >= 13 else { return }
        let reason = FilipinoBonus.thirteenFlowers.name
        if sidePaid?.contains(where: { $0.seat == seat && $0.reason == reason }) == true { return }
        sidePay(seat, FilipinoBonus.thirteenFlowers.value, reason, &ev)
    }

    // MARK: Indian

    /// Indian: a player one tile from going out is fishing. The game marks it for them, each
    /// time a discard leaves the hand ready when it was not before.
    private mutating func noteFishing(_ seat: Seat, _ ev: inout [GameEvent]) {
        let ready = !waitingFaces(for: seat).isEmpty
        if ready && calling?[seat] != true { ev.append(.calling(seat, true)) }
        calling?[seat] = ready
    }

    /// Indian: the winner's concealed tiles, set by set and then the pair, so that sets
    /// running across the suits can be seen for what they are.
    private func arrangement(of seat: Seat) -> [[Int]]? {
        var pool = players[seat].hand
        let counts = pool.filter { !isWild($0) }.map(\.face).counts34
        guard let groups = IndianScorer.reading(counts, need: 4 - players[seat].melds.count, jokers: pool.filter(isWild).count) else { return nil }
        return groups.map { group in
            group.tiles.compactMap { face in
                guard let i = pool.firstIndex(where: { face == IndianScorer.joker ? isWild($0) : !isWild($0) && $0.face.index == face }) else { return nil }
                return pool.remove(at: i).id
            }
        }
    }

    // MARK: The breakdown

    /// Records one payment for the breakdown. The payments themselves are worked out where
    /// they always were; this only keeps the reason beside each.
    private mutating func notePayment(from: Seat?, to: Seat?, _ amount: Int, _ why: String) {
        guard amount > 0 else { return }
        paidSoFar = (paidSoFar ?? []) + [Transfer(from: from, to: to, amount: amount, why: why)]
    }

    /// Riichi: how a hand's han and fu become its basic points, in words.
    private func riichiBasis(_ score: HandScore, basic: Int) -> String {
        if let name = RiichiScorer.limitName(han: score.total, fu: score.fu, yakuman: score.yakuman) {
            return "\(name): \(basic) basic points, whatever the fu."
        }
        return "\(score.fu) fu × \(1 << (score.total + 2)) for \(score.total) han = \(basic) basic points."
    }

    /// Riichi: how one player's payment for a hand is reached from its basic points.
    private func riichiWhy(basic: Int, winner: Seat, payer: Seat, loser: Seat?, honba: Int) -> String {
        let times = loser != nil ? (winner == dealer ? 6 : 4) : (winner == dealer || payer == dealer ? 2 : 1)
        var why = "\(basic) basic points" + (times > 1 ? " × \(times)" : "")
        if basic * times % 100 != 0 { why += ", rounded up to the hundred" }
        if honba > 0 { why += " + \((loser != nil ? 300 : 100) * honba) for the counter\(honba == 1 ? "" : "s")" }
        return why
    }

    /// Records what `seat`'s hand came to, for the breakdown: the tiles set by set as `score`
    /// read them, and what they scored. `claimed` is a winning tile that is not in the hand
    /// (a second player winning on the same discard).
    private mutating func noteSheet(_ seat: Seat, won: Bool, score: HandScore? = nil, lines: [ScoreLine]? = nil,
                                    value: Int? = nil, headline: String? = nil, note: String? = nil, with claimed: Tile? = nil) {
        let p = players[seat]
        var pool = p.hand
        if let claimed, !pool.contains(where: { $0.id == claimed.id }) { pool.append(claimed) }
        pool.sort { ($0.face, $0.id) < ($1.face, $1.id) }
        // A hand that did not go out and was not scored: count what was finished in it.
        let held = !won && score == nil && lines == nil && value == nil ? heldScore(for: seat) : nil
        let score = score ?? held
        let made = score?.reading?.filter(\.melded) ?? []
        var groups = p.melds.enumerated().map { i, m in
            SheetGroup(kind: SheetGroup.Kind(rawValue: m.kind.rawValue) ?? .loose, tiles: m.tiles, melded: true, concealed: m.concealed,
                       value: made.indices.contains(i) ? made[i].value : nil)
        }
        var inHand = won ? readGroups(seat) ?? [] : []
        // A hand added to a game with no sheet of its own, where that is what was gone out
        // with: its tiles part by part, as the added hand reads them.
        if won, inHand.isEmpty, (score?.lines ?? lines)?.first?.detail.hasPrefix("an added hand") == true,
           let parts = arrangement(of: seat, sheet: addedHands) {
            inHand = parts.map { sheetGroup(of: $0) }
        }
        var rest = inHand.isEmpty ? pool : []
        if inHand.isEmpty, let reading = score?.reading?.filter({ !$0.melded }) {
            var fits = true
            for g in reading {
                var tiles: [Tile] = []
                for f in g.faces {
                    // The tile itself, or a wild tile standing for it. Vietnamese: the joker
                    // that can stand for it and for least else, or a flower that was gone out on.
                    let stand = rules == .vietnamese
                        ? rest.indices.filter { rest[$0].face.limitedJoker?.stands(for: f) == true }
                            .min { (rest[$0].face.limitedJoker?.reach ?? 0) < (rest[$1].face.limitedJoker?.reach ?? 0) }
                            ?? rest.firstIndex { isBonusTile($0.face) }
                        : rest.firstIndex(where: isWild)
                    guard let i = rest.firstIndex(where: { !isWild($0) && $0.face.index == f }) ?? stand else {
                        fits = false
                        break
                    }
                    tiles.append(rest.remove(at: i))
                }
                inHand.append(SheetGroup(kind: SheetGroup.Kind(rawValue: g.kind.rawValue) ?? .loose, tiles: tiles, melded: false,
                                         concealed: g.concealed, value: g.value, name: g.name))
            }
            if !fits {
                inHand = []
                rest = pool
            }
        }
        groups += inHand
        if !rest.isEmpty { groups.append(SheetGroup(kind: .loose, tiles: rest, melded: false, concealed: true)) }
        let waiting = !won && rules.isClassic && p.hand.count % 3 == 1 ? waitingFaces(for: seat) : []
        var sheet = HandSheet(seat: seat, wind: seatWind(seat), groups: groups, flowers: p.flowers, won: won,
                              winningTileID: won ? claimed?.id ?? lastDrawnID : nil, waiting: waiting,
                              lines: held == nil ? lines ?? score?.lines ?? [] : [], fu: score?.fuLines, value: value, headline: headline, note: note)
        sheet.held = held?.lines
        sheet.heldValue = held?.total
        if !won, let near = Coach.closest(self, seat: seat) {
            sheet.away = near.away
            sheet.nearest = near.nearest
        }
        sheetsSoFar = (sheetsSoFar ?? []).filter { $0.seat != seat } + [sheet]
    }

    /// What the finished parts of `seat`'s hand count for as it stands: the finished sets and
    /// the bonus tiles set aside. Nil under rules that have no such count (see `HeldScorer`).
    public func heldScore(for seat: Seat) -> HandScore? {
        guard RuleSet.countsHeld.contains(rules) else { return nil }
        var hand = HeldHand(concealed: handFaces(seat), melds: sets(of: seat), seatWind: seatWind(seat), prevalentWind: prevalentWind,
                            flowerTiles: players[seat].flowers.map(\.face), setsInHand: rules.setsInHand)
        switch rules {
        case .chinese: return HeldScorer.chinese(hand)
        case .hongKong: return HeldScorer.hongKong(hand)
        case .taiwanese: return HeldScorer.taiwanese(hand)
        case .singaporean: return HeldScorer.singaporean(hand)
        case .riichi:
            hand.dora = doraIndicators.map(RiichiScorer.dora(for:))
            hand.redInHand = players[seat].hand.filter(\.isRed).map(\.face)
            hand.redMelded = players[seat].melds.flatMap(\.tiles).filter(\.isRed).count
            if let state = riichi?[seat], state.declared { hand.riichi = state.double ? 2 : 1 }
            return HeldScorer.riichi(hand)
        case .sichuan: return HeldScorer.sichuan(hand)
        case .filipino: return HeldScorer.filipino(hand)
        case .vietnamese:
            let p = players[seat]
            hand.asideJokers = asideJokers?[seat] ?? []
            hand.bigFlowers = p.flowers.filter(\.face.isBigFlower).map { $0.frame ?? 0 }
            hand.heldJokers = (p.hand + p.melds.flatMap(\.tiles)).filter(\.face.isLimitedJoker).map { JokerTile($0.face, frame: $0.frame ?? 0) }
            hand.vietnamese = vietnamese ?? VietnameseSetup()
            hand.options = Set(houseRules ?? [])
            return HeldScorer.vietnamese(hand)
        default: return nil
        }
    }

    /// The winner's concealed tiles set by set, under the rules that read a hand in their own
    /// way: Indian (sets that run across the suits) and Australian (the parts of a hand on the sheet).
    private func readGroups(_ seat: Seat) -> [SheetGroup]? {
        let byID = Dictionary(uniqueKeysWithValues: players[seat].hand.map { ($0.id, $0) })
        func tiles(_ ids: [Int]) -> [Tile] { ids.compactMap { byID[$0] } }
        switch rules {
        case .indian:
            let hand = players[seat].hand
            guard let ids = arrangement(of: seat),
                  let kinds = IndianScorer.reading(hand.filter { !isWild($0) }.map(\.face).counts34, need: 4 - players[seat].melds.count,
                                                   jokers: hand.filter(isWild).count)?.map(\.kind),
                  kinds.count == ids.count else { return nil }
            return zip(kinds, ids).map { kind, ids in
                let shape: SheetGroup.Kind = kind == .pung ? .pung : kind == .kong ? .kong : kind == .chow ? .chow : kind.isSet ? .loose : .pair
                return SheetGroup(kind: shape, tiles: tiles(ids), melded: false, concealed: true, name: kind.name)
            }
        case .australian:
            return australianArrangement(of: seat)?.map { sheetGroup(of: tiles($0)) }
        case .american:
            // The line of the card that was made, group by group in the order the card writes
            // it, with the jokers where they stand in.
            let hand = players[seat].hand
            let tally = AmericanCard.tally(hand.map(\.face))
            guard let match = card.winningHand(counts: tally.counts, jokers: tally.jokers, exposures: exposures(of: seat)),
                  let made = match.variant.layout(hand: hand.map(\.face), melds: players[seat].melds) else { return nil }
            var pool = hand
            var out: [SheetGroup] = []
            var lastWasSingle = false
            for group in made.groups where !group.onTable {
                var part: [Tile] = []
                for slot in group.slots {
                    guard case .held(let face) = slot, let i = pool.firstIndex(where: { $0.face == face }) else { return nil }
                    part.append(pool.remove(at: i))
                }
                // Single tiles that follow one another stand together, as the card prints them.
                if part.count == 1, lastWasSingle {
                    out[out.count - 1].tiles += part
                } else {
                    let kind: SheetGroup.Kind = [2: .pair, 3: .pung, 4: .kong, 5: .quint, 6: .sextet][part.count] ?? .loose
                    out.append(SheetGroup(kind: kind, tiles: part, melded: false, concealed: true))
                }
                lastWasSingle = part.count == 1
            }
            return pool.isEmpty ? out : nil
        default:
            return nil
        }
    }

    /// Tiles that make one part of a hand, as a group of the breakdown: a pair, a pung, a
    /// kong or a chow where that is what they are, and otherwise tiles that go together.
    private func sheetGroup(of part: [Tile]) -> SheetGroup {
        let faces = part.map(\.face)
        var kind = SheetGroup.Kind.loose
        if Set(faces).count == 1 {
            kind = [2: .pair, 3: .pung, 4: .kong][part.count] ?? .loose
        } else if part.count == 3, let suit = faces[0].suit, faces.allSatisfy({ $0.suit == suit }),
                  faces.map(\.index).sorted() == Array(faces.map(\.index).min()!...faces.map(\.index).min()! + 2) {
            kind = .chow
        }
        return SheetGroup(kind: kind, tiles: part, melded: false, concealed: true)
    }

    /// The winner's concealed tiles part by part, as the first hand of `sheet` they make
    /// reads them.
    private func arrangement(of seat: Seat, sheet: [AustralianHand]) -> [[Tile]]? {
        var pool = players[seat].hand
        let counts = pool.map(\.face).counts34
        guard !pool.contains(where: { $0.face.index >= TileFace.playableCount }),
              let hand = AustralianScorer.made(counts, melds: sets(of: seat), sheet: sheet, seat: seatWind(seat), valued: true),
              let groups = AustralianScorer.reading(hand, counts: counts, melds: sets(of: seat), seat: seatWind(seat)) else { return nil }
        var out: [[Tile]] = []
        for group in groups {
            var part: [Tile] = []
            for face in group {
                guard let i = pool.firstIndex(where: { $0.face.index == face }) else { return nil }
                part.append(pool.remove(at: i))
            }
            out.append(part)
        }
        return pool.isEmpty ? out : nil
    }

    /// Once the hand is over, completes the record of it: a sheet for every player, and the
    /// payments one by one, kept only if they add up to exactly what was paid.
    private mutating func closeHand() {
        guard phase == .finished, let r = result, r.sheets == nil else { return }
        for s in 0..<4 where sheetsSoFar?.contains(where: { $0.seat == s }) != true {
            if r.winner == s {
                // A hand won without being scored tile by tile: all the flowers, pop eye.
                noteSheet(s, won: true, lines: r.lines, value: r.points, headline: r.headline)
            } else if let other = r.otherWinners?.first(where: { $0.seat == s }) {
                noteSheet(s, won: true, lines: other.lines, value: other.points, headline: other.headline)
            } else if rules == .australian {
                let fishing = calling?[s] == true && australianFishingScores(drawn: r.winner == nil)
                let lines = (fishing ? [australianFishingLine(for: s)] : []) + australianLines(for: s, drawn: r.winner == nil)
                noteSheet(s, won: false, lines: lines, value: lines.reduce(0) { $0 + $1.points })
            } else {
                noteSheet(s, won: false, note: r.readySeats.map { $0.contains(s) ? "Ready" : "Not ready" })
            }
        }
        result?.sheets = (sheetsSoFar ?? []).sorted { $0.seat < $1.seat }
        let paid = paidSoFar ?? []
        result?.transfers = Transfer.net(paid) == r.payments ? paid : nil
    }

    // MARK: Added hands

    /// The hands in play, worked out from the sets chosen for this game. Nil when nothing was
    /// added and the game is as it comes.
    public var playedHands: PlayedHands? {
        guard let choice = handChoice, rules != .american else { return nil }
        switch rules {
        case .australian: return choice.played(rules: rules, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        default: return choice.played(rules: rules, own: [])
        }
    }

    /// Australian: the sheet being played from, in the order that settles a tie. Where a hand
    /// must be worth a set amount to go out, the hands that cannot be are not on it.
    public var sheet: [AustralianHand] {
        guard rules == .australian else { return [] }
        return HandCache.shared.hands(wholeSheet, of: handChoice, rules: rules, atLeast: tableMinimum, plain: plainHandValue)
    }

    /// Australian: the sheet with the hands a minimum has put out of play still on it.
    public var wholeSheet: [AustralianHand] {
        guard rules == .australian else { return [] }
        return playedHands?.hands ?? AustralianScorer.hands
    }

    /// The hands added to a game that has no sheet of its own: each is a complete hand worth
    /// a fixed amount. Where a hand must be worth a set amount to go out, the ones that
    /// cannot be are left out.
    public var addedHands: [AustralianHand] {
        guard rules != .australian else { return [] }
        return HandCache.shared.hands(wholeAddedHands, of: handChoice, rules: rules, atLeast: tableMinimum, plain: nil)
    }

    /// The added hands with those a minimum has put out of play still among them.
    public var wholeAddedHands: [AustralianHand] {
        guard rules != .australian else { return [] }
        return playedHands?.hands ?? []
    }

    /// A hand `seat`'s tiles make, with `claimed` added, that is out of play because it is
    /// worth less than a hand needs to go out: its name and what it would have been worth.
    /// Nil where the table set no minimum, or where the tiles make a hand that can go out.
    public func handUnderMinimum(for seat: Seat, with claimed: Tile? = nil) -> (name: String, worth: Int, concealedOnly: Bool)? {
        let least = tableMinimum
        guard least > 0 else { return nil }
        if rules == .american {
            guard americanMatch(for: seat, claimed: claimed) == nil else { return nil }
            var faces = players[seat].hand.map(\.face)
            if let t = claimed { faces.append(t.face) }
            let (counts, jokers) = AmericanCard.tally(faces)
            guard let match = wholeCard.winningHand(counts: counts, jokers: jokers, exposures: exposures(of: seat)),
                  match.hand.value < least else { return nil }
            return (match.hand.title, match.hand.value, false)
        }
        guard rules.isClassic else { return nil }
        let faces = handFaces(seat) + [claimed?.face].compactMap { $0 }
        guard !faces.contains(where: { $0.index >= TileFace.playableCount }) else { return nil }
        let counts = faces.counts34
        let melds = sets(of: seat)
        let whole = rules == .australian ? wholeSheet : wholeAddedHands
        let inPlay = rules == .australian ? sheet : addedHands
        let wind = seatWind(seat)
        let done = rules == .australian ? crossed(seat) : []
        // A hand still in play that these tiles make comes first: it can go out.
        if AustralianScorer.made(counts, melds: melds, crossed: done, sheet: inPlay, seat: wind) != nil { return nil }
        guard let hand = AustralianScorer.made(counts, melds: melds, crossed: done, sheet: whole, seat: wind, valued: true) else { return nil }
        let claimedSets = melds.contains { !($0.kind == .kong && $0.concealed) }
        guard let worth = hand.value.map({ $0.won(exposed: claimedSets) }) ?? plainHandValue, worth < least else { return nil }
        return (hand.name, worth, (hand.value?.value ?? worth) >= least)
    }

    /// A hand of this game's sheet, or one added to it, by its number.
    public func sheetHand(_ id: Int) -> AustralianHand? {
        if rules == .australian, handChoice == nil { return id >= 0 && id < AustralianScorer.hands.count ? AustralianScorer.hands[id] : nil }
        return (rules == .australian ? sheet : addedHands).first { $0.id == id }
    }

    // MARK: Australian

    /// Australian: what a player left one tile from going out scores for it. In the festival
    /// count that is the same whatever they were fishing for. Where hands score their own
    /// values, it is the most any hand they are one tile from gives for fishing: the amount
    /// its set says, or two fifths of its value.
    public func australianFishingLine(for seat: Seat) -> ScoreLine {
        guard let plain = plainHandValue else {
            return ScoreLine(name: "Fishing", detail: "one tile from going out", points: AustralianScorer.fishing)
        }
        let melds = sets(of: seat)
        let claimed = melds.contains { !($0.kind == .kong && $0.concealed) }
        let counts = handFaces(seat).counts34
        let done = crossed(seat)
        var best: (points: Int, name: String)?
        for hand in sheet where !done.contains(hand.id) {
            guard AustralianScorer.distance(hand, counts: counts, melds: melds, seat: seatWind(seat)) == 1 else { continue }
            let worth = hand.value.map { $0.fished(exposed: claimed) ?? $0.won(exposed: claimed) * 2 / 5 } ?? plain * 2 / 5
            if worth > (best?.points ?? -1) { best = (worth, hand.name) }
        }
        return ScoreLine(name: "Fishing", detail: best.map { "one tile from \($0.name)" } ?? "one tile from going out", points: best?.points ?? plain * 2 / 5)
    }

    /// Australian: what each seat adds to its own score when the hand ends. The winner has
    /// `worth`. Everyone else has their own flowers and any bouquet, and a player who was
    /// fishing has the fishing points and a point for each kong as well.
    private func australianPoints(winner: Seat?, worth: Int) -> [Int] {
        (0..<4).map { s in
            if s == winner { return worth }
            var total = australianLines(for: s, drawn: winner == nil).reduce(0) { $0 + $1.points }
            if calling?[s] == true, australianFishingScores(drawn: winner == nil) { total += australianFishingLine(for: s).points }
            return total
        }
    }

    /// Australian: what a player who did not go out scores, line by line, without the fishing
    /// points themselves.
    /// `drawn` says whether nobody went out; left out, it is read from the hand's result.
    public func australianLines(for seat: Seat, drawn: Bool? = nil) -> [ScoreLine] {
        // Where hands score their own values, nothing else is counted.
        guard plainHandValue == nil else { return [] }
        var lines = AustralianScorer.bonusLines(flowers: players[seat].flowers.map(\.face), seat: seatWind(seat))
        let nobodyWon = drawn ?? (result != nil && result?.winner == nil)
        if calling?[seat] == true, australianFishingScores(drawn: nobodyWon) { lines += AustralianScorer.kongLines(sets(of: seat)) }
        return lines
    }

    /// Australian: whether a player left one tile from a hand scores for it. Where the option
    /// says so, not in a hand that nobody won.
    public func australianFishingScores(drawn: Bool) -> Bool {
        !(drawn && houseRules?.contains(.australianDrawScoresNoFishing) == true)
    }

    /// Australian: whether a claimed set of this kind, added to those `seat` has on the table,
    /// would leave any hand on the sheet to play for.
    public func australianLeavesAHand(_ kind: ChineseMeld.Kind, _ face: TileFace, for seat: Seat) -> Bool {
        var low = face
        if kind == .chow, let suit = face.suit, let rank = face.rank { low = .suited(suit, min(rank, 7)) }
        return AustralianScorer.canStillMake(sets(of: seat) + [ChineseMeld(kind, low)], crossed: crossed(seat), sheet: sheet, seat: seatWind(seat))
    }

    /// Australian: the hand `seat`'s tiles make, with `claimed` added, if nothing on their sheet
    /// were crossed off. For saying why a hand that looks complete cannot go out.
    public func australianHandHeld(by seat: Seat, with claimed: Tile? = nil) -> AustralianHand? {
        let faces = handFaces(seat) + [claimed?.face].compactMap { $0 }
        return AustralianScorer.made(faces.counts34, melds: sets(of: seat), sheet: sheet, seat: seatWind(seat))
    }

    /// Australian: the hands on the sheet nearest to `seat`'s tiles, nearest first.
    public func australianPlans(for seat: Seat, limit: Int = 4) -> [(hand: AustralianHand, away: Int)] {
        guard rules == .australian else { return [] }
        return AustralianScorer.nearest(handFaces(seat).counts34, melds: sets(of: seat), crossed: crossed(seat), limit: limit,
                                        sheet: sheet, seat: seatWind(seat))
    }

    /// Australian: a hand on the sheet laid out with this player's tiles, showing what is in
    /// place and what is still to come.
    public func australianLayout(_ hand: AustralianHand, for seat: Seat) -> AustralianLayout? {
        guard rules.isClassic else { return nil }
        return AustralianScorer.layout(hand, counts: handFaces(seat).counts34, melds: sets(of: seat), seat: seatWind(seat))
    }

    /// Australian: the winner's concealed tiles, part by part as the hand reads them.
    private func australianArrangement(of seat: Seat) -> [[Int]]? {
        var pool = players[seat].hand
        guard let hand = AustralianScorer.made(pool.map(\.face).counts34, melds: sets(of: seat), crossed: crossed(seat), sheet: sheet,
                                               seat: seatWind(seat), valued: plainHandValue != nil),
              let groups = AustralianScorer.reading(hand, counts: pool.map(\.face).counts34, melds: sets(of: seat), seat: seatWind(seat)) else { return nil }
        return groups.map { group in
            group.compactMap { face in
                guard let i = pool.firstIndex(where: { $0.face.index == face }) else { return nil }
                return pool.remove(at: i).id
            }
        }
    }

    // MARK: British

    /// British: a player one tile from going out has to say so. The game says it for them,
    /// each time their discard leaves the hand ready when it was not before.
    private mutating func noteCalling(_ seat: Seat, threwDrawn: Bool, _ ev: inout [GameEvent]) {
        thrownCount?[seat] += 1
        let ready = !waitingFaces(for: seat).isEmpty
        if thrownCount?[seat] == 1 {
            steady?[seat] = ready && players[seat].melds.isEmpty
        } else if !threwDrawn {
            steady?[seat] = false
        }
        if ready && calling?[seat] != true {
            let p = players[seat]
            let special = BritishScorer.fishing(concealed: p.hand.map(\.face), melds: sets(of: seat), seat: seatWind(seat), round: prevalentWind)
            ev.append(.calling(seat, special.map { $0.worth != .threeDoubles } ?? false))
        }
        calling?[seat] = ready
    }

    /// British: "letting off a cannon". The player who throws the winning tile into a hand
    /// that was plainly dangerous pays for everyone.
    private func britishCannon(_ seat: Seat, claimed: Tile?, loser: Seat?, rob: Bool) -> (seat: Seat, why: String)? {
        guard let tile = claimed, let from = loser, !rob else { return nil }
        let shown = players[seat].melds.filter { !$0.concealed }
        guard shown.count >= 3 else { return nil }
        let face = tile.face
        func major(_ f: TileFace) -> Bool { f.rank == 1 || f.rank == 9 }
        if let suit = face.suit, shown.allSatisfy({ $0.face.suit == suit }) {
            return (from, "Threw the suit to nine tiles of it on show")
        }
        if face.wind != nil, shown.filter({ $0.kind != .chow && $0.face.wind != nil }).count >= 3 {
            return (from, "Threw the fourth wind to three sets of winds on show")
        }
        if major(face), shown.allSatisfy({ $0.kind != .chow && major($0.face) }) {
            return (from, "Threw a one or nine to three sets of them on show")
        }
        if BritishScorer.green.contains(face.index), shown.allSatisfy({ m in m.tiles.allSatisfy { BritishScorer.green.contains($0.face.index) } }) {
            return (from, "Threw a green tile to three green sets on show")
        }
        return nil
    }

    // MARK: Singaporean

    /// Pays `seat` at once: `each` from every other player.
    private mutating func sidePay(_ seat: Seat, _ amount: Int, _ reason: String, _ ev: inout [GameEvent]) {
        let each = amount * (payoutMultiplier ?? 1)
        for o in 0..<4 { ledger?[o] += o == seat ? 3 * each : -each }
        for o in 0..<4 where o != seat { notePayment(from: o, to: seat, each, "Paid at once: \(reason.prefix(1).lowercased() + reason.dropFirst())") }
        sidePaid = (sidePaid ?? []) + [SidePayment(seat: seat, each: each, reason: reason)]
        ev.append(.bonusPaid(seat, 3 * each, reason))
    }

    /// Singaporean: pairs and sets of bonus tiles are paid the moment they are complete. A
    /// pair is worth 2 from everyone, or 4 if it came in the deal; a whole set is worth 4.
    private mutating func payBonuses(_ seat: Seat, initial: Bool, _ ev: inout [GameEvent]) {
        guard rules == .singaporean else { return }
        let held = Set(players[seat].flowers.map(\.face.index))
        let own = seatWind(seat).rawValue
        let due: [(String, Set<Int>, Int)] = [
            ("Cat and mouse", [43, 44], initial ? 4 : 2),
            ("Rooster and centipede", [45, 46], initial ? 4 : 2),
            ("Own flower and season", [34 + own, 38 + own], initial ? 4 : 2),
            ("All four animals", [43, 44, 45, 46], 4),
            ("All four flowers", [34, 35, 36, 37], 4),
            ("All four seasons", [38, 39, 40, 41], 4),
        ]
        for (reason, tiles, each) in due where held.isSuperset(of: tiles) {
            if sidePaid?.contains(where: { $0.seat == seat && $0.reason == reason }) == true { continue }
            sidePay(seat, each, reason, &ev)
        }
    }

    /// Singaporean: this tile has already been thrown since `seat` last drew or called, so
    /// they may not win or pung on it yet.
    public func hasGoneBy(_ face: TileFace, for seat: Seat) -> Bool {
        letGo?[seat].contains(face.index) ?? false
    }

    /// Singaporean: this is the tile `seat` threw last, which they may not chow back.
    public func threwLast(_ face: TileFace, seat: Seat) -> Bool {
        (lastThrown?[seat] ?? nil) == face.index
    }

    private func shownTai(_ seat: Seat) -> Int {
        SingaporeScorer.shownTai(bonus: players[seat].flowers.map(\.face),
                                 pungs: players[seat].melds.filter { $0.kind != .chow }.map(\.face),
                                 seat: seatWind(seat), round: prevalentWind)
    }

    private mutating func noteGoneBy(_ tile: Tile) {
        guard letGo != nil else { return }
        for s in 0..<4 { letGo?[s].append(tile.face.index) }
    }

    /// Singaporean: a player who feeds the pung that completes the dragons or the winds, or
    /// that takes what an opponent has on show to the limit, answers for that hand.
    private mutating func noteFeeder(_ seat: Seat, of face: TileFace, from: Seat) {
        guard rules == .singaporean else { return }
        let sets = players[seat].melds.filter { $0.kind != .chow }.map(\.face)
        var liable = (face.dragon != nil && sets.filter { $0.dragon != nil }.count == 3)
            || (face.wind != nil && sets.filter { $0.wind != nil }.count == 4)
        if SingaporeScorer.honorTai(face, seat: seatWind(seat), round: prevalentWind) > 0, shownTai(seat) >= SingaporeScorer.limit {
            liable = true
        }
        if liable { payAll?[seat] = from }
    }

    /// Singaporean: who, if anyone, pays this win for everybody, and why.
    private func singaporeLiable(_ seat: Seat, claimed: Tile?, loser: Seat?, rob: Bool, _ score: HandScore) -> (Seat, String)? {
        let fed = payAll?[seat] ?? nil
        guard let tile = claimed, let from = loser, !rob else {
            if loser == nil, let fed { return (fed, "Fed the set that made the hand") }
            return nil
        }
        if fed == from { return (from, "Fed the set that made the hand") }
        let p = players[seat]
        let face = tile.face
        let sets = p.melds.filter { $0.kind != .chow }.map(\.face)
        let makesPung = p.hand.filter { $0.face == face }.count >= 2
        if makesPung, face.dragon != nil, sets.filter({ $0.dragon != nil }).count == 2 { return (from, "Threw the third dragon") }
        if makesPung, face.wind != nil, sets.filter({ $0.wind != nil }).count == 3 { return (from, "Threw the fourth wind") }
        let worth = SingaporeScorer.honorTai(face, seat: seatWind(seat), round: prevalentWind)
        if worth > 0, shownTai(seat) + (makesPung ? worth : 0) >= SingaporeScorer.limit {
            return (from, "Threw a scoring tile to a hand showing the limit")
        }
        if let suit = face.suit, p.melds.count >= 3, p.melds.allSatisfy({ $0.face.suit == suit }),
           score.lines.contains(where: { $0.name == SingaporeTai.fullColor.name }) {
            return (from, "Threw the suit to three sets of it on show")
        }
        let fresh = !players.contains { $0.discards.contains { $0.face == face && $0.id != tile.id } }
        if fresh, wall.count - reserve < 4 { return (from, "Threw a tile nobody had discarded, with the wall almost gone") }
        return nil
    }

    /// Singaporean: the wall is down to its last fifteen tiles and nobody has won. What was
    /// paid on the spot stands. The deal moves on only if someone made a kong.
    private mutating func singaporeDraw(_ ev: inout [GameEvent]) {
        phase = .finished
        claimWindow = nil
        result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                            headline: "The wall ran out — no winner", lines: [], points: 0,
                            payments: ledger ?? [0, 0, 0, 0], cardHandID: nil)
        result?.dealerKeeps = kongDeclared != true
        result?.sidePayments = sidePaid
        ev.append(.wallExhausted)
    }

    /// Singaporean: a hand won outright, without a complete hand, at the limit.
    private mutating func singaporeInstantWin(_ winner: Seat, _ element: SingaporeTai, loser: Seat?, _ ev: inout [GameEvent]) {
        let limit = SingaporeScorer.limit
        let lines = [ScoreLine(name: element.name, detail: element.chineseName, points: element.tai),
                     ScoreLine(name: "Limit", detail: "No hand counts for more than \(limit) tai", points: limit - element.tai)]
        let base = SingaporeScorer.base(tai: limit)
        var payments = ledger ?? [0, 0, 0, 0]
        for o in 0..<4 where o != winner {
            let pay = loser == nil || loser == o ? 2 * base : base
            payments[o] -= pay
            payments[winner] += pay
            notePayment(from: o, to: winner, pay, "\(limit) tai is \(base)" + (pay == 2 * base ? ", doubled" : ""))
        }
        result = HandResult(winner: winner, loser: loser, selfDrawn: loser == nil, winningTile: nil,
                            headline: "\(limit) tai", lines: lines, points: limit, payments: payments, cardHandID: nil)
        result?.dealerKeeps = false
        result?.sidePayments = sidePaid
        claimWindow = nil
        current = winner
        phase = .finished
        ev.append(.won(winner))
    }

    /// Singaporean: all eight flowers and seasons win at once, paid as a self-drawn hand. Seven
    /// win as soon as another player has the eighth, which is handed over; that player pays as
    /// if they had thrown the winning tile.
    private mutating func settleSingaporeFlowers(_ ev: inout [GameEvent]) -> Bool {
        guard phase != .finished else { return false }
        func flowers(_ s: Seat) -> Int { players[s].flowers.filter { $0.face.isFlower }.count }
        guard let winner = (0..<4).first(where: { flowers($0) >= 7 }) else { return false }
        var loser: Seat?
        if flowers(winner) == 7 {
            guard let holder = (0..<4).first(where: { $0 != winner && flowers($0) > 0 }),
                  let i = players[holder].flowers.firstIndex(where: { $0.face.isFlower }) else { return false }
            players[winner].flowers.append(players[holder].flowers.remove(at: i))
            loser = holder
        }
        singaporeInstantWin(winner, loser == nil ? .eightFlowers : .sevenFlowers, loser: loser, &ev)
        return true
    }

    /// Singaporean, where that rule is played: pungs or kongs of all three dragons, or of all
    /// four winds, win on the spot. `from` is the player whose discard completed them.
    private mutating func settleSetWin(_ seat: Seat, from: Seat?, _ ev: inout [GameEvent]) -> Bool {
        guard rules == .singaporean, plays(.instantSets), phase != .finished else { return false }
        let sets = players[seat].melds.filter { $0.kind != .chow }.map(\.face)
        if sets.filter({ $0.dragon != nil }).count == 3 {
            singaporeInstantWin(seat, .bigDragons, loser: from, &ev)
        } else if sets.filter({ $0.wind != nil }).count == 4 {
            singaporeInstantWin(seat, .bigWinds, loser: from, &ev)
        } else {
            return false
        }
        return true
    }

    // MARK: Sichuan

    /// Sichuan: a kong is paid for at once: 2 for a concealed kong (from everyone still
    /// playing) or one made on a discard (from the discarder), 1 for adding to a pung.
    private mutating func payForKong(to seat: Seat, from payers: [Seat], each: Int, face: TileFace? = nil, _ ev: inout [GameEvent]) {
        if rules == .singaporean {
            kongDeclared = true
            sidePay(seat, 2, "Kong of \(face?.name() ?? "four")", &ev)
            return
        }
        if rules == .filipino {
            // One payer means the kang was made on that player's discard; otherwise two for a
            // secret, one for adding to a pong (as the Sichuan amounts are passed in).
            let bonus: FilipinoBonus = payers.count == 1 ? .openKong : each == 2 ? .secretKong : .sagasa
            let made = players[seat].melds.filter { $0.kind == .kong }.count
            let what = bonus == .secretKong ? bonus.name : "\(bonus.name) of \(face?.name() ?? "four")"
            sidePay(seat, bonus.value, made > 1 && bonus == .secretKong ? "\(what) (\(made))" : what, &ev)
            return
        }
        guard rules == .sichuan, !payers.isEmpty else { return }
        for p in payers {
            ledger?[p] -= each * SichuanScorer.base
            notePayment(from: p, to: seat, each * SichuanScorer.base, "Paid at once: kong\(face.map { " of \($0.name())" } ?? "")")
        }
        ledger?[seat] += each * SichuanScorer.base * payers.count
        kongMoney?.append(KongPayment(to: seat, payers: payers, each: each * SichuanScorer.base))
        ev.append(.kongPaid(seat, each * SichuanScorer.base * payers.count))
    }

    /// Sichuan: one or more players win. They are paid at once and drop out, and the rest
    /// play on until three have won or the wall is gone.
    private mutating func sichuanWin(_ winners: [Seat], claimed: Tile?, loser: Seat?, rob: Bool, _ ev: inout [GameEvent]) {
        var shown = false
        for seat in winners {
            guard let score = handScore(for: seat, claimed: claimed, robbing: rob) else { continue }
            let value = SichuanScorer.value(fan: score.points)
            // A discard is paid for by whoever threw it; a self-drawn hand by everyone still in.
            let payers = loser.map { [$0] } ?? (0..<4).filter { $0 != seat && !hasWon($0) }
            for p in payers {
                ledger?[p] -= value
                notePayment(from: p, to: seat, value, "\(score.points) fan is \(value)" + (loser == nil ? ", from everyone still playing" : ", from whoever threw the tile"))
            }
            ledger?[seat] += value * payers.count
            winRecords?.append(OtherWinner(seat: seat, headline: "\(score.points) fan", lines: score.lines, points: score.points))
            if let t = claimed, let from = loser, !shown {
                // The tile goes to the first winner's hand, so that the finished hand can be shown.
                players[from].discards.removeAll { $0.id == t.id }
                discardOrder?.removeAll { $0 == t.id }
                players[from].hand.removeAll { $0.id == t.id }
                players[seat].hand.append(t)
                shown = true
            }
            noteSheet(seat, won: true, score: score, value: score.points, headline: "\(score.points) fan", with: claimed)
        }
        for seat in winners {
            wonSeats?.append(seat)
            ev.append(.won(seat))
        }
        claimWindow = nil
        lastDiscard = nil
        let stillIn = (0..<4).filter { !hasWon($0) }
        if stillIn.count <= 1 || wallIsSpent {
            endSichuanHand(&ev)
            return
        }
        draw(next(after: winners.last ?? current), replacement: false, &ev)
    }

    /// Sichuan: the hand is over. If the wall ran out with players still in, those holding
    /// the suit they gave up pay the ready players the most a hand can be worth, those who are
    /// not ready pay each ready player what that hand could have won, and anyone not ready
    /// hands back what they were paid for kongs.
    private mutating func endSichuanHand(_ ev: inout [GameEvent]) {
        guard phase != .finished else { return }
        let stillIn = (0..<4).filter { !hasWon($0) }
        var note: String?
        if stillIn.count >= 2 {
            let pigs = stillIn.filter { s in
                guard let gone = voided?[s] ?? nil else { return false }
                return players[s].hand.contains { $0.face.suit == gone }
            }
            var worth: [Seat: Int] = [:]
            for s in stillIn where !pigs.contains(s) {
                if let best = waits(for: s).map({ max($0.onDiscard, $0.selfDrawn) }).max() { worth[s] = SichuanScorer.value(fan: best) }
            }
            let ready = stillIn.filter { worth[$0] != nil }
            let unready = stillIn.filter { !pigs.contains($0) && worth[$0] == nil }
            for r in ready {
                for p in pigs {
                    let pay = SichuanScorer.value(fan: SichuanScorer.cap)
                    ledger?[p] -= pay
                    ledger?[r] += pay
                    notePayment(from: p, to: r, pay, "Still holding the suit given up: the most a hand can be worth")
                }
                for u in unready {
                    ledger?[u] -= worth[r] ?? 0
                    ledger?[r] += worth[r] ?? 0
                    notePayment(from: u, to: r, worth[r] ?? 0, "Not ready: what the ready hand could have won")
                }
            }
            for k in kongMoney ?? [] where pigs.contains(k.to) || unready.contains(k.to) {
                for p in k.payers {
                    ledger?[p] += k.each
                    notePayment(from: k.to, to: p, k.each, "Kong money handed back, for not being ready at the end")
                }
                ledger?[k.to] -= k.each * k.payers.count
            }
            for s in stillIn {
                noteSheet(s, won: false, note: pigs.contains(s) ? "Still holding the suit given up" : ready.contains(s) ? "Ready" : "Not ready")
            }
            func names(_ seats: [Seat]) -> String { seats.map { "@\($0)" }.joined(separator: ", ") }
            var parts: [String] = []
            if !ready.isEmpty { parts.append("Ready: \(names(ready))") }
            if !unready.isEmpty { parts.append("Not ready: \(names(unready))") }
            if !pigs.isEmpty { parts.append("Still holding the suit they gave up: \(names(pigs))") }
            note = parts.joined(separator: ". ")
        }
        let wins = winRecords ?? []
        result = HandResult(winner: wins.first?.seat, loser: nil, selfDrawn: false, winningTile: nil,
                            headline: wins.first?.headline ?? "The wall ran out", lines: wins.first?.lines ?? [],
                            points: wins.first?.points ?? 0, payments: ledger ?? [0, 0, 0, 0], cardHandID: nil)
        result?.otherWinners = wins.count > 1 ? Array(wins.dropFirst()) : nil
        result?.note = note
        result?.title = wins.isEmpty ? "Drawn hand" : nil
        // The first to win deals next; if nobody did, the deal stays where it is.
        let next = wins.first?.seat ?? dealer
        result?.nextDealer = next
        claimWindow = nil
        phase = .finished
    }

    /// Riichi: the hand is called off. Nothing is paid except the riichi stakes already
    /// declared, which stay on the table, and the dealer keeps the deal.
    private mutating func abortHand(_ reason: String, _ ev: inout [GameEvent]) {
        var payments = [0, 0, 0, 0]
        var pot = sticks ?? 0
        for s in 0..<4 where riichi?[s].declared == true {
            payments[s] -= 1000
            pot += 1
            notePayment(from: s, to: nil, 1000, "Riichi stake, left on the table for the next winner")
        }
        result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                            headline: "Abortive draw", lines: [], points: 0, payments: payments, cardHandID: nil,
                            dealerKeeps: true, sticksLeft: pot, note: reason)
        claimWindow = nil
        phase = .finished
        ev.append(.aborted(reason))
    }

    /// Riichi: when the wall runs out, players with a ready hand collect from those without:
    /// 3,000 in all. Riichi stakes stay on the table, and the dealer keeps the deal if ready.
    private mutating func settleExhaustiveDraw() {
        let ready = (0..<4).filter { !waitingFaces(for: $0).isEmpty }
        var payments = [0, 0, 0, 0]
        // A player whose every discard was a terminal or an honor, none of them called by
        // anyone, is paid as for a self-drawn mangan. That replaces the ready-hand payments.
        let outside = (0..<4).filter { s in
            guard let all = thrown?[s], !all.isEmpty, players[s].discards.count == all.count else { return false }
            return all.allSatisfy { $0.isHonor || $0.isTerminal }
        }
        var note: String?
        if !outside.isEmpty {
            for s in outside {
                let pay = RiichiScorer.payments(basic: 2000, winner: s, dealer: dealer, loser: nil)
                for i in 0..<4 { payments[i] += pay[i] }
                for i in 0..<4 where i != s { notePayment(from: i, to: s, -pay[i], "A mangan for discarding only terminals and honors") }
            }
            note = "A mangan for discarding only terminals and honors, none of them called: " + outside.map { "@\($0)" }.joined(separator: " and ")
        } else if (1...3).contains(ready.count) {
            for s in 0..<4 {
                payments[s] = ready.contains(s) ? 3000 / ready.count : -3000 / (4 - ready.count)
                if ready.contains(s) {
                    notePayment(from: nil, to: s, payments[s], "Ready: a share of the 3,000")
                } else {
                    notePayment(from: s, to: nil, -payments[s], "Not ready: a share of the 3,000 paid to those who were")
                }
            }
        }
        var pot = sticks ?? 0
        for s in 0..<4 where riichi?[s].declared == true {
            payments[s] -= 1000
            pot += 1
            notePayment(from: s, to: nil, 1000, "Riichi stake, left on the table for the next winner")
        }
        result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                            headline: "Exhaustive draw", lines: [], points: 0, payments: payments, cardHandID: nil,
                            dealerKeeps: ready.contains(dealer), sticksLeft: pot, readySeats: ready, note: note)
    }

    /// Riichi: the player answerable for a big three dragons or big four winds, if all the
    /// dragon (or wind) sets were called and the last of them completed the hand's value.
    private func liableSeat(for seat: Seat, _ score: HandScore) -> Seat? {
        guard score.yakuman > 0 else { return nil }
        let names = Set(score.lines.map(\.name))
        let melds = players[seat].melds
        func feeder(of faces: ClosedRange<Int>, name: RiichiYaku) -> Seat? {
            guard names.contains(name.name) else { return nil }
            let sets = melds.filter { faces.contains($0.face.index) && $0.kind != .chow }
            // Every one of them on the table, and the last one taken from a discard.
            guard sets.count == faces.count, let last = sets.last else { return nil }
            return last.from
        }
        return feeder(of: 31...33, name: .daisangen) ?? feeder(of: 27...30, name: .daisuushii)
    }

    // MARK: Vietnamese

    /// The Vietnamese jokers in `seat`'s hand.
    func limitedJokers(of seat: Seat) -> [LimitedJoker] {
        players[seat].hand.compactMap(\.face.limitedJoker)
    }

    /// No flower or joker of this seat's has been laid down, as a bonus tile or in a set on
    /// the table. Only then may it throw one.
    public func mayThrowSpecial(_ seat: Seat) -> Bool {
        players[seat].flowers.isEmpty && !players[seat].melds.contains { $0.tiles.contains(where: isWild) }
    }

    /// The player has thrown three flowers or jokers safely, has laid none down, and holds
    /// nothing but suit tiles: any suit tile now wins, whatever the hand.
    public func canWinByDiscarding(_ seat: Seat) -> Bool {
        let p = players[seat]
        return (thrownSpecial?[seat].count ?? 0) >= 3 && mayThrowSpecial(seat)
            && p.hand.allSatisfy { $0.face.isSuited } && p.melds.allSatisfy { $0.face.isSuited }
    }

    /// This seat let a tile like this go by that it could have called for a pung, and may not
    /// call one for that until it has drawn and discarded again.
    public func missedPung(_ face: TileFace, for seat: Seat) -> Bool { missedPung?[seat].contains(face.index) == true }
    /// The same for a tile it could have gone out on. It may still draw one.
    public func missedWin(_ face: TileFace, for seat: Seat) -> Bool { missedWin?[seat].contains(face.index) == true }

    private mutating func startVietnamese() {
        asideJokers = [[], [], [], []]
        asideBatch = 0
        thrownSpecial = [[], [], [], []]
        openingDone = [false, false, false, false]
        missedPung = [[], [], [], []]
        missedWin = [[], [], [], []]
        thrown = [[], [], [], []]
        feeds = []
        // The dealer's fourteenth tile is their first draw.
        if let t = wall.popLast() {
            players[dealer].hand.append(t)
            firstDrawID = t.id
        }
        phase = .opening
        current = dealer
        var events: [GameEvent] = []
        advanceOpening(&events)
    }

    /// Before play: each player in turn, the dealer first, has their flowers set aside and
    /// replaced, and then says which jokers they set aside too. Stops at a player who has
    /// that to decide; begins play once all four have.
    private mutating func advanceOpening(_ ev: inout [GameEvent]) {
        while phase == .opening {
            let seat = current
            if openingDone?[seat] != true {
                guard revealFlowers(seat, opening: true, &ev) else {
                    drawnHand(&ev)
                    return
                }
                if players[seat].hand.contains(where: { isWild($0) || isBonusTile($0.face) }) { return }
                openingDone?[seat] = true
            }
            let next = (seat + 1) % 4
            if next == dealer {
                current = dealer
                phase = .turn
                canDeclare = true
                drewReplacement = false
                let hand = players[dealer].hand
                lastDrawnID = hand.contains { $0.id == firstDrawID } ? firstDrawID : hand.last?.id
                ev.append(.drew(dealer))
                return
            }
            current = next
        }
    }

    /// Sets aside the flowers in `seat`'s hand and replaces them from the back of the wall,
    /// until none is left. Before play, a dealer dealt a single flower and with nothing laid
    /// down keeps it for now: they may throw it instead. False if the wall gave out.
    private mutating func revealFlowers(_ seat: Seat, opening: Bool, _ ev: inout [GameEvent]) -> Bool {
        while let i = players[seat].hand.firstIndex(where: { isBonusTile($0.face) }) {
            if opening, seat == dealer, mayThrowSpecial(seat),
               players[seat].hand.filter({ isBonusTile($0.face) }).count == 1 { return true }
            players[seat].flowers.append(players[seat].hand.remove(at: i))
            ev.append(.flower(seat))
            guard replace(seat) else { return false }
        }
        return true
    }

    /// Draws one tile from the back of the wall for `seat`. False if none may be drawn.
    private mutating func replace(_ seat: Seat) -> Bool {
        guard !wallIsSpent else { return false }
        let t = wall.removeFirst()
        replacementsDrawn = (replacementsDrawn ?? 0) + 1
        players[seat].hand.append(t)
        if phase == .opening {
            if seat == dealer { firstDrawID = t.id }
        } else {
            lastDrawnID = t.id
        }
        return true
    }

    /// Lays tiles from the hand down as bonus tiles and replaces each. False if the wall gave out.
    private mutating func layDown(_ seat: Seat, _ ids: [Int], atStart: Bool, _ ev: inout [GameEvent]) -> Bool {
        let batch = (asideBatch ?? 0) + 1
        asideBatch = batch
        var faces: [TileFace] = []
        for id in ids {
            guard let i = players[seat].hand.firstIndex(where: { $0.id == id }) else { continue }
            let t = players[seat].hand.remove(at: i)
            players[seat].flowers.append(t)
            faces.append(t.face)
            if t.face.isLimitedJoker {
                asideJokers?[seat].append(AsideJoker(JokerTile(t.face, frame: t.frame ?? 0), atStart: atStart, batch: batch))
            }
        }
        ev.append(.setAside(seat, faces))
        for _ in faces { guard replace(seat) else { return false } }
        return revealFlowers(seat, opening: atStart, &ev)
    }

    /// Ends the hand as a draw: nothing is paid.
    private mutating func drawnHand(_ ev: inout [GameEvent]) {
        phase = .finished
        claimWindow = nil
        result = HandResult(winner: nil, loser: nil, selfDrawn: false, winningTile: nil,
                            headline: "The wall ran out — no winner", lines: [], points: 0,
                            payments: [0, 0, 0, 0], cardHandID: nil)
        ev.append(.wallExhausted)
    }

    private func vietnameseTurnOptions(_ seat: Seat) -> TurnOptions {
        var o = TurnOptions()
        let p = players[seat]
        let hand = p.hand
        let free = mayThrowSpecial(seat)
        let flower = hand.first { isBonusTile($0.face) }
        o.heldFlower = flower?.id
        if let flower {
            // A flower cannot stay in the hand: it is thrown or set aside.
            o.barredDiscards = Array(Set(hand.map(\.face).filter { $0 != flower.face }))
            if !wallIsSpent { o.setAside = [flower.id] }
        } else if !free {
            // With a flower or joker laid down, jokers can no longer be thrown.
            o.barredDiscards = Array(Set(hand.map(\.face).filter(\.isLimitedJoker)))
        }
        guard canDeclare else { return o }
        // After a draw, any joker held may be set aside for a replacement.
        if !wallIsSpent { o.setAside += hand.filter(isWild).map(\.id) }
        o.canWin = flower == nil && handScore(for: seat) != nil
        if !wallIsSpent {
            let counts = hand.map(\.face).counts34
            o.concealedKongs = (0..<34).filter { counts[$0] == 4 }.map(TileFace.init(index:))
            // A kong is four real tiles: a pung with a joker in it cannot grow, but the joker
            // can be pushed out of it with the real tile.
            for (i, m) in p.melds.enumerated() where m.kind == .pung && counts[m.face.index] > 0 {
                if m.tiles.contains(where: isWild) {
                    if let t = hand.first(where: { $0.face == m.face }) { o.bounces.append(.init(handTileID: t.id, meldIndex: i)) }
                } else {
                    o.addKongs.append(m.face)
                }
            }
        }
        return o
    }

    private func vietnameseClaims(_ seat: Seat, _ tile: Tile, from: Seat, rob: Bool) -> [Claim] {
        let special = isBonusTile(tile.face) || tile.face.isLimitedJoker
        if seat == from {
            // The player's own discard: enough flowers or jokers thrown to win at once.
            guard !rob, special, mayThrowSpecial(seat),
                  VietnameseScorer.immediateWin(thrown: (thrownSpecial?[seat] ?? []) + [tile.face],
                                                options: Set(houseRules ?? [])) != nil else { return [] }
            return [.win]
        }
        var out: [Claim] = []
        let hand = players[seat].hand
        let index = tile.face.index
        if missedWin?[seat].contains(index) != true, handScore(for: seat, claimed: tile, robbing: rob) != nil { out.append(.win) }
        // A flower can only be gone out on.
        if rob || isBonusTile(tile.face) { return out }
        let jokers = hand.filter(isWild).sorted { ($0.face.limitedJoker?.reach ?? 0, $0.id) < ($1.face.limitedJoker?.reach ?? 0, $1.id) }
        func stands(_ t: Tile, _ f: Int) -> Bool { t.face.limitedJoker?.stands(for: f) == true }
        let mayPung = missedPung?[seat].contains(index) != true
        let onLeft = seat == (from + 1) % 4
        var seen = Set<[Int]>()
        func offer(_ claim: Claim, _ ids: [Int]) {
            if seen.insert(ids.sorted()).inserted { out.append(claim) }
        }
        if index < 34 {
            let same = hand.filter { $0.face == tile.face }
            // A kong needs a replacement tile, and there is none once the wall is spent.
            if same.count >= 3 && !wallIsSpent { out.append(.kong) }
            if mayPung {
                if same.count >= 2 {
                    out.append(.pung)
                } else {
                    // Real tiles first, then the jokers that can stand for least.
                    let able = jokers.filter { stands($0, index) }
                    let ids = (same + able.prefix(2 - same.count)).map(\.id)
                    if ids.count == 2 { out.append(.expose(ids)) }
                }
            }
            if onLeft, let rank = tile.face.rank, let suit = tile.face.suit {
                for (a, b) in [(rank - 2, rank - 1), (rank - 1, rank + 1), (rank + 1, rank + 2)] where a >= 1 && b <= 9 {
                    var used: [Tile] = []
                    for r in [a, b] {
                        let f = TileFace.suited(suit, r)
                        if let t = hand.first(where: { $0.face == f }) {
                            used.append(t)
                        } else if let j = jokers.first(where: { j in stands(j, f.index) && !used.contains { $0.id == j.id } }) {
                            used.append(j)
                        }
                    }
                    if used.count == 2 { offer(.chow(used.map(\.id)), used.map(\.id)) }
                }
            }
        } else if let joker = tile.face.limitedJoker {
            // A joker thrown is taken as the joker it is, beside tiles it can stand with. One
            // of them has to be real, so that the set can be seen for what it is.
            let reals = hand.filter { $0.face.index < 34 && joker.stands(for: $0.face.index) }
            if mayPung {
                for t in reals {
                    let same = reals.filter { $0.face == t.face }
                    if same.count >= 2 {
                        offer(.expose(same.prefix(2).map(\.id)), same.prefix(2).map(\.id))
                    } else if let j = jokers.first(where: { stands($0, t.face.index) }) {
                        offer(.expose([t.id, j.id]), [t.id, j.id])
                    }
                }
            }
            if onLeft {
                for t in reals where t.face.isSuited {
                    let base = t.face.index / 9 * 9
                    for start in max(base, t.face.index - 2)...min(t.face.index, base + 6) {
                        let others = [start, start + 1, start + 2].filter { $0 != t.face.index }
                        // The thrown joker takes one of the two other places; a real tile, or
                        // failing that a joker held, takes the last.
                        for place in others where joker.stands(for: place) {
                            let third = others.first { $0 != place }!
                            if let r = hand.first(where: { $0.face.index == third }) {
                                offer(.chow([t.id, r.id]), [t.id, r.id])
                            } else if let j = jokers.first(where: { stands($0, third) }) {
                                offer(.chow([t.id, j.id]), [t.id, j.id])
                            }
                        }
                    }
                }
            }
        }
        return out
    }

    /// How one call for a tile ranks against another: going out, then a kong, then a pung,
    /// then a chow; and of two pungs, the one made with fewer jokers, or with jokers that
    /// stand for less. Between equals the nearer in turn has it.
    private func callRank(_ claim: Claim, _ seat: Seat) -> (Int, Int, Int) {
        switch claim {
        case .pass: return (0, 0, 0)
        case .chow: return (1, 0, 0)
        case .pung: return (2, 0, 0)
        case .expose(let ids):
            let jokers = players[seat].hand.filter { ids.contains($0.id) }.compactMap(\.face.limitedJoker)
            return (2, -jokers.count, -jokers.reduce(0) { $0 + $1.reach })
        case .kong: return (3, 0, 0)
        case .win: return (4, 0, 0)
        }
    }

    /// A player who could have called the tile for a pung, or gone out on it, and did not,
    /// may not call one like it for that until they have drawn and discarded again.
    private mutating func noteMissedCalls(_ w: ClaimWindow, rob: Bool) {
        guard rules == .vietnamese else { return }
        func isPung(_ c: Claim) -> Bool {
            switch c {
            case .pung, .expose: true
            default: false
            }
        }
        for s in 0..<4 where s != w.from {
            let offered = computeClaims(s, w.tile, from: w.from, rob: rob)
            let answer = w.responses[s] ?? .pass
            if offered.contains(.win), answer != .win { missedWin?[s].append(w.tile.face.index) }
            if offered.contains(where: isPung), !isPung(answer), answer != .kong, answer != .win { missedPung?[s].append(w.tile.face.index) }
        }
    }

    /// A flower or joker that was thrown and not gone out on counts toward the hands won by
    /// throwing them.
    private mutating func noteSafeThrow(_ tile: Tile, _ from: Seat) {
        guard rules == .vietnamese, isBonusTile(tile.face) || tile.face.isLimitedJoker else { return }
        thrownSpecial?[from].append(tile.face)
    }

    /// A player who has thrown enough flowers or jokers wins at once, paid as for a tile drawn.
    private mutating func finishImmediateWin(_ seat: Seat, _ ev: inout [GameEvent]) {
        let lines = VietnameseScorer.immediateWin(thrown: thrownSpecial?[seat] ?? [], options: Set(houseRules ?? [])) ?? []
        let points = lines.reduce(0) { $0 + $1.points }
        let owed = VietnameseScorer.payment(points, quads: players[seat].melds.filter { $0.kind == .kong }.count,
                                            setup: vietnamese ?? VietnameseSetup())
        var payments = [0, 0, 0, 0]
        for o in 0..<4 where o != seat {
            payments[o] -= owed.double
            payments[seat] += owed.double
            notePayment(from: o, to: seat, owed.double, "\(VietnameseScorer.amount(points)) is \(owed.double), doubled as for a tile drawn from the wall")
        }
        let headline = VietnameseScorer.amount(points)
        noteSheet(seat, won: true, lines: lines, value: points, headline: headline)
        result = HandResult(winner: seat, loser: nil, selfDrawn: true, winningTile: nil, headline: headline,
                            lines: lines, points: points, payments: payments, cardHandID: nil)
        claimWindow = nil
        current = seat
        phase = .finished
        ev.append(.won(seat))
    }

    /// Puts the real tile into a pung that has a joker in it. The joker comes out as a bonus
    /// tile, and a replacement is drawn.
    private mutating func completeBounce(_ seat: Seat, _ tile: Tile, _ index: Int, _ ev: inout [GameEvent]) {
        guard players[seat].melds.indices.contains(index),
              let ji = players[seat].melds[index].tiles.firstIndex(where: isWild) else { return }
        players[seat].hand.removeAll { $0.id == tile.id }
        let joker = players[seat].melds[index].tiles[ji]
        players[seat].melds[index].tiles[ji] = tile
        players[seat].flowers.append(joker)
        let batch = (asideBatch ?? 0) + 1
        asideBatch = batch
        asideJokers?[seat].append(AsideJoker(JokerTile(joker.face, frame: joker.frame ?? 0), atStart: false, batch: batch))
        ev.append(.bounced(seat, joker.face))
        current = seat
        phase = .turn
        guard replace(seat), revealFlowers(seat, opening: false, &ev) else {
            drawnHand(&ev)
            return
        }
        drewReplacement = true
        canDeclare = true
        ev.append(.drew(seat))
    }

    /// A run called with jokers in it, in order, with each joker where the missing tile
    /// would be, and the run's lowest tile.
    static func vietnameseRun(_ tiles: [Tile]) -> ([Tile], TileFace) {
        let reals = tiles.filter { $0.face.index < 34 }.sorted { $0.face < $1.face }
        let jokers = tiles.filter { $0.face.isLimitedJoker }
        guard let low = reals.first?.face.index, let high = reals.last?.face.index, low < 27 else {
            return (tiles, tiles[0].face)
        }
        let base = low / 9 * 9
        guard high - 2 <= low, max(base, high - 2) <= min(low, base + 6) else { return (tiles, reals[0].face) }
        for start in max(base, high - 2)...min(low, base + 6) {
            var left = jokers
            var placed: [Tile] = []
            var pool = reals
            for f in start...start + 2 {
                if let i = pool.firstIndex(where: { $0.face.index == f }) {
                    placed.append(pool.remove(at: i))
                } else if let i = left.firstIndex(where: { $0.face.limitedJoker?.stands(for: f) == true }) {
                    placed.append(left.remove(at: i))
                }
            }
            if placed.count == 3 { return (placed, TileFace(index: start)) }
        }
        return (tiles, reals[0].face)
    }

    /// What makes a tile dangerous to throw: one player's sets on the table show a big hand
    /// coming, or the tile is one that should not be thrown at all.
    private enum Danger: Equatable {
        case suit(Int), terminals, honors, face(Int), special, unseen
    }

    private func isDangerous(_ face: TileFace, _ danger: Danger) -> Bool {
        switch danger {
        case .suit(let s): face.suit?.rawValue == s
        case .terminals: face.isTerminal
        case .honors: face.isHonor
        case .face(let f): face.index == f
        case .special: face.isBonus || face.isLimitedJoker
        case .unseen: !pile.contains { $0.face == face }
        }
    }

    /// Whether `seat` holds a tile it may throw that is not dangerous in this way.
    private func hasSafeTile(_ seat: Seat, against danger: Danger) -> Bool {
        let free = mayThrowSpecial(seat)
        return players[seat].hand.contains { t in
            if isWild(t) || isBonusTile(t.face) { return free && danger != .special }
            return !isDangerous(t.face, danger)
        }
    }

    private func shownSets(of seat: Seat) -> [(index: Int, meld: Meld)] {
        players[seat].melds.enumerated().filter { !($0.element.kind == .kong && $0.element.concealed) }.map { ($0.offset, $0.element) }
    }

    /// The dangers a player's sets on the table show, to someone about to throw a tile.
    private func dangers(shown groups: [Meld]) -> [Danger] {
        var out: [Danger] = []
        if groups.count >= 3 {
            if let s = groups[0].face.suit, groups.allSatisfy({ $0.face.suit == s }) { out.append(.suit(s.rawValue)) }
            if groups.allSatisfy({ $0.kind != .chow && $0.face.isTerminal }) { out.append(.terminals) }
            if groups.allSatisfy({ $0.face.isHonor }) { out.append(.honors) }
        }
        let dragons = groups.filter { $0.face.isDragon }.map(\.face.index)
        if dragons.count == 2, let third = (31...33).first(where: { !dragons.contains($0) }) { out.append(.face(third)) }
        let winds = groups.filter { $0.face.isWind }.map(\.face.index)
        if winds.count == 3, let fourth = (27...30).first(where: { !winds.contains($0) }) { out.append(.face(fourth)) }
        return out
    }

    /// Records a set made with a discard that was dangerous to throw, in case the hand it
    /// feeds is then drawn out: the player who threw it may have to pay for everyone.
    private mutating func noteFeed(to seat: Seat, tile: Tile, from: Seat) {
        defer { calledThisTurn = true }
        let shown = shownSets(of: seat)
        guard let last = shown.last else { return }
        let before = shown.dropLast().map(\.meld)
        guard dangers(shown: before).contains(where: { isDangerous(tile.face, $0) }) else { return }
        // Having nothing safer to throw excuses it, unless the thrower got there by calling.
        let forced = calledThisTurn != true && !dangers(shown: before).filter { isDangerous(tile.face, $0) }.contains { hasSafeTile(from, against: $0) }
        feeds = (feeds ?? []) + [Feed(to: seat, meld: last.index, from: from, forced: forced)]
    }

    /// The player who has to pay the whole of `seat`'s winning hand, if anyone, and why.
    /// `extra` is what they pay on top of the hand, in phán.
    private func vietnameseLiable(_ seat: Seat, claimed: Tile?, loser: Seat?, rob: Bool, _ score: HandScore) -> (seat: Seat, why: String, extra: Int)? {
        guard !rob else { return nil }
        func scored(_ p: VietnamesePattern) -> Bool { score.lines.contains { $0.name == p.name } }
        // Having nothing safer to throw excuses it, unless the thrower got there by calling.
        func excused(_ who: Seat, _ danger: Danger) -> Bool { calledThisTurn != true && !hasSafeTile(who, against: danger) }
        func fed(_ index: Int) -> Seat? {
            guard let feed = feeds?.first(where: { $0.to == seat && $0.meld == index }), !feed.forced else { return nil }
            return feed.from
        }
        if let loser, let claimed, isBonusTile(claimed.face) || claimed.face.isLimitedJoker, !excused(loser, .special) {
            let what = isBonusTile(claimed.face) ? "flower" : "joker"
            return (loser, "Threw a \(what) that was gone out on: the whole hand and a mủn more", VietnameseScorer.phanInMun)
        }
        let shown = shownSets(of: seat)
        let groups = shown.map(\.meld)
        var showing: [(danger: Danger, what: String)] = []
        if groups.count >= 3 {
            if let s = groups[0].face.suit, groups.allSatisfy({ $0.face.suit == s }), scored(.fullFlush) { showing.append((.suit(s.rawValue), "sets of one suit")) }
            if groups.allSatisfy({ $0.kind != .chow && $0.face.isTerminal }), scored(.allTerminals) { showing.append((.terminals, "sets of ones and nines")) }
            if groups.allSatisfy({ $0.face.isHonor }), scored(.allHonors) { showing.append((.honors, "sets of winds and dragons")) }
        }
        for (danger, what) in showing {
            if let loser, let claimed {
                if isDangerous(claimed.face, danger), !excused(loser, danger) {
                    return (loser, "Threw the winning tile with \(groups.count == 3 ? "three" : "four") \(what) showing: the whole hand", 0)
                }
            } else if groups.count == 4, let feeder = fed(shown[3].index) {
                return (feeder, "Fed the fourth of four \(what): the whole hand", 0)
            }
        }
        let dragons = shown.filter { $0.meld.face.isDragon }
        if scored(.bigThreeDragons) {
            if let loser, let claimed {
                if dragons.count == 2, claimed.face.isDragon, !dragons.contains(where: { $0.meld.face == claimed.face }),
                   !excused(loser, .face(claimed.face.index)) {
                    return (loser, "Threw the third dragon with two dragon sets showing: the whole hand", 0)
                }
            } else if dragons.count == 3, let feeder = fed(dragons[2].index) {
                return (feeder, "Fed the third dragon set: the whole hand", 0)
            }
        }
        let winds = shown.filter { $0.meld.face.isWind }
        if scored(.littleFourWinds) || scored(.bigFourWinds) {
            if let loser, let claimed {
                if winds.count == 3, claimed.face.isWind, !winds.contains(where: { $0.meld.face == claimed.face }),
                   !excused(loser, .face(claimed.face.index)) {
                    return (loser, "Threw the fourth wind with three wind sets showing: the whole hand", 0)
                }
            } else if winds.count == 4, let feeder = fed(winds[3].index) {
                return (feeder, "Fed the fourth wind set: the whole hand", 0)
            }
        }
        if let loser, let claimed, tilesToDraw < 4, !pile.contains(where: { $0.id != claimed.id && $0.face == claimed.face }),
           players[loser].hand.contains(where: { t in pile.contains { $0.id != claimed.id && $0.face == t.face } }) || calledThisTurn == true {
            return (loser, "Threw a tile nobody had thrown, with fewer than four left to draw: the whole hand", 0)
        }
        return nil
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
            guard ids.count == required || (c.allowsBlind && ids.count < 3) else {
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

    /// Who `seat`'s tiles go to in the exchange under way, or nil when there is none.
    public func passTarget(of seat: Seat) -> Seat? {
        charleston.map { passTarget(of: seat, step: $0.step, goulash: $0.goulash == true) }
    }

    /// Whether the exchange under way is between pairs of players, each getting tiles back
    /// from the player they gave to, not passed on round the table: an Australian goulash
    /// where that is played.
    public var exchangesInPairs: Bool {
        charleston?.goulash == true && rules == .australian && houseRules?.contains(.australianGoulashPairs) == true
    }

    /// Tiles usually go round the table: across, or one seat on, or one seat back. Where an
    /// Australian goulash is exchanged between pairs, it is everyone with the player
    /// opposite, then East with South and West with North, then East with North and South
    /// with West.
    private func passTarget(of seat: Seat, step: Charleston.Step, goulash: Bool) -> Seat {
        let d = step.offset
        guard goulash, rules == .australian, houseRules?.contains(.australianGoulashPairs) == true, d != 2 else { return (seat + d) % 4 }
        // Counted from East: 0 East, 1 South, 2 West, 3 North.
        let place = (seat - dealer + 4) % 4
        let partner = d == 1 ? place ^ 1 : 3 - place
        return (partner + dealer) % 4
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
        if c.allowsBlind {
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
            for s in 0..<4 { received[passTarget(of: s, step: step, goulash: c.goulash == true)] = own[s] }
        }
        for s in 0..<4 { players[s].hand += received[s] }
        ev.append(.charlestonPassed(step))
        if c.goulash == true {
            // Across, then right, then left, and play begins.
            switch step {
            case .firstAcross: c.step = .firstRight
            case .firstRight: c.step = .firstLeft
            default:
                endCharleston(&ev)
                return
            }
            c.selections = [nil, nil, nil, nil]
            charleston = c
            return
        }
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
        // East's fourteenth tile may have been passed on; any tile now stands for it.
        if isGoulash { lastDrawnID = players[dealer].hand.last?.id }
        ev.append(.charlestonEnded)
    }
}
