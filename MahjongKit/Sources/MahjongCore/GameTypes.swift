import Foundation

/// Seats are numbered 0–3 in turn order. Play passes from seat `n` to seat `n + 1`.
public typealias Seat = Int

public struct Meld: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case chow, pung, kong, quint, sextet

        public var title: String { rawValue.capitalized }
        public static func ofSize(_ n: Int) -> Kind { [.pung, .kong, .quint, .sextet][min(max(n, 3), 6) - 3] }
    }

    public var kind: Kind
    public var tiles: [Tile]
    /// The natural tile of the set (lowest tile for a chow).
    public var face: TileFace
    /// A concealed kong: declared from four self-drawn tiles.
    public var concealed: Bool
    /// Who discarded the claimed tile, if the set was made from a discard.
    public var from: Seat?
    public var claimedTileID: Int?

    public var id: Int { tiles[0].id }
    public var hasJoker: Bool { tiles.contains { $0.face.isJoker } }
}

public struct PlayerState: Codable, Sendable {
    public var hand: [Tile] = []
    public var melds: [Meld] = []
    public var flowers: [Tile] = []
    public var discards: [Tile] = []
}

public enum Claim: Codable, Sendable, Hashable {
    case pass
    case win
    /// Chinese: the ids of the two hand tiles that join the discard.
    case chow([Int])
    case pung
    case kong
    /// American: the ids of the hand tiles (naturals and jokers) that join the discard.
    case expose([Int])

    /// Which call takes a tile that more than one player wants: the higher number. Between
    /// equals it is the player nearest in turn after the one who threw it.
    public var priority: Int {
        switch self {
        case .pass: 0
        case .chow: 1
        case .pung, .kong, .expose: 2
        case .win: 3
        }
    }
}

public enum Action: Codable, Sendable, Hashable {
    case discard(Int)
    /// Riichi: declare a ready hand while discarding this tile.
    case riichi(Int)
    /// Riichi, with abortive draws: call the hand off for nine different terminals and honors.
    case abortHand
    /// Sichuan: name the suit to give up for this hand.
    case voidSuit(Suit)
    /// Declare mahjong on a self-drawn tile.
    case declareWin
    case concealedKong(TileFace)
    case addKong(TileFace)
    /// American: swap a natural tile from the hand for a joker in someone's exposure.
    case exchangeJoker(handTileID: Int, owner: Seat, meldIndex: Int)
    /// Indian: take a joker back from a set on the table by giving the real tile it stands
    /// for, and put it straight down again with two tiles from the hand as a new pung or chow.
    case recoverJoker(handTileID: Int, owner: Seat, meldIndex: Int, with: [Int])
    case claim(Claim)
    case charlestonPass([Int])
    case charlestonVote(Bool)
    case courtesyOffer(Int)
    /// Vietnamese: lay these jokers (or a flower held back) down as bonus tiles and draw a
    /// replacement for each. Before play begins, an empty list means "none, carry on".
    case setAside([Int])
    /// Vietnamese: put the real tile into a pung on the table that has a joker in it. The joker
    /// comes out as a bonus tile, and a replacement is drawn.
    case bounce(handTileID: Int, meldIndex: Int)
}

/// One action of a hand, as it was taken.
public struct Move: Codable, Sendable, Hashable {
    public var seat: Seat
    public var action: Action
    /// The seats that were being asked about every discard at the time (see `Game.alwaysAsked`).
    public var asked: [Seat]?
}

public enum Phase: String, Codable, Sendable {
    case charleston
    /// Vietnamese: before play, each player in turn says which jokers they set aside.
    case opening
    /// Sichuan: each player is choosing the suit they will give up.
    case voiding
    /// The current player holds an extra tile and must discard (or win, kong, swap a joker).
    case turn
    /// Other players may claim the last discard.
    case claims
    /// Other players may win on the tile being added to a melded pung.
    case robKong
    case finished
}

public struct Charleston: Codable, Sendable, Equatable {
    public enum Step: Int, Codable, Sendable, CaseIterable {
        case firstRight, firstAcross, firstLeft, vote, secondLeft, secondAcross, secondRight, courtesyOffer, courtesyPass

        /// How many seats along the tiles travel.
        public var offset: Int {
            switch self {
            case .firstRight, .secondRight: 1
            case .firstAcross, .secondAcross, .courtesyPass: 2
            case .firstLeft, .secondLeft: 3
            default: 0
            }
        }
        /// On these passes a player may forward incoming tiles unseen instead of giving their own.
        public var allowsBlind: Bool { self == .firstLeft || self == .secondRight }
        public var isPass: Bool { offset != 0 }
        public var title: String {
            switch self {
            case .firstRight: "First Charleston: pass 3 right"
            case .firstAcross: "First Charleston: pass 3 across"
            case .firstLeft: "First Charleston: pass 3 left"
            case .vote: "Second Charleston?"
            case .secondLeft: "Second Charleston: pass 3 left"
            case .secondAcross: "Second Charleston: pass 3 across"
            case .secondRight: "Second Charleston: pass 3 right"
            case .courtesyOffer: "Courtesy pass"
            case .courtesyPass: "Courtesy pass: trade across"
            }
        }
    }

    public var step: Step = .firstRight
    /// British: the three exchanges before a goulash (across, right, left), not a Charleston.
    public var goulash: Bool?
    /// Whether tiles may be forwarded unseen on this pass.
    public var allowsBlind: Bool { goulash != true && step.allowsBlind }
    public var title: String {
        guard goulash == true else { return step.title }
        return "Goulash: pass 3 \(step.offset == 2 ? "across" : step.offset == 1 ? "right" : "left")"
    }
    public var selections: [[Int]?] = [nil, nil, nil, nil]
    public var votes: [Bool?] = [nil, nil, nil, nil]
    public var offers: [Int?] = [nil, nil, nil, nil]
    /// Agreed courtesy-pass size per seat.
    public var agreed: [Int] = [0, 0, 0, 0]
}

public struct ClaimWindow: Codable, Sendable {
    public var tile: Tile
    public var from: Seat
    public var pending: [Seat]
    public var responses: [Claim?]
}

public struct ScoreLine: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var detail: String
    public var points: Int
    /// British: this line doubles the hand this many times instead of adding points.
    public var doubles: Int? = nil
    public var id: String { name + detail }
}

public struct HandResult: Codable, Sendable {
    /// nil when the wall ran out with no winner.
    public var winner: Seat?
    /// The player who discarded the winning tile, if any.
    public var loser: Seat?
    public var selfDrawn: Bool
    public var winningTile: Tile?
    public var headline: String
    public var lines: [ScoreLine]
    public var points: Int
    /// Net change in score for each seat.
    public var payments: [Int]
    /// American: the card hand that was made.
    public var cardHandID: Int?
    /// Australian: which of the ways the hand is written in was made, counting from nought,
    /// where an added hand is written in more than one.
    public var cardWay: Int?
    /// Riichi: whether the dealer keeps the deal, the riichi stakes left on the table for the
    /// next hand, and who was ready when a hand was drawn.
    public var dealerKeeps: Bool?
    public var sticksLeft: Int?
    public var readySeats: [Seat]?
    /// Why a hand ended without anyone winning or the wall running out. Players are written
    /// as `@0` to `@3`, for whoever shows it to put names to.
    public var note: String?
    /// British: what each player's own hand scored. The losers settle between themselves too.
    public var handScores: [Int]?
    /// Singaporean: what was paid on the spot during the hand, for kongs and bonus tiles.
    public var sidePayments: [SidePayment]?
    /// A heading to use for a hand nobody won, in place of the usual one.
    public var title: String?
    /// Who deals the next hand, where the rules decide that from this one (Sichuan).
    public var nextDealer: Seat?
    /// Indian: the winner's concealed tiles as tile ids, set by set with the pair last.
    public var arrangement: [[Int]]?
    /// Riichi: anyone else who won on the same discard.
    public var otherWinners: [OtherWinner]?
    /// Players who called the winning tile too and lost it to the winner.
    public var beaten: [BeatenClaim]?
    /// Every player's tiles when the hand ended and what they scored, in seat order.
    public var sheets: [HandSheet]?
    /// Every payment that makes up `payments`, with what it was for. Nil where the payments
    /// could not be accounted for one by one (a hand begun before this was recorded).
    public var transfers: [Transfer]?
}

/// A call for a discard that lost out to another player's.
public struct BeatenClaim: Codable, Sendable, Equatable {
    public var seat: Seat
    public var claim: Claim
}

/// A payment made on the spot during a hand, outside the scoring of any win.
public struct SidePayment: Codable, Sendable, Identifiable, Equatable {
    public var seat: Seat
    /// What each of the other three players paid.
    public var each: Int
    public var reason: String
    public var id: String { "\(seat)-\(reason)" }
}

/// A second (or third) player winning on the same discard.
public struct OtherWinner: Codable, Sendable, Identifiable {
    public var seat: Seat
    public var headline: String
    public var lines: [ScoreLine]
    public var points: Int
    public var id: Int { seat }
}

/// A player's riichi declaration.
public struct RiichiState: Codable, Sendable, Equatable {
    public var declared = false
    /// Declared on the first turn, before any call.
    public var double = false
    /// Still within one turn of declaring, with no call since.
    public var ippatsu = false
    /// The tile thrown when declaring, shown turned sideways.
    public var tileID: Int?
}

public enum GameEvent: Sendable, Equatable {
    case dealt
    case drew(Seat)
    case flower(Seat)
    case discarded(Seat, TileFace)
    case claimed(Seat, Meld.Kind)
    case kong(Seat)
    case riichi(Seat)
    case jokerExchanged(Seat)
    case charlestonPassed(Charleston.Step)
    case charlestonEnded
    case won(Seat)
    case wallExhausted
    /// The hand was called off early, for the reason given.
    case aborted(String)
    /// Sichuan: everyone has named the suit they are giving up.
    case suitsVoided
    /// Sichuan: points changed hands at once for a kong.
    case kongPaid(Seat, Int)
    /// British: a player is one tile from going out, and says so. True when the hand they
    /// are waiting to complete is a special one ("fishing").
    case calling(Seat, Bool)
    /// Singaporean: a player was paid at once, for the reason given.
    case bonusPaid(Seat, Int, String)
    /// A player's call for the discard lost to another's: who called and what for, then who
    /// took the tile and with what. It follows the event for the call that won.
    case outranked(Seat, Claim, by: Seat, Claim)
    /// Vietnamese: a player set these jokers or flowers aside by choice.
    case setAside(Seat, [TileFace])
    /// Vietnamese: a player pushed a joker out of a pung on the table with the real tile.
    case bounced(Seat, TileFace)
}

public enum GameError: Error, Equatable {
    case illegal(String)
}

public struct TurnOptions: Sendable {
    public struct JokerExchange: Sendable, Hashable {
        public var handTileID: Int
        public var owner: Seat
        public var meldIndex: Int
        /// Indian: the two tiles from the hand that go down with the joker as a new set.
        public var with: [Int] = []
    }

    public var canWin = false
    /// Riichi, with abortive draws: the hand may be called off (nine different terminals and
    /// honors on the first turn).
    public var canAbort = false
    /// Sichuan: with four tiles or fewer left in the wall, a hand that can win has to.
    public var mustWin = false
    public var concealedKongs: [TileFace] = []
    public var addKongs: [TileFace] = []
    public var jokerExchanges: [JokerExchange] = []
    /// Riichi: tiles that may be discarded to declare riichi (each leaves a ready hand).
    public var riichiDiscards: [Int] = []
    /// Riichi: after declaring, the only tile that may be discarded is the one just drawn.
    public var mustDiscard: Int?
    /// Riichi: tiles that may not be discarded this turn, because they would only swap with
    /// the tile just called.
    public var barredDiscards: [TileFace] = []
    /// Vietnamese: the tiles that may be set aside as bonus tiles now (jokers after a draw, or
    /// a flower held back), and the jokers that can be pushed out of a pung on the table.
    public var setAside: [Int] = []
    public var bounces: [Bounce] = []
    /// Vietnamese: a flower in the hand, which has to be thrown or set aside this turn.
    public var heldFlower: Int?

    public struct Bounce: Sendable, Hashable {
        public var handTileID: Int
        public var meldIndex: Int
    }

    public init() {}
}
