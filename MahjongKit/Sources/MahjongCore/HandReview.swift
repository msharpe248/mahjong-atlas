import Foundation

/// The play of one hand: the game as it was dealt, and every action taken in it. Because a
/// game changes only through its actions, this is enough to play the hand over again.
public struct HandReplay: Codable, Sendable {
    public var opening: Game
    public var moves: [Move]

    public init(opening: Game, moves: [Move]) {
        self.opening = opening
        self.moves = moves
    }
}

/// One moment of a hand being gone back over: the table as it stood after something happened.
public struct ReviewStep: Sendable, Identifiable {
    public var id: Int
    /// The game as it stood after the step.
    public var game: Game
    /// What happened, sentence by sentence, with players written `@0` to `@3`.
    public var text: [String]
    /// The tile a player has just drawn and still holds (at the end of the hand, the tile it
    /// was won on), and the tile just discarded, if it is still on the table.
    public var drawnID: Int?
    public var thrownID: Int?
    /// The seats that are one tile from a complete hand.
    public var ready: [Seat]
}

extension HandReplay {
    /// The hand step by step, from the deal to the end. A step ends whenever the game comes to
    /// rest: a player is about to discard, or the hand is over. So one step is usually a
    /// discard, anything called on it, and the next player's draw.
    ///
    /// Nil if the actions cannot be played over, which means the record was made by a version
    /// of the game whose rules have since changed.
    public func steps() -> [ReviewStep]? {
        var game = opening
        let rules = game.rules
        func name(_ face: TileFace) -> String { face.name(american: rules == .american) }

        // Who is ready is worked out again only for a hand that has changed.
        var ready = [false, false, false, false]
        var held: [[Int]] = [[], [], [], []]
        func refreshReady() -> [Seat] {
            var newly: [Seat] = []
            let winners = game.phase == .finished ? [game.result?.winner].compactMap { $0 } + (game.result?.otherWinners ?? []).map(\.seat) : []
            for s in 0..<4 {
                // A player who has gone out is no longer waiting for anything.
                if game.hasWon(s) || winners.contains(s) {
                    ready[s] = false
                    continue
                }
                let p = game.players[s]
                let ids = p.hand.map(\.id).sorted() + [p.melds.count]
                guard ids != held[s] else { continue }
                held[s] = ids
                // A player in the middle of a turn holds a tile too many to be waiting.
                guard p.hand.count % 3 == 1 else { continue }
                let now: Bool
                switch rules {
                case .american: now = Coach.cardProgress(game, seat: s, limit: 1).first?.distance == 1
                // The game itself marks who is fishing, after each of their discards; trying
                // every tile against every hand on the sheet again would be slow.
                case .australian: now = game.calling?[s] == true
                default: now = !game.waitingFaces(for: s).isEmpty
                }
                if now && !ready[s] { newly.append(s) }
                ready[s] = now
            }
            return newly
        }

        var steps: [ReviewStep] = []
        var sentences: [String] = []
        var drawn: Int?
        var thrown: Int?
        func emit() {
            let newly = refreshReady()
            if game.phase != .finished {
                let dealt = steps.isEmpty
                sentences += newly.map { dealt ? "@\($0) was dealt a ready hand: one tile from complete." : "@\($0) became ready: one tile from a complete hand." }
            }
            let onTable = thrown.flatMap { id in game.players.contains { $0.discards.contains { $0.id == id } } ? id : nil }
            // At the end of the hand the tile to mark is the one it was won on.
            let marked = game.phase == .finished ? game.result?.winningTile?.id : drawn
            let inHand = marked.flatMap { id in game.phase != .finished && game.phase != .turn ? nil
                : game.players[game.current].hand.contains { $0.id == id } ? id : nil }
            steps.append(ReviewStep(id: steps.count, game: game, text: sentences, drawnID: inHand, thrownID: onTable,
                                    ready: (0..<4).filter { ready[$0] }))
            sentences = []
            drawn = nil
            thrown = nil
        }
        sentences = ["The hands as they were dealt."]
        emit()

        var lastKong: (seat: Seat, face: TileFace, concealed: Bool)?
        for move in moves {
            let before = game
            game.alwaysAsked = move.asked
            let events: [GameEvent]
            do { events = try game.apply(move.action, by: move.seat) } catch { return nil }
            switch move.action {
            case .concealedKong(let face): lastKong = (move.seat, face, true)
            case .addKong(let face): lastKong = (move.seat, face, false)
            default: break
            }
            var newFlowers = (0..<4).map { s in Array(game.players[s].flowers.dropFirst(before.players[s].flowers.count)) }
            let window = before.claimWindow
            for event in events {
                switch event {
                case .dealt, .calling:
                    break
                case .drew(let s):
                    guard let tile = game.players[s].hand.first(where: { $0.id == game.lastDrawnID }) else { break }
                    drawn = tile.id
                    sentences.append("@\(s) drew \(name(tile.face))\(game.drewReplacement ? " as a replacement" : "").")
                case .flower(let s):
                    guard !newFlowers[s].isEmpty else { break }
                    sentences.append("@\(s) drew \(name(newFlowers[s].removeFirst().face)) and set it aside.")
                case .riichi(let s):
                    sentences.append("@\(s) declared \(rules == .riichi ? "riichi" : "a ready hand").")
                case .discarded(let s, let face):
                    thrown = game.lastDiscard?.id ?? game.claimWindow?.tile.id
                    sentences.append("@\(s) discarded \(name(face)).")
                case .claimed(let s, let kind):
                    // The discard has just been told, in this same step.
                    let what = window.map { $0.tile.id == thrown ? "it" : name($0.tile.face) } ?? "it"
                    sentences.append("@\(s) called \(what) for a \(kind.title.lowercased()).")
                case .outranked(let loser, let wanted, by: _, _):
                    let what: String
                    switch wanted {
                    case .win: what = "to go out"
                    case .chow: what = "for a chow"
                    case .pung: what = "for a pung"
                    case .kong: what = "for a kong"
                    default: what = "for a set"
                    }
                    sentences.append("@\(loser) called it too, \(what), and lost out.")
                case .kong(let s):
                    if let k = lastKong, k.seat == s {
                        sentences.append(k.concealed ? "@\(s) declared a concealed kong of \(name(k.face))."
                                         : "@\(s) added the fourth \(name(k.face)) to a pung, making a kong.")
                    } else {
                        sentences.append("@\(s) declared a kong.")
                    }
                    lastKong = nil
                case .jokerExchanged(let s):
                    sentences.append("@\(s) took a joker from a set on the table, giving the tile it stood for.")
                case .charlestonPassed(let step):
                    sentences.append("\(before.charleston?.title ?? step.title).")
                case .charlestonEnded:
                    sentences.append("The exchanges are over, and play begins.")
                case .suitsVoided:
                    let suits = (0..<4).compactMap { s in (game.voided?[s] ?? nil).map { "\(["Characters", "Dots", "Bamboo"][$0.rawValue]) for @\(s)" } }
                    sentences.append("Everyone named the suit they give up: \(suits.joined(separator: ", ")).")
                case .kongPaid(let s, let amount):
                    sentences.append("@\(s) collected \(amount) for the kong.")
                case .bonusPaid(let s, let amount, let reason):
                    sentences.append("@\(s) collected \(amount): \(reason).")
                case .setAside(let s, let faces):
                    guard !faces.isEmpty else { break }
                    let names = faces.map { "the \(name($0))" }
                    let list = names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1] : names[0]
                    sentences.append("@\(s) set \(list) aside\(before.phase == .opening ? " before play began" : "").")
                case .bounced(let s, let face):
                    sentences.append("@\(s) put the real tile into a pung, and the \(name(face)) came out of it to be set aside.")
                case .won(let s) where rules == .vietnamese && game.result?.winningTile == nil:
                    let thrown = game.thrownSpecial?[s].count ?? 0
                    sentences.append("Nobody went out on it, and @\(s) won at once: \(thrown) flowers and jokers thrown safely.")
                case .won(let s):
                    if let w = window, before.phase == .robKong {
                        sentences.append("@\(s) went out by robbing the kong, on \(name(w.tile.face)).")
                    } else if let w = window {
                        sentences.append(w.tile.id == thrown ? "@\(s) went out on it." : "@\(s) went out on \(name(w.tile.face)), discarded by @\(w.from).")
                    } else if before.phase == .turn, before.current == s,
                              let tile = before.players[s].hand.first(where: { $0.id == before.lastDrawnID }) {
                        sentences.append("@\(s) went out by drawing \(name(tile.face)).")
                    } else {
                        sentences.append("@\(s) went out.")
                    }
                case .wallExhausted:
                    sentences.append("The wall ran out.")
                case .aborted(let reason):
                    sentences.append("\(reason).")
                }
            }
            // The game is at rest unless a discard or a kong is still being answered.
            if !sentences.isEmpty && game.phase != .claims && game.phase != .robKong { emit() }
        }
        if !sentences.isEmpty { emit() }
        return steps
    }
}

extension HandRecord {
    /// The hand gone back over step by step. Nil if the play was not kept, or if playing it
    /// over no longer comes to the result that was recorded.
    public func review() -> [ReviewStep]? {
        guard let steps = replay?.steps(), let end = steps.last?.game,
              end.phase == .finished, end.result?.payments == result.payments else { return nil }
        return steps
    }
}
