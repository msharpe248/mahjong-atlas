import SwiftUI
import Foundation
import Observation
import MahjongCore

/// Runs a match on screen: applies the human's actions, lets the computer players take their
/// turns at a watchable pace, and keeps the presentation state (selection, hints, banners).
///
/// The session only ever talks to `Game` through `apply(_:by:)`, the same door a remote player's
/// actions would come through, so adding network play later means swapping where actions come
/// from rather than rewriting this class.
@MainActor @Observable
public final class GameSession {
    public enum Mode: Equatable {
        case waiting
        case discard
        case claim
        case charlestonPass(count: Int, blind: Bool)
        case vote
        case courtesyOffer
        /// Sichuan: choosing the suit to give up.
        case voidSuit
        /// Vietnamese, before play: choosing which jokers to set aside.
        case setAside
        case finished
    }

    public private(set) var match: Match
    public let seat: Seat = 0
    /// Selected tile ids in the human's hand.
    public private(set) var selection: [Int] = []
    public private(set) var hint: Action?
    public private(set) var banner: String?
    public private(set) var bannerTick = 0
    public private(set) var feedbackTick = 0
    public var showResult = false
    /// Display order of the human's hand (tile ids).
    public private(set) var order: [Int] = []
    /// The order the player keeps their own tiles in. It is what is shown unless they are
    /// aiming for a hand, and what the tiles go back to when they stop.
    private var own: [Int] = []
    /// The hand the player has chosen to play for, with their tiles in order for it. Nil when
    /// none is chosen, and when the closest-hands strip it is chosen from is switched off.
    public private(set) var aimed: AimedHand?
    /// The hand the player is aiming for, if any.
    public var aim: Aim? { aimed?.aim }
    public private(set) var plans: [ChinesePlan] = []
    public private(set) var progress: [AmericanCard.Progress] = []

    /// Demo mode: the coach plays the human seat too.
    public var autoplay = false
    /// For demos and screenshots: stop playing for the human once this many tiles have been
    /// discarded and it is their turn, leaving a game in progress on screen.
    var autoplayUntil: Int?
    var fastForDemo = false
    /// For demos and screenshots: the hand in the strip to open laid out with the player's tiles,
    /// by name, or "nearest" for the first one in the strip. Used once.
    var demoHand: String?
    /// For demos and screenshots: the hand in the strip to aim for, by name, or "nearest" for
    /// the first one in it. Used once, when the coach stops playing for the human.
    var demoAim: String?

    // Advanced calling: nothing is pointed out, the player announces what they want.

    /// What a player can announce in advanced play.
    public enum Call: Equatable { case chow, pung, kong, expose, joker, mahjong }

    /// Forces advanced calling on or off for this session only (a launch option for tests).
    var advancedOverride: Bool?
    /// The player calls tiles unprompted: every call button is always offered, every discard
    /// gets the same short window, and a call that is not possible is refused.
    public var advanced: Bool { advancedOverride ?? settings.advancedCalls }
    /// What the player's hand is worth as it stands, for the helper strip.
    public enum HandValue: Equatable {
        /// A complete hand, and its points. `exact` is false just after claiming a tile, when
        /// the points depend on which tile is counted as the winning one.
        case complete(points: Int, exact: Bool)
        /// One tile from complete: the tiles that finish it and what each scores. `afterDiscard`
        /// means "once the raised tile has been thrown".
        case waiting([HandWait], afterDiscard: Bool)
    }

    /// The value of the hand, when it has one: it is complete, or one tile from complete. Part
    /// of the closest-hands helper, so `nil` when that is switched off.
    public var handValue: HandValue? {
        guard settings.showHelper, !isAmerican, game.phase != .finished, game.phase != .charleston else { return nil }
        let hand = game.players[seat].hand
        if hand.count % 3 == 2 {
            // Holding a tile to discard: complete, or waiting once something is thrown.
            if let score = game.handScore(for: seat) { return .complete(points: score.points, exact: true) }
            if game.lastDrawnID == nil, let score = game.valueAsHeld(for: seat) {
                return .complete(points: score.points, exact: false)
            }
            guard mode == .discard, selection.count == 1 else { return nil }
            let waits = game.waits(for: seat, discarding: selection[0])
            return waits.isEmpty ? nil : .waiting(waits, afterDiscard: true)
        }
        let waits = game.waits(for: seat)
        return waits.isEmpty ? nil : .waiting(waits, afterDiscard: false)
    }

    /// Chinese rules: why a hand that is complete, or that the offered tile would complete,
    /// cannot go out. Worked out after every move.
    private var shortfallText: String?
    /// The explanation to show the player. Advanced play leaves them to work it out, and to be
    /// told only when they call.
    public var shortfall: String? { advanced ? nil : shortfallText }
    /// The hand is complete in shape but cannot go out.
    public var completeButShort: Bool { shortfallText != nil && mode == .discard }
    /// Points each opponent receives for a false call, when that option is on: a false Mahjong
    /// is the serious one.
    static let falseMahjongPenalty = 10
    static let falseCallPenalty = 2
    /// False calls already paid for, so that pressing the same button twice costs once.
    private var penalised: Set<String> = []
    /// Why the last call was refused. Clears itself after a few seconds.
    public private(set) var notice: String?
    /// The ways to make the call just announced, when there is more than one (which chow, or
    /// how many jokers to use).
    public private(set) var callChoices: [Claim] = []
    /// Indian: the ways to take a joker back from the table, once the player has asked to and
    /// there is more than one: which tile to give, and which set to put down with the joker.
    public private(set) var jokerChoices: [TurnOptions.JokerExchange] = []
    /// Indian, with the flowers in play: jokers can be taken back from sets on the table.
    /// Indian and Australian players one tile away are "fishing"; British ones are "calling".
    public var fishes: Bool { rules == .indian || rules == .australian }
    public var jokersCanBeTaken: Bool { rules == .indian && !config.activeHouseRules.contains(.indianNoJokers) }
    /// The window for calling the current discard: when it opened and how long it stays open.
    public private(set) var callWindow: (start: Date, duration: TimeInterval)?
    private var timedTileID: Int?
    private var callTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?

    private let settings: AppSettings
    private let sound = SoundPlayer()
    /// Called with every sound effect the session asks for (for tests).
    var onSound: ((SoundPlayer.Effect) -> Void)?
    /// Called with every call the session has said aloud, the voice and who said it (for tests).
    var onCall: ((SoundPlayer.Call, SoundPlayer.Voice, Seat) -> Void)?
    /// The hand has just been dealt and the table has not been shown yet: play the deal.
    var freshDeal = false
    /// Whether the hand was one tile from mahjong when last looked at.
    private var wasReady = false
    /// The discard the player has been prompted about.
    private var promptedTileID: Int?
    private var jingleTask: Task<Void, Never>?
    private var rng: SeededRNG
    private var stepTask: Task<Void, Never>?
    private var bannerTask: Task<Void, Never>?
    private var statsRecordedFor = 0
    let persists: Bool
    /// The previous tap on a hand tile, used to recognise a double tap.
    private var lastTap: (id: Int, time: Date, wasRaised: Bool, finished: Bool)?
    /// Two taps on the same tile closer together than this count as a double tap.
    static let doubleTapInterval: TimeInterval = 0.4

    /// - Parameter persists: Save the match to disk after every move and count its results in
    ///   the player's statistics. Demos and tests pass `false`.
    public init(match: Match, settings: AppSettings, persists: Bool = true) {
        self.match = match
        self.settings = settings
        self.persists = persists
        self.rng = SeededRNG(seed: UInt64(truncatingIfNeeded: match.handNumber &* 7907 &+ match.history.count &+ 17))
        if match.currentHandRecorded { statsRecordedFor = match.handNumber }
        wasReady = true   // no cue for a hand that was already ready when the table was opened
        refresh()
        wasReady = isReady
    }

    public var game: Game { match.game }
    public var config: MatchConfig { match.config }
    public var isAmerican: Bool { match.config.rules == .american }
    public var rules: RuleSet { match.config.rules }

    public func name(_ seat: Seat) -> String { match.config.names[seat] }

    // MARK: What the human can do right now

    public var mode: Mode {
        if game.phase == .finished { return .finished }
        guard game.seatsToAct.contains(seat) else { return .waiting }
        switch game.phase {
        case .voiding: return .voidSuit
        case .opening: return .setAside
        case .turn: return .discard
        case .claims, .robKong: return .claim
        case .charleston:
            guard let c = game.charleston else { return .waiting }
            switch c.step {
            case .vote: return .vote
            case .courtesyOffer: return .courtesyOffer
            case .courtesyPass: return .charlestonPass(count: c.agreed[seat], blind: false)
            default: return .charlestonPass(count: 3, blind: c.allowsBlind)
            }
        case .finished: return .finished
        }
    }

    public var turnOptions: TurnOptions { game.turnOptions(for: seat) ?? TurnOptions() }
    public var claimOptions: [Claim] { game.claimOptions(for: seat) }

    public var handTiles: [Tile] {
        let hand = game.players[seat].hand
        let byID = Dictionary(uniqueKeysWithValues: hand.map { ($0.id, $0) })
        return order.compactMap { byID[$0] }
    }

    /// The tile just drawn, shown slightly apart from the rest of the hand.
    public var drawnTileID: Int? {
        guard game.phase == .turn, game.current == seat, let id = game.lastDrawnID, order.last == id else { return nil }
        return id
    }

    /// Tile ids the current hint points at.
    public var hintTileIDs: [Int] {
        switch hint {
        case .discard(let id), .riichi(let id): [id]
        case .charlestonPass(let ids): ids
        case .exchangeJoker(let id, _, _): [id]
        case .recoverJoker(let id, _, _, let with): [id] + with
        case .claim(.chow(let ids)), .claim(.expose(let ids)): ids
        case .setAside(let ids): ids
        case .bounce(let id, _): [id]
        default: []
        }
    }

    public var hintText: String? {
        guard let hint else { return nil }
        let hand = game.players[seat].hand
        func tileName(_ id: Int) -> String { hand.first { $0.id == id }?.face.name(american: isAmerican) ?? "tile" }
        switch hint {
        case .discard(let id): return "Discard the \(tileName(id))"
        case .riichi(let id): return "Declare \(readyWord), discarding the \(tileName(id))"
        case .abortHand: return "Call the hand off: nine different terminals and honors"
        case .voidSuit(let suit): return "Give up \(Self.suitName(suit)): you hold the least of it"
        case .declareWin: return "Declare Mahjong!"
        case .concealedKong(let f), .addKong(let f): return "Declare a kong of \(f.name(american: isAmerican))"
        case .exchangeJoker(let id, let owner, _): return "Swap your \(tileName(id)) for \(name(owner))'s joker"
        case .recoverJoker(let id, let owner, _, _):
            return "Take Joker: give your \(tileName(id)) for \(owner == seat ? "your own" : name(owner) + "'s") joker, and set it down with the other marked tiles"
        case .claim(.pass): return "Let this one go"
        case .claim(.win): return "Call Mahjong!"
        case .claim(.pung): return "Call Pung"
        case .claim(.kong): return "Call Kong"
        case .claim(.chow): return "Call Chow with the marked tiles"
        case .claim(.expose(let ids)): return "Call it for a \(Meld.Kind.ofSize(ids.count + 1).title.lowercased())"
        case .charlestonPass(let ids): return ids.isEmpty ? "Pass nothing" : "Pass the marked tiles"
        case .charlestonVote(let yes): return yes ? "Keep going: your hand still needs work" : "Stop here: your hand is taking shape"
        case .courtesyOffer(let n): return n == 0 ? "Offer no tiles" : "Offer \(n)"
        case .setAside(let ids):
            if ids.isEmpty { return "Keep your jokers to play with" }
            let names = ids.map(tileName)
            return "Set aside the \(names.joined(separator: " and the ")) for \(ids.count == 1 ? "a replacement tile" : "replacement tiles")"
        case .bounce(let id, _): return "Put your \(tileName(id)) into the pung: the joker comes out as a bonus tile"
        }
    }

    // MARK: Human input

    /// Starts the computer players moving. Call once the table is on screen.
    public func start() {
        if freshDeal {
            freshDeal = false
            play(.deal)
            if game.isGoulash {
                say(rules == .australian ? "Goulash: three exchanges of three tiles before play" : "Goulash: jokers are wild, and there are no chows")
            }
            if let wild = game.wildFace { say("The joker this hand is the \(wild.name())") }
            if let dice = game.dice, game.payoutMultiplier == 2 { say("Double \(dice[0])s rolled: every payment is doubled this hand") }
            // Singaporean: a pair of bonus tiles in the deal has already been paid for.
            if let paid = game.sidePaid?.first {
                say("\(collects(paid.seat)) \(3 * paid.each): \(paid.reason.prefix(1).lowercased() + paid.reason.dropFirst())")
            }
        }
        advance()
    }

    public func stop() {
        jingleTask?.cancel()
        stepTask?.cancel()
        bannerTask?.cancel()
        callTask?.cancel()
        noticeTask?.cancel()
    }

    /// A tap or click on a tile in the hand.
    ///
    /// On your turn a tap raises the tile and a second tap lowers it again. Double-tapping a
    /// raised tile discards it; double-tapping a lowered one just raises it, so a tile is never
    /// thrown away without first being seen raised.
    ///
    /// A double tap reaches the session differently on different systems: as two quick calls
    /// here, or as one call here followed by `doubleTap`. Both arrive at the same result.
    public func tap(_ id: Int, at time: Date = .now) {
        guard game.players[seat].hand.contains(where: { $0.id == id }) else { return }
        let before = selection
        // A soft tick when a tile goes up or down (but not when the tap ended in a discard).
        defer { if selection != before, game.players[seat].hand.contains(where: { $0.id == id }) { play(.select) } }
        switch mode {
        case .discard:
            if let last = lastTap, last.id == id, time.timeIntervalSince(last.time) < Self.doubleTapInterval {
                // The second tap of a double tap. The first one has already toggled the tile.
                if !last.finished { finishDoubleTap(id, wasRaised: last.wasRaised, at: last.time) }
                return
            }
            let raised = selection == [id]
            lastTap = (id, time, raised, false)
            selection = raised ? [] : [id]
        case .charlestonPass(let count, _):
            if let i = selection.firstIndex(of: id) {
                selection.remove(at: i)
            } else if selection.count < count, let t = game.players[seat].hand.first(where: { $0.id == id }), !t.face.isJoker {
                selection.append(id)
            }
        case .setAside:
            // Any number of the jokers may be raised to set aside together.
            if let i = selection.firstIndex(of: id) {
                selection.remove(at: i)
            } else if asideTiles.contains(id) {
                selection.append(id)
            }
        default:
            selection = selection == [id] ? [] : [id]
        }
    }

    /// The system recognised a double tap or double click on a tile in the hand.
    public func doubleTap(_ id: Int, at time: Date = .now) {
        guard mode == .discard, game.players[seat].hand.contains(where: { $0.id == id }) else { return }
        if let last = lastTap, last.id == id, time.timeIntervalSince(last.time) < 1 {
            // The first tap was handled by `tap` and toggled the tile; go by how it stood before.
            if !last.finished { finishDoubleTap(id, wasRaised: last.wasRaised, at: last.time) }
        } else {
            finishDoubleTap(id, wasRaised: selection == [id], at: time)
        }
    }

    private func finishDoubleTap(_ id: Int, wasRaised: Bool, at time: Date) {
        lastTap = (id, time, wasRaised, true)
        if wasRaised && settings.doubleTapToDiscard {
            discard(id)
        } else {
            selection = [id]
        }
    }

    // MARK: Advanced calling

    /// The player announces a call. If it is possible it is made; if not it is refused with a
    /// reason, and nothing else happens.
    public func call(_ call: Call) {
        switch mode {
        case .claim: callDiscard(call)
        case .discard: callOnTurn(call)
        default: break
        }
    }

    private func callDiscard(_ call: Call) {
        guard let w = game.claimWindow else { return }
        let options = claimOptions
        let tile = w.tile.face.name(american: isAmerican)
        if call != .mahjong && game.phase == .robKong {
            refuse("A tile added to a kong can only be taken to go out.", falseCall: call)
            return
        }
        func choose(_ matching: [Claim], otherwise reason: String) {
            if matching.isEmpty {
                refuse(reason, falseCall: call)
            } else if matching.count == 1 {
                claim(matching[0])
            } else {
                // Announced; now say which. The window stays open until they choose.
                callChoices = matching
                notice = nil
                stopCallWindow()
            }
        }
        switch call {
        case .mahjong:
            if options.contains(.win) { claim(.win) } else { refuse(whyNotMahjong(on: w.tile), falseCall: call) }
        case .pung:
            let gone = game.hasGoneBy(w.tile.face, for: seat) && handTiles.filter { $0.face == w.tile.face }.count >= 2
            let noHand = rules == .australian && handTiles.filter { $0.face == w.tile.face }.count >= 2
                && !game.australianLeavesAHand(.pung, w.tile.face, for: seat)
            let withJokers = rules == .vietnamese ? options.filter { if case .expose = $0 { true } else { false } } : []
            choose(options.filter { $0 == .pung } + withJokers, otherwise: rules == .vietnamese
                   ? (game.missedPung(w.tile.face, for: seat)
                      ? "You let a \(tile) go by that you could have punged, so you cannot pung one until you have drawn and discarded again."
                      : "To pung the \(tile) you need two tiles to go with it: tiles like it, or jokers that can stand for it.")
                   : noHand
                   ? "A pung of the \(tile) on the table fits none of the hands still open to you."
                   : gone
                   ? "A \(tile) has already gone by since your last turn, so you cannot pung one until you have drawn."
                   : jokersCanBeTaken ? "To pung the \(tile) you need two of them in your hand, or one and a joker."
                   : "To pung the \(tile) you need two of them in your hand.")
        case .kong:
            choose(options.filter { $0 == .kong }, otherwise: "To kong the \(tile) you need three of them in your hand.")
        case .chow:
            let before = (seat + 3) % 4
            let reason = game.isGoulash && rules == .british ? "There are no chows in a goulash."
                : (rules == .british || rules == .australian) && game.players[seat].melds.contains { $0.kind == .chow } ? "A hand may hold only one chow, and you have made yours."
                : rules == .australian && w.from == before && !game.australianLeavesAHand(.chow, w.tile.face, for: seat)
                ? "Only the Basic Hand has a chow that can be claimed, and that hand is no longer open to you."
                : w.from == before && game.threwLast(w.tile.face, seat: seat)
                ? "You threw a \(tile) yourself last turn, so you cannot chow it back."
                : w.from == before
                ? "You have no two tiles that make a run with the \(tile)."
                : "You can only chow from \(name(before)), the player before you."
            choose(options.filter { if case .chow = $0 { true } else { false } }, otherwise: reason)
        case .expose:
            let reason = w.tile.face.isJoker ? "A discarded joker is dead and cannot be called."
                : "You cannot call the \(tile) for a pung, kong or quint."
            choose(options.filter { if case .expose = $0 { true } else { false } }, otherwise: reason)
        case .joker:
            refuse("Jokers can only be swapped on your own turn.")
        }
    }

    private func callOnTurn(_ call: Call) {
        let o = turnOptions
        let hand = game.players[seat].hand
        let raised = selection.count == 1 ? hand.first { $0.id == selection[0] } : nil
        switch call {
        case .mahjong:
            if o.canWin { declareWin() } else { refuse(whyNotMahjong(on: nil), falseCall: call) }
        case .kong:
            let kongs = o.concealedKongs.map { (face: $0, concealed: true) } + o.addKongs.map { (face: $0, concealed: false) }
            if kongs.isEmpty {
                refuse("You have no kong to declare.", falseCall: call)
            } else if let raised {
                if let k = kongs.first(where: { $0.face == raised.face }) {
                    kong(k.face, concealed: k.concealed)
                } else {
                    refuse("The raised tile is not part of a kong.")
                }
            } else if kongs.count == 1 {
                kong(kongs[0].face, concealed: kongs[0].concealed)
            } else {
                refuse("Raise one of the tiles you want to kong, then press Kong.")
            }
        case .joker where rules == .vietnamese:
            if let bounce = o.bounces.first(where: { b in raised == nil || b.handTileID == raised?.id }) ?? o.bounces.first {
                self.bounce(bounce)
            } else {
                refuse("There is no joker to push out. You need a pung on the table with a joker in it, and the real tile in your hand.", falseCall: call)
            }
        case .joker where rules == .indian:
            let swaps = o.jokerExchanges
            if swaps.isEmpty {
                refuse("There is no joker you can take back. You need the tile it stands for, and two more tiles to put down with it as a pung or chow.", falseCall: call)
            } else {
                takeJoker()
            }
        case .joker:
            let swaps = o.jokerExchanges
            if swaps.isEmpty {
                refuse("None of your tiles can replace a joker in an exposure.", falseCall: call)
            } else if let raised {
                let ids = Set(hand.filter { $0.face == raised.face }.map(\.id))
                if let x = swaps.first(where: { ids.contains($0.handTileID) }) {
                    exchange(x)
                } else {
                    refuse("The raised tile cannot replace a joker in an exposure.")
                }
            } else if swaps.count == 1 {
                exchange(swaps[0])
            } else {
                refuse("Raise the tile you want to swap for a joker, then press Joker.")
            }
        case .chow, .pung, .expose:
            refuse("You can only call another player's discard.")
        }
    }

    /// A hand the tiles make that is worth less than the table said a hand needs.
    private func underMinimum(with claimed: Tile?) -> String? {
        guard let short = game.handUnderMinimum(for: seat, with: claimed) else { return nil }
        let made = claimed.map { "The \($0.face.name(american: isAmerican)) would make" } ?? "Your tiles make"
        let worth = short.concealedOnly ? "with a set claimed it is worth \(short.worth.formatted())" : "it is worth \(short.worth.formatted())"
        return "\(made) \(short.name), but \(worth), and a hand needs \(game.tableMinimum.formatted()) to go out in this game."
    }

    private func whyNotMahjong(on claimed: Tile?) -> String {
        let with = claimed.map { "The \($0.face.name(american: isAmerican)) does not complete" } ?? "You do not hold"
        if let short = underMinimum(with: claimed) { return short }
        if isAmerican {
            return claimed == nil ? "Your tiles do not match a hand on the card." : "\(with) a hand on the card."
        }
        if rules == .vietnamese, let claimed, game.missedWin(claimed.face, for: seat) {
            return "You let a \(claimed.face.name()) go by that you could have gone out on, so you cannot go out on one until you have drawn and discarded again. You may still draw one yourself."
        }
        if let claimed, game.phase != .robKong, game.hasGoneBy(claimed.face, for: seat),
           let score = game.handScore(for: seat, claimed: claimed), game.canGoOut(score) {
            return "A \(claimed.face.name()) has already gone by since your last turn, so you cannot win on one until you have drawn."
        }
        if let score = game.handScore(for: seat, claimed: claimed, robbing: game.phase == .robKong), !game.canGoOut(score) {
            return "That hand is worth only \(rules.amount(score.points)). You need \(game.pointsToGoOut) to go out."
        }
        if rules == .australian {
            if let hand = game.australianHandHeld(by: seat, with: claimed), game.crossed(seat).contains(hand.id) {
                return "That would be \(hand.name), which you have already gone out with. It is crossed off your sheet."
            }
            return claimed == nil ? "Your tiles do not make a hand on the sheet." : "\(with) a hand on the sheet."
        }
        return claimed == nil ? "\(with) a complete hand." : "\(with) your hand."
    }

    /// Refuses a call and says why. `falseCall` marks a call that could not be made at all (as
    /// opposed to one that only needs a tile raised first), which costs points when the player
    /// has switched that on.
    private func refuse(_ reason: String, falseCall: Call? = nil) {
        var text = reason
        if let falseCall, settings.falseCallPenalty {
            // Indian: a hand won counts one, so a wrong Mahjong costs one and nothing else is charged.
            // Australian: points only ever go on a player's own score, so nothing is charged.
            // Vietnamese: a wrong Mahjong costs a mủn to each player.
            let each = rules == .australian ? 0 : rules == .indian ? (falseCall == .mahjong ? 1 : 0)
                : falseCall == .mahjong ? (rules == .vietnamese ? VietnameseScorer.payment(VietnameseScorer.phanInMun).single : Self.falseMahjongPenalty)
                : Self.falseCallPenalty
            // One penalty for each tile or turn the call was wrongly made on.
            let key = "\(match.handNumber)-\(game.claimWindow?.tile.id ?? -1)-\(game.lastDrawnID ?? -1)-\(falseCall)"
            if each == 0 {
                // Nothing to pay under these rules.
            } else if penalised.insert(key).inserted {
                match.penalise(seat, perOpponent: each, reason: reason)
                if persists { MatchStore.save(match) }
                text += " False call: you pay \(each) point\(each == 1 ? "" : "s") to each player."
            } else {
                text += " (Already paid for.)"
            }
        }
        notice = text
        if settings.haptics { feedbackTick += 1 }
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.5))
            if !Task.isCancelled { withAnimation { self?.notice = nil } }
        }
    }

    private func stopCallWindow() {
        callTask?.cancel()
        callTask = nil
        callWindow = nil
    }

    /// Opens the timed window for a new discard in advanced play, and lets it run out into a
    /// pass, exactly as staying silent does at a real table.
    private func updateCallWindow() {
        guard mode == .claim, let w = game.claimWindow, !autoplay else {
            stopCallWindow()
            timedTileID = nil
            return
        }
        guard advanced else {
            stopCallWindow()
            // Advanced play was switched off while being asked about a tile that cannot be
            // claimed: there is nothing to decide, so move on.
            if claimOptions.isEmpty { claim(.pass) }
            return
        }
        guard timedTileID != w.tile.id else { return }
        timedTileID = w.tile.id
        callChoices = []
        let duration = fastForDemo ? 0.05 : settings.speed.callWindow
        callWindow = (Date.now, duration)
        let tileID = w.tile.id
        callTask?.cancel()
        callTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, let self, self.mode == .claim, self.game.claimWindow?.tile.id == tileID else { return }
            self.claim(.pass)
        }
    }

    public func selectNeighbour(_ step: Int) {
        guard !order.isEmpty else { return }
        let current = selection.last.flatMap { order.firstIndex(of: $0) }
        let next = current.map { ($0 + step + order.count) % order.count } ?? (step > 0 ? 0 : order.count - 1)
        if case .charlestonPass = mode { return }
        selection = [order[next]]
    }

    public func discard(_ id: Int) {
        guard mode == .discard else { return }
        let barred = turnOptions.barredDiscards
        let hand = game.players[seat].hand
        if turnOptions.mustWin {
            refuse("With four tiles or fewer left in the wall, a hand that can win has to.")
            return
        }
        if let face = hand.first(where: { $0.id == id })?.face, barred.contains(face), hand.contains(where: { !barred.contains($0.face) }) {
            // Sichuan: the suit given up goes first. Riichi: no swapping with the tile just called.
            if let gone = voidedSuit(seat) {
                refuse("You gave up \(Self.suitName(gone)), so those tiles have to go first.")
            } else if rules == .vietnamese {
                refuse(turnOptions.heldFlower != nil ? "A flower cannot stay in your hand: throw it, or set it aside."
                       : "With a flower or joker laid down, you can no longer throw a joker. Set it aside, or keep it to play with.")
            } else {
                refuse("Having just called a tile, you cannot discard the \(face.name()) this turn.")
            }
            return
        }
        perform(.discard(id))
    }

    public func discardSelected() {
        // After riichi there is no choice: it is the tile just drawn.
        if let must = turnOptions.mustDiscard { discard(must) } else if let id = selection.first { discard(id) }
    }

    public func declareWin() { perform(.declareWin) }

    /// Puts names to the players in a note from the engine, which writes them as @0 to @3.
    public func naming(_ text: String) -> String {
        (0..<4).reduce(text) { $0.replacingOccurrences(of: "@\($1)", with: $1 == seat ? "you" : name($1)) }
    }

    static func suitName(_ suit: Suit) -> String { ["Characters", "Dots", "Bamboo"][suit.rawValue] }

    /// Sichuan: name the suit to do without for this hand.
    public func voidSuit(_ suit: Suit) { perform(.voidSuit(suit)) }
    /// The suit this player gave up, once chosen.
    public func voidedSuit(_ seat: Seat) -> Suit? { game.voided?[seat] ?? nil }
    /// Riichi, with abortive draws: call the hand off for nine different terminals and honors.
    public func abortHand() { perform(.abortHand) }

    /// What declaring a ready hand is called in these rules.
    public var readyWord: String { rules == .riichi ? "riichi" : "a ready hand" }
    /// The name on the button and beside a player who has declared.
    public var readyTitle: String { rules == .riichi ? "Riichi" : "Ready" }

    /// The discards that would leave the hand ready, so that it can be declared (riichi, or a
    /// ready hand on the first discard in Taiwanese play).
    public var riichiTiles: [Tile] {
        let ids = turnOptions.riichiDiscards
        return game.players[seat].hand.filter { ids.contains($0.id) }
    }

    /// The player has declared riichi: the hand is locked.
    public var inRiichi: Bool { game.hasDeclaredRiichi(seat) }

    /// Riichi: the player cannot win on a discard, only by drawing.
    public var furiten: Bool { game.isFuriten(seat) }

    /// Declares riichi, discarding the raised tile. If the raised tile would not leave the
    /// hand ready, says which ones would.
    public func declareRiichi() {
        let ready = riichiTiles
        guard mode == .discard else { return }
        guard !ready.isEmpty else {
            refuse(rules == .riichi ? "Riichi needs a concealed hand that is one tile from complete."
                   : "A ready hand can only be declared with your first discard, before anyone has called, and only if it leaves you one tile from complete.")
            return
        }
        let hand = game.players[seat].hand
        if let id = selection.first, let face = hand.first(where: { $0.id == id })?.face, ready.contains(where: { $0.face == face }) {
            perform(.riichi(id))
        } else if ready.count == 1 {
            perform(.riichi(ready[0].id))
        } else {
            let names = ready.map { $0.face.name() }
            refuse("To declare \(readyWord), raise the tile to discard first: the \(names.dropLast().joined(separator: ", ")) or the \(names.last ?? "").")
        }
    }
    public func kong(_ face: TileFace, concealed: Bool) { perform(concealed ? .concealedKong(face) : .addKong(face)) }
    public func exchange(_ x: TurnOptions.JokerExchange) {
        if x.with.isEmpty {
            perform(.exchangeJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex))
        } else {
            perform(.recoverJoker(handTileID: x.handTileID, owner: x.owner, meldIndex: x.meldIndex, with: x.with))
        }
    }

    /// Indian: take a joker back from the table. With one way to do it, it is done; with
    /// several, they are put up to choose from.
    public func takeJoker() {
        let swaps = turnOptions.jokerExchanges
        guard mode == .discard, !swaps.isEmpty else { return }
        if swaps.count == 1 { exchange(swaps[0]) } else { jokerChoices = swaps }
    }

    public func cancelJokerChoice() { jokerChoices = [] }

    // MARK: Vietnamese

    /// The tiles in the hand that may be set aside as bonus tiles right now: before play, the
    /// jokers (and a flower the dealer was dealt alone); on a turn, what the rules allow then.
    public var asideTiles: [Int] {
        switch mode {
        case .setAside: game.players[seat].hand.filter { game.isWild($0) || game.isBonusTile($0.face) }.map(\.id)
        case .discard: turnOptions.setAside
        default: []
        }
    }

    /// Sets the raised tiles aside for replacements. Before play, with none raised, the
    /// jokers are all kept.
    public func setAside() {
        let allowed = asideTiles
        var chosen = selection.filter(allowed.contains)
        // A flower that has to be thrown or set aside needs no raising first.
        if chosen.isEmpty, mode == .discard, let flower = turnOptions.heldFlower, allowed.contains(flower) { chosen = [flower] }
        if mode == .setAside {
            perform(.setAside(chosen))
        } else if !chosen.isEmpty {
            perform(.setAside(chosen))
        } else {
            refuse("Raise the joker to set aside first.")
        }
    }

    /// Sets these tiles aside, whichever are raised.
    public func setAside(ids: [Int]) {
        let allowed = asideTiles
        if mode == .setAside || !ids.isEmpty, ids.allSatisfy(allowed.contains) { perform(.setAside(ids)) }
    }

    /// Two jokers that are worth more set aside in one move than apart: an Anything Joker and
    /// a Number Joker, with the same frame for choice, or two of either.
    public var asidePair: [Int]? {
        let allowed = asideTiles
        let big = game.players[seat].hand.filter { allowed.contains($0.id) && ($0.face == .joker(.anything) || $0.face == .joker(.number)) }
        guard big.count >= 2 else { return nil }
        for a in big {
            if let b = big.first(where: { $0.face != a.face && $0.frame == a.frame }) { return [a.id, b.id] }
        }
        return [big[0].id, big[1].id]
    }

    public func setAsidePair() {
        if let pair = asidePair { perform(.setAside(pair)) }
    }

    /// Puts the real tile into a pung with a joker in it, pushing the joker out.
    public func bounce(_ b: TurnOptions.Bounce) { perform(.bounce(handTileID: b.handTileID, meldIndex: b.meldIndex)) }
    public func claim(_ c: Claim) {
        if c != .win, rules == .sichuan, game.wall.count <= 4, claimOptions.contains(.win) {
            refuse("With four tiles or fewer left in the wall, a hand that can win has to.")
            return
        }
        perform(.claim(c))
    }
    public func passCharleston() { perform(.charlestonPass(selection)) }
    public func vote(_ yes: Bool) { perform(.charlestonVote(yes)) }
    public func offerCourtesy(_ n: Int) { perform(.courtesyOffer(n)) }

    public func requestHint() {
        hint = Coach.suggestion(game, seat: seat, aim: aim)
        if case .charlestonPass(let ids) = hint { selection = ids }
        if case .setAside(let ids) = hint, mode == .setAside || ids.count == 1 { selection = ids }
        if case .discard(let id) = hint { selection = [id] }
        if case .riichi(let id) = hint { selection = [id] }
    }

    /// Moves a tile to a new position in the hand and switches off automatic sorting. While
    /// a hand is being aimed for the tiles are kept in its order, and cannot be moved.
    /// - Parameter animated: `false` when the caller is already animating the change.
    public func move(_ id: Int, by positions: Int, animated: Bool = true) {
        guard aimed == nil, let from = order.firstIndex(of: id), positions != 0 else { return }
        let to = min(max(from + positions, 0), order.count - 1)
        guard to != from else { return }
        if settings.autoSort { settings.autoSort = false }
        if animated {
            withAnimation(.snappy(duration: 0.25)) {
                order.remove(at: from)
                order.insert(id, at: to)
            }
        } else {
            order.remove(at: from)
            order.insert(id, at: to)
        }
        own = order
        play(.slide)
    }

    public func sortHand() {
        guard aimed == nil else { return }
        let sortedOrder = sorted(game.players[seat].hand).map(\.id)
        guard sortedOrder != order else { return }
        withAnimation(.snappy(duration: 0.3)) { order = sortedOrder }
        own = order
        play(.slide)
    }

    // MARK: Aiming for a hand

    /// Chooses a hand from the closest-hands strip to play for, or with `nil` lets it go. The
    /// tiles are put in the hand's order, and stay in it as they come and go, until it is let
    /// go, the hand is over, or the sets on the table put it out of reach. Only one hand is
    /// aimed for at a time.
    public func aim(for aim: Aim?) {
        guard aim != match.aim || (aim != nil && aimed == nil) else { return }
        match.aim = aim
        hint = nil
        let before = order
        withAnimation(.snappy(duration: 0.35)) { refresh() }
        if persists { MatchStore.save(match) }
        if order != before { play(.slide) }
    }

    /// The tiles in the player's hand that the hand they are aiming for has no use for.
    public func isSpare(_ id: Int) -> Bool { aimed?.spare.contains(id) ?? false }

    /// What the hand being aimed for is called, in a sentence.
    public var aimName: String? {
        switch aim {
        case .named(let name): name
        case .card: "the hand you are aiming for"
        case nil: nil
        }
    }

    /// While a discard is on offer: what calling it would do to the hand being aimed for. Not
    /// given in advanced play, where what can be called is for the player to see.
    public var aimNote: String? {
        guard let aim, let name = aimName, mode == .claim, !advanced else { return nil }
        var fits: [String] = [], out: [String] = []
        for option in claimOptions {
            guard let effect = Coach.effect(of: option, on: aim, game: game, seat: seat) else { continue }
            let word = Self.word(for: option)
            switch effect {
            case .nearer: if !fits.contains(word) { fits.append(word) }
            case .rulesOut: if !out.contains(word) { out.append(word) }
            case .noNearer: break
            }
        }
        // A chow one way may fit where another rules the hand out: say only that one fits.
        out.removeAll { fits.contains($0) }
        func list(_ words: [String]) -> String {
            let all = words.count > 1 ? words.dropLast().joined(separator: ", ") + " or " + words[words.count - 1] : words[0]
            return "A " + all
        }
        switch (fits.isEmpty, out.isEmpty) {
        case (true, true): return nil
        case (false, true): return "\(list(fits)) fits \(name)."
        case (true, false): return "\(list(out)) would rule out \(name)."
        case (false, false): return "\(list(fits)) fits \(name). \(list(out)) would rule it out."
        }
    }

    public func nextHand() {
        guard game.phase == .finished else { return }
        showResult = false
        jingleTask?.cancel()
        wasReady = false
        withAnimation(.snappy(duration: 0.4)) {
            match.startNextHand()
            order = []
            own = []
            refresh()
        }
        if persists { MatchStore.save(match) }
        play(.deal)
        advance()
    }

    // MARK: Engine plumbing

    private func sorted(_ hand: [Tile]) -> [Tile] {
        hand.sorted { ($0.face, $0.id) < ($1.face, $1.id) }
    }

    /// Brings the presentation state back in line with the game after any change.
    private func refresh() {
        let hand = game.players[seat].hand
        let ids = Set(hand.map(\.id))
        let drawn = game.phase == .turn && game.current == seat ? game.lastDrawnID : nil
        if settings.autoSort || own.isEmpty {
            var tiles = sorted(hand)
            if let drawn, let i = tiles.firstIndex(where: { $0.id == drawn }) {
                tiles.append(tiles.remove(at: i))
            }
            own = tiles.map(\.id)
        } else {
            own.removeAll { !ids.contains($0) }
            own += hand.filter { !own.contains($0.id) }.map(\.id)
        }
        selection.removeAll { !ids.contains($0) }
        if settings.showHelper && game.phase != .finished {
            plans = Coach.chinesePlans(game, seat: seat)
            progress = Coach.cardProgress(game, seat: seat)
        } else {
            plans = []
            progress = []
        }
        // The hand being aimed for is chosen from the strip, so it goes when the strip does.
        aimed = nil
        if let aim = match.aim, settings.showHelper, game.phase != .finished {
            aimed = game.aimed(aim, for: seat)
            if aimed == nil {
                // The sets on the table have ruled it out.
                match.aim = nil
                if case .named(let name) = aim { say("\(name) is out of reach now", for: 2.4) } else { say("That hand is out of reach now", for: 2.4) }
            }
        }
        if let aimed {
            // The hand's order, with the tile just drawn kept apart at the end as it always is.
            var ids = aimed.order
            if let drawn, let i = ids.firstIndex(of: drawn) { ids.append(ids.remove(at: i)) }
            order = ids
        } else {
            order = own
        }
        shortfallText = explainShortfall()
        // The audible half of the closest-hands strip: a cue when the hand first comes within
        // one tile of mahjong. Like the strip, it is not given once the helper is switched off.
        let ready = isReady
        if ready && !wasReady { play(.ready, after: 0.3) }
        wasReady = ready
    }

    /// A hand needs a minimum value to go out. When the tiles make a complete hand that falls
    /// short, or the tile on offer would, say so rather than leave the player wondering why
    /// there is no Mahjong button.
    private func explainShortfall() -> String? {
        guard game.phase != .finished else { return nil }
        if game.tableMinimum > 0, mode == .claim || mode == .discard {
            // A hand that is out of play for being worth too little: say so, since nothing
            // else on the table will.
            let claimed = mode == .claim ? game.claimWindow?.tile : nil
            let canWin = mode == .claim ? claimOptions.contains(.win) : turnOptions.canWin
            if !canWin, let short = underMinimum(with: claimed) { return short }
        }
        guard !isAmerican else { return nil }
        func points(_ n: Int) -> String { rules.amount(n) }
        let needed = game.pointsToGoOut
        if rules == .australian, mode == .claim || mode == .discard {
            // A complete hand that is crossed off: say so, since there is no Mahjong button.
            let claimed = mode == .claim ? game.claimWindow?.tile : nil
            let canWin = mode == .claim ? claimOptions.contains(.win) : turnOptions.canWin
            if !canWin, let hand = game.australianHandHeld(by: seat, with: claimed), game.crossed(seat).contains(hand.id) {
                return "\(claimed.map { "The \($0.face.name()) would make" } ?? "Your tiles make") \(hand.name), but you have already gone out with it, so it is crossed off your sheet."
            }
        }
        switch mode {
        case .claim:
            guard let w = game.claimWindow else { return nil }
            if rules == .riichi {
                // The tile would complete the hand, but it may not be won on.
                guard !claimOptions.contains(.win), game.waitingFaces(for: seat).contains(w.tile.face) else { return nil }
                if game.isFuriten(seat) {
                    return "Furiten: you have discarded a tile you are waiting for, or let one pass, so you can only win by drawing."
                }
                return "The \(w.tile.face.name()) would complete your hand, but it has no yaku, so it cannot win."
            }
            if !claimOptions.contains(.win),
               let score = game.handScore(for: seat, claimed: w.tile, robbing: game.phase == .robKong),
               !game.canGoOut(score) {
                return "The \(w.tile.face.name()) would complete your hand, but for only \(points(score.points)). You need \(needed) to go out."
            }
            // The tile would make a run with tiles in the hand, but it did not come from the
            // player before: say why there is no Chow button.
            let before = (seat + 3) % 4
            if game.phase == .claims, w.from != before, let suit = w.tile.face.suit, let rank = w.tile.face.rank {
                let held = Set(game.players[seat].hand.filter { $0.face.suit == suit }.compactMap(\.face.rank))
                let runs = [(rank - 2, rank - 1), (rank - 1, rank + 1), (rank + 1, rank + 2)]
                if runs.contains(where: { held.contains($0.0) && held.contains($0.1) }) {
                    return "No chow: you can only chow a discard from \(name(before)), the player before you."
                }
            }
            return nil
        case .discard:
            guard !turnOptions.canWin else { return nil }
            if rules == .riichi {
                guard let score = game.handScore(for: seat) ?? game.valueAsHeld(for: seat), !game.canGoOut(score) else { return nil }
                return turnOptions.riichiDiscards.isEmpty
                    ? "Your hand is complete, but it has no yaku, so it cannot win."
                    : "Your hand is complete, but it has no yaku. Discard and declare riichi to give it one."
            }
            if let score = game.handScore(for: seat) {
                return game.canGoOut(score) ? nil : "Your hand is complete, but worth only \(points(score.points)). You need \(needed) to go out."
            }
            // Just claimed a tile for a set: there is no winning tile to go out on.
            guard game.lastDrawnID == nil, let score = game.valueAsHeld(for: seat) else { return nil }
            return game.canGoOut(score)
                ? "You can only go out on the tile that completes your hand. Discard, and wait for it again."
                : "Your hand is complete, but worth at most \(points(score.points)). You need \(needed) to go out."
        default:
            return nil
        }
    }

    /// The closest-hands strip is on and shows a hand that is ready or complete.
    private var isReady: Bool {
        guard game.phase != .finished else { return false }
        return plans.contains { $0.tilesAway <= 1 } || progress.contains { $0.distance <= 1 }
    }

    /// Plays a sound effect if sound is switched on.
    private func play(_ effect: SoundPlayer.Effect, after delay: TimeInterval = 0) {
        guard settings.sound else { return }
        onSound?(effect)
        sound.play(effect, after: delay)
    }

    /// Says a call aloud in the voice of the player who made it, if spoken calls are on and
    /// that player has a voice.
    private func speak(_ call: SoundPlayer.Call, by who: Seat) {
        guard settings.sound, settings.spokenCalls,
              let voice = settings.voice((who - seat + 4) % 4).recorded else { return }
        onCall?(call, voice, who)
        sound.speak(call, in: voice, speaker: who)
    }

    private func perform(_ action: Action) {
        apply(action, by: seat)
        selection = []
        hint = nil
        notice = nil
        callChoices = []
        jokerChoices = []
        refresh()
        if persists { MatchStore.save(match) }
        advance()
    }

    private func apply(_ action: Action, by who: Seat) {
        // In advanced play the engine asks the human about every discard, not just the useful ones.
        let asked: [Seat]? = advanced ? [seat] : nil
        if match.game.alwaysAsked != asked { match.game.alwaysAsked = asked }
        do {
            let events = try withAnimation(.snappy(duration: 0.38)) { try match.game.apply(action, by: who) }
            for e in events { present(e) }
        } catch {
            // An illegal action means the UI offered something it should not have; ignore it.
        }
    }

    /// Shows and sounds something that has happened in the game. Not private, so that tests
    /// can check what each event sounds like.
    func present(_ event: GameEvent) {
        let effect: SoundPlayer.Effect?
        switch event {
        case .drew(let s): effect = s == seat ? .draw : nil
        case .discarded: effect = .discard
        case .claimed(let s, let kind):
            effect = kind == .kong ? .kong : .meld
            say("\(name(s)): \(kind.title)!")
            // The word on the banner, said aloud. There is no recording for an American quint.
            switch kind {
            case .chow: speak(.chow, by: s)
            case .pung: speak(.pung, by: s)
            case .kong: speak(.kong, by: s)
            case .quint, .sextet: break
            }
        case .riichi(let s):
            effect = .meld
            let call = rules == .riichi ? "Riichi!" : "Ready!"
            say(s == seat ? call : "\(name(s)): \(call)")
        case .kong(let s):
            effect = .kong
            say("\(name(s)): Kong!")
            speak(.kong, by: s)
        case .jokerExchanged(let s):
            effect = .jokerSwap
            say(rules == .indian ? (s == seat ? "You took a joker back" : "\(name(s)) took a joker back") : "\(name(s)) swapped for a joker")
        case .flower(let s):
            effect = .flower
            if s != seat { say("\(name(s)) drew a flower") }
            speak(.flower, by: s)
        case .charlestonPassed: effect = .pass
        case .charlestonEnded:
            effect = nil
            say("\(name(game.dealer)) (East) starts")
        case .won(let s):
            effect = s == seat ? .win : .winOpponent
            say(s == seat ? "Mahjong!" : "\(name(s)): Mahjong!")
            speak(.mahjong, by: s)
        case .outranked(let loser, let wanted, let winner, let with):
            // Only the player's own call: it explains why the tile they asked for went elsewhere.
            effect = nil
            if loser == seat { say(Self.outranked(by: name(winner), with: with, wanted: wanted), for: 3) }
        case .wallExhausted:
            effect = .wallGame
            say("The wall is empty")
        case .aborted(let reason):
            effect = .wallGame
            say(naming(reason))
        case .suitsVoided:
            effect = nil
            say("\(name(game.dealer)) starts")
        case .kongPaid(let s, let amount):
            effect = nil
            say("\(collects(s)) \(amount) for the kong")
        case .calling(let s, let fishing):
            // The hand-ready sound already marks your own hand becoming ready.
            effect = nil
            say(s == seat ? "You are \(fishing ? "fishing" : "calling"): one tile from Mah-Jong"
                : "\(name(s)) is \(fishing ? "fishing" : "calling")")
        case .bonusPaid(let s, let amount, let reason):
            effect = nil
            say("\(collects(s)) \(amount): \(reason.prefix(1).lowercased() + reason.dropFirst())")
        case .setAside(let s, let faces):
            effect = .flower
            let what = faces.count == 1 ? "the \(faces[0].name())" : "\(faces.count) tiles"
            say(s == seat ? "You set \(what) aside" : "\(name(s)) set \(what) aside")
        case .bounced(let s, let face):
            effect = .jokerSwap
            say(s == seat ? "The \(face.name()) comes out of your pung" : "\(name(s)) pushed a joker out of a pung")
        case .dealt: effect = nil
        }
        if let effect { play(effect) }
        if settings.haptics { feedbackTick += 1 }
    }

    /// What to call the stretch of play in progress: the round's wind, or the hand number
    /// under rules that have no winds.
    public var roundLabel: String {
        isAmerican || rules == .sichuan ? "Hand \(match.handNumber)" : game.isGoulash ? "Goulash" : "\(game.prevalentWind.name) round"
    }

    private func collects(_ s: Seat) -> String { s == seat ? "You collect" : "\(name(s)) collects" }

    /// A player's score including anything already paid during the hand in progress
    /// (Sichuan and Singaporean pay kongs and bonus tiles on the spot).
    public func runningScore(_ seat: Seat) -> Int {
        match.scores[seat] + (match.currentHandRecorded ? 0 : game.ledger?[seat] ?? 0)
    }

    /// What a call is for, as it is said at the table.
    nonisolated static func word(for claim: Claim) -> String {
        switch claim {
        case .win: "Mahjong"
        case .chow: "chow"
        case .pung: "pung"
        case .kong: "kong"
        case .expose(let ids): Meld.Kind.ofSize(ids.count + 1).rawValue
        case .pass: "pass"
        }
    }

    /// Why the player's call for a discard came to nothing: a higher call beats a lower one,
    /// and between two alike the player nearer in turn comes first.
    nonisolated static func outranked(by winner: String, with: Claim, wanted: Claim) -> String {
        let theirs = word(for: with)
        return with.priority > wanted.priority ? "\(winner)'s \(theirs) beats your \(word(for: wanted))"
                                                : "\(winner)'s \(theirs) comes before yours"
    }

    private func say(_ text: String, for seconds: Double = 1.6) {
        banner = text
        bannerTick += 1
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { withAnimation { self?.banner = nil } }
        }
    }

    /// Schedules whatever happens next without the human: computer turns, or the end of the hand.
    private func advance() {
        stepTask?.cancel()
        updateCallWindow()
        promptIfOffered()
        if game.phase == .finished {
            finishHand()
            return
        }
        let bots = game.seatsToAct.filter { $0 != seat }
        // After riichi the hand is locked. Unless the drawn tile wins, it goes straight back out.
        if !autoplay, mode == .discard, let drawn = turnOptions.mustDiscard, !turnOptions.canWin, turnOptions.concealedKongs.isEmpty {
            stepTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(self?.fastForDemo == true ? 0.05 : 0.7))
                guard !Task.isCancelled, let self, self.mode == .discard, self.turnOptions.mustDiscard == drawn else { return }
                self.perform(.discard(drawn))
            }
            return
        }
        if autoplay, let stop = autoplayUntil, game.phase == .turn, game.current == seat,
           game.players.reduce(0, { $0 + $1.discards.count }) >= stop {
            autoplay = false
            if let name = demoAim {
                demoAim = nil
                if plans.contains(where: { $0.name == name }) {
                    aim(for: .named(name))
                } else if let nearest = plans.first.map({ Aim.named($0.name) }) ?? progress.first.map({ Aim.card($0.hand.id) }) {
                    aim(for: nearest)
                }
            }
        }
        if autoplay && game.seatsToAct.contains(seat) {
            stepTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(self?.fastForDemo == true ? 0.05 : self?.settings.speed.botDelay ?? 0.5))
                guard !Task.isCancelled, let self, let action = Coach.suggestion(self.game, seat: self.seat, aim: self.aim) else { return }
                self.perform(action)
            }
            return
        }
        guard !bots.isEmpty else { return }
        var delay: Double
        switch game.phase {
        case .turn: delay = settings.speed.botDelay
        case .charleston: delay = 0.3
        default: delay = settings.speed.botDelay * 0.7
        }
        if fastForDemo { delay = 0.05 }
        stepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            self.runBots()
        }
    }

    /// A soft cue that a discard can be claimed and the game is waiting for a decision. Not
    /// given in advanced play, where noticing that is the player's job.
    private func promptIfOffered() {
        guard mode == .claim, let w = game.claimWindow else {
            promptedTileID = nil
            return
        }
        guard promptedTileID != w.tile.id else { return }
        promptedTileID = w.tile.id
        if !advanced && !autoplay && !claimOptions.isEmpty { play(.prompt, after: 0.25) }
    }

    private func runBots() {
        for s in game.seatsToAct where s != seat {
            guard game.seatsToAct.contains(s) else { continue }
            let action = Bot(level: config.botLevels[s - 1]).decide(game, seat: s, rng: &rng)
            apply(action, by: s)
        }
        withAnimation(.snappy(duration: 0.3)) { refresh() }
        advance()
    }

    private func finishHand() {
        match.recordResult()
        if persists { MatchStore.save(match) }
        refresh()
        if statsRecordedFor != match.handNumber, let result = game.result {
            statsRecordedFor = match.handNumber
            let over = match.isOver
            let won = result.winner == seat || result.otherWinners?.contains { $0.seat == seat } == true
            let first = match.standings.first == seat
            let score = match.scores[seat]
            if over { playMatchJingle(won: first, after: result.winner == nil ? .wallGame : won ? .win : .winOpponent) }
            // Hand lists, or values of the player's choosing, put the game under its own heading.
            let apart = config.addedHands != nil || config.plainHandValue != nil
            if persists { settings.updateStats(for: config.rules, withSets: apart) { s in
                s.handsPlayed += 1
                if won { s.handsWon += 1 }
                if result.winner == nil { s.wallGames += 1 }
                if won && result.points > s.bestPoints {
                    s.bestPoints = result.points
                    s.bestHand = result.lines.first?.name ?? ""
                }
                if over {
                    s.matchesPlayed += 1
                    if first { s.matchesWon += 1 }
                    s.totalScore += score
                }
            } }
            // A hand the player won goes among their best, if it is good enough.
            if persists, var hand = BestHand(winning: result, seat: seat, rules: config.rules, names: config.names) {
                if apart { hand.withSets = true }
                settings.recordBest(hand)
            }
        }
        stepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { self?.showResult = true }
        }
    }

    /// The match is over: once the sound that ended the last hand has finished, play the
    /// jingle for winning or losing the match.
    private func playMatchJingle(won: Bool, after last: SoundPlayer.Effect) {
        let wait = settings.sound && !SoundPlayer.muted && !fastForDemo ? sound.duration(of: last) + 0.2 : 0
        jingleTask?.cancel()
        jingleTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            self?.play(won ? .matchWin : .matchLose)
        }
    }
}

/// Positions set up by hand, for demos, screenshots and tests of things that seldom come up
/// at a chosen moment.
public enum DemoScenes {
    /// A small set of the player's own, for showing the editor: three hands, for several games.
    public static let sampleSet: HandSet = {
        var windy = SetHand(name: "Windy Ones", tiles: ["pung 1 A, pung 1 B, pung 1 C, E S W N, single wind"], play: .pungs, scores: [
            RuleSet.australian.rawValue: HandValue(value: 1000, fishing: 400, exposed: 500, exposedFishing: 200),
            RuleSet.british.rawValue: HandValue(value: 1000, fishing: 400),
            RuleSet.hongKong.rawValue: HandValue(value: 8),
        ])
        var tail = SetHand(name: "Dragon's Tail", tiles: ["1-9 A, pung wind, pair dragon", "1-9 A, pung dragon, pair wind"], scores: [
            RuleSet.australian.rawValue: HandValue(value: 1000, fishing: 400),
        ])
        var sevens = SetHand(name: "Lucky Sevens", tiles: ["FF 7777a 7777b 7777c"], play: .open, scores: [RuleSet.american.rawValue: HandValue(value: 60)])
        windy.id = UUID(uuidString: "00000000-0000-4000-8000-0000000000A1")!
        tail.id = UUID(uuidString: "00000000-0000-4000-8000-0000000000A2")!
        sevens.id = UUID(uuidString: "00000000-0000-4000-8000-0000000000A3")!
        return HandSet(id: "sample-set", name: "Club hands", about: "Three hands our club plays.", hands: [windy, tail, sevens])
    }()

    /// Indian: your turn, with a pung on the table that has a joker in it, the real tile to
    /// take the joker's place in your hand, and several pairs of tiles to put down with it.
    public static func indianJoker() -> Game? {
        let hands = ["5p 345m 22s 88s 9s 1p ESW", "5p 1h 19m 19p 19s NN CFP", "19m 19p 19s EE SS WW C", "5p 2m 67m 2p 67p 34s 6s NN F"]
            .map(TileFace.parse)
        // Drawn in this order; the rest of the set follows, shuffled the same way every time.
        let draws = TileFace.parse("9m 7s 1m 6p")
        var rest = RuleSet.indian.makeTiles().map(\.face)
        for face in hands.flatMap({ $0 }) + draws {
            if let i = rest.firstIndex(of: face) { rest.remove(at: i) }
        }
        var rng = SeededRNG(seed: 5)
        rest.shuffle(using: &rng)
        var game = Game(rules: .indian, hands: hands, wall: rest + draws.reversed(), dealer: 3)
        func tile(_ seat: Seat, _ face: String) -> Int? {
            game.players[seat].hand.first { $0.face == TileFace.parse(face)[0] }?.id
        }
        do {
            // The dealer throws a 5 of Dots, and the player after you pungs it with a joker.
            guard let thrown = tile(3, "5p") else { return nil }
            try game.apply(.discard(thrown), by: 3)
            try game.apply(.claim(.pung), by: 1)
            // Then a round of discards that nobody can use brings the turn to you.
            for (seat, face) in [(1, "C"), (2, "7s"), (3, "1m")] {
                guard let id = tile(seat, face) else { return nil }
                try game.apply(.discard(id), by: seat)
            }
        } catch {
            return nil
        }
        guard game.phase == .turn, game.current == 0, game.turnOptions(for: 0)?.jokerExchanges.isEmpty == false else { return nil }
        return game
    }
}

/// What a page asks of the sheet it is shown in (see `AppModel.sheetWish`).
struct SheetWish: Equatable {
    /// How wide the page is now, and how tall the sheet would have to be at that width.
    var width: CGFloat
    var height: CGFloat
}

/// App-wide state shared by every screen.
@MainActor @Observable
public final class AppModel {
    public enum Sheet: String, Identifiable {
        /// `hands` is the match so far, hand by hand; `breakdown` is the hand just finished.
        case newGame, help, reference, tiles, hands, breakdown, statistics, settings, handSets
        public var id: String { rawValue }
    }

    public let settings: AppSettings
    public let themes: ThemeStore
    /// The player's own hand lists, and the ones the game comes with.
    public let handSets: HandSetLibrary
    public private(set) var session: GameSession?
    public var sheet: Sheet?
    /// For a demo: the breakdown opens straight into going back over the play, at this step
    /// (`--review <step>`, with `--sheet breakdown`; a step past the end is the last).
    public private(set) var demoReviewStep: Int?
    /// From the launch options: the rule set New Game opens on, and for Vietnamese the sets
    /// of jokers. Neither is saved.
    public private(set) var demoNewGameRules: RuleSet?
    public private(set) var demoJokerSets: Int?
    /// From the launch options (`--theme <id>`): a theme to show instead of the player's own,
    /// which is left as it was.
    private var demoTheme: String?
    /// From the launch options: a hand list for Hand Lists to open on, and a hand of it to open
    /// in the editor. Each is used once.
    var demoOpenSet: String?
    var demoOpenHand: Int?
    /// And a part of that hand to open: its place among the parts, or the name of a kind of
    /// part to add (`pung`, `listed`, `chow`).
    var demoOpenPart: String?
    /// On the Mac a sheet is given a size and keeps it. A page that would rather not scroll,
    /// as going back over a hand would not, says here how wide it is and how tall the sheet
    /// would have to be to show all of it, and the sheet takes what the window allows. Nil
    /// when the page showing wants nothing more than the usual size.
    var sheetWish: SheetWish?
    public private(set) var hasSavedMatch: Bool

    public convenience init() { self.init(handSets: nil) }

    /// With a library of hand lists of a test's own, or the player's where none is given.
    init(handSets given: HandSetLibrary?) {
        settings = AppSettings()
        themes = ThemeStore()
        // A demo, or a test that asks for it, starts with no sets of the player's and saves none.
        let args = ProcessInfo.processInfo.arguments
        handSets = given ?? HandSetLibrary(saves: !args.contains("--demo") && !args.contains("--fresh-sets") && !args.contains("--sample-set"))
        hasSavedMatch = MatchStore.load().map { !$0.isOver } ?? false
        applyLaunchOptions(ProcessInfo.processInfo.arguments)
    }

    /// Launch options for demos, screenshots and UI tests:
    /// `--demo chinese|american` deals a match straight away, `--autoplay` lets the coach play
    /// your seat, `--fast` speeds the computer players up, `--advanced` turns on advanced calling
    /// for the demo, `--mute` silences the sound effects, `--sheet <name>` opens a screen,
    /// `--review <step>` opens the breakdown at that step of the play,
    /// `--hand <name>|nearest` opens a hand in the strip laid out with the player's tiles,
    /// `--aim <name>|nearest` aims for one once `--pause-at` has stopped the coach.
    private func applyLaunchOptions(_ args: [String]) {
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        guard args.contains(where: { $0.hasPrefix("--") }) else { return }
        if args.contains("--mute") { SoundPlayer.silent = true }
        demoTheme = value("--theme")
        if args.contains("--sample-set") { handSets.save(DemoScenes.sampleSet) }
        if let rules = value("--demo").flatMap(RuleSet.init(rawValue:)) {
            let seed = UInt64(value("--seed") ?? "") ?? 42
            // `--rule <name>` switches on one of the rule set's options, and may be repeated.
            let options = zip(args, args.dropFirst()).filter { $0.0 == "--rule" }.compactMap { HouseRule(rawValue: $0.1) }
            // `--jokers <n>` plays Vietnamese with that many sets of jokers.
            var setup: VietnameseSetup?
            if rules == .vietnamese, let sets = value("--jokers").flatMap(Int.init), sets > 1 {
                var modern = VietnameseSetup()
                modern.jokerSets = sets
                setup = modern
            }
            var config = MatchConfig(rules: rules, hands: 2, houseRules: options.isEmpty ? nil : options, vietnamese: setup)
            // `--sets <id>,<id>` adds hand lists, highest first, with `own` for the game's own
            // hands (left out if it is not named); `--values <n>` scores Australian hands at
            // their own values, with `n` for a hand that has none.
            if let named = value("--sets") {
                var pick = HandPick()
                pick.order = named.split(separator: ",").map(String.init)
                pick.ownOn = pick.order.contains(HandPick.own)
                config.addedHands = pick.choice(from: handSets.all, rules: rules)
            }
            if rules == .australian { config.plainHandValue = value("--values").flatMap(Int.init) }
            // `--minimum <n>` sets what a hand must be worth to go out, where the rules let a table say.
            config.minimumPoints = value("--minimum").flatMap(Int.init)
            var match = Match(config: config, seed: seed)
            // `--goulash` deals the British hand that follows a drawn one.
            if (rules == .british || rules == .australian) && args.contains("--goulash") {
                match.game = Game(rules: rules, dealer: match.game.dealer, seed: seed, houseRules: config.activeHouseRules, goulash: true,
                                  added: config.addedHands, plainHandValue: config.plainHandValue)
                match.game.minimumPoints = config.playedMinimum
            }
            // `--joker-on-table` opens an Indian hand at a turn where a joker can be taken back.
            if rules == .indian && args.contains("--joker-on-table"), let scene = DemoScenes.indianJoker() {
                match.game = scene
            }
            // A demo never touches the player's saved match or statistics.
            let demo = GameSession(match: match, settings: settings, persists: false)
            demo.autoplay = args.contains("--autoplay")
            demo.autoplayUntil = value("--pause-at").flatMap(Int.init)
            if args.contains("--advanced") { demo.advancedOverride = true }
            if args.contains("--fast") { demo.fastForDemo = true }
            demo.demoHand = value("--hand")
            demo.demoAim = value("--aim")
            demo.freshDeal = true
            session = demo
        }
        // `--sample-set` puts a small set of the player's own in the library, `--open-set <id>`
        // opens Hand Lists on a set (`sample` for that one), and `--open-hand <n>` opens its
        // nth hand in the editor.
        demoOpenSet = value("--open-set").map { $0 == "sample" ? DemoScenes.sampleSet.id : $0 }
        demoOpenHand = value("--open-hand").flatMap(Int.init)
        demoOpenPart = value("--open-part")
        demoReviewStep = value("--review").flatMap(Int.init)
        // `--rules <name>` opens New Game on that rule set (with `--sheet newGame`).
        demoNewGameRules = value("--rules").flatMap(RuleSet.init(rawValue:))
        demoJokerSets = value("--jokers").flatMap(Int.init)
        if let name = value("--sheet"), Sheet(rawValue: name) == .breakdown, session != nil {
            // There is nothing to break down until a hand is over: open it once the first one
            // is, after the result card has come up.
            Task { [weak self] in
                while let model = self, model.session?.match.history.isEmpty == true {
                    try? await Task.sleep(for: .seconds(0.5))
                }
                try? await Task.sleep(for: .seconds(2))
                if self?.session != nil { self?.sheet = .breakdown }
            }
        } else if let name = value("--sheet") {
            #if os(macOS)
            // Once the window has drawn what lies behind the sheet.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(1.2))
                self?.sheet = Sheet(rawValue: name)
            }
            #else
            sheet = Sheet(rawValue: name)
            #endif
        }
    }

    public var theme: TableTheme { themes.theme(demoTheme ?? settings.themeID) }
    public var tileStyle: TileStyle { themes.tileStyle(settings.tileStyleID) }

    public func startMatch(_ config: MatchConfig) {
        // The sets themselves are not part of what is remembered: only which were chosen,
        // which New Game keeps for each set of rules.
        var remembered = config
        remembered.addedHands = nil
        settings.config = remembered
        session?.stop()
        let match = Match(config: config, seed: UInt64.random(in: 1...UInt64.max / 4))
        MatchStore.save(match)
        hasSavedMatch = true
        sheet = nil
        let table = GameSession(match: match, settings: settings)
        table.freshDeal = true
        session = table
    }

    public func resumeMatch() {
        guard let match = MatchStore.load() else { hasSavedMatch = false; return }
        session = GameSession(match: match, settings: settings)
    }

    public func leaveTable() {
        session?.stop()
        if let s = session, s.persists {
            MatchStore.save(s.match)
            hasSavedMatch = !s.match.isOver
        }
        session = nil
    }
}
