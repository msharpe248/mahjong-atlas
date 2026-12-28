import SwiftUI
import MahjongCore

/// The buttons that go with the human's current decision.
struct ActionBar: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var app
    var session: GameSession
    var compact: Bool
    /// How the Sort button appears among these buttons: with the word, or as an icon where
    /// space is short.
    enum SortStyle { case labelled, icon }
    var sort = SortStyle.labelled

    var body: some View {
        // On a phone the call buttons need the whole row, so the prompt goes above them.
        let stacked = compact && (session.mode == .claim || (session.advanced && session.mode == .discard))
        VStack(alignment: .trailing, spacing: 4) {
            if let text = session.notice {
                message(text, icon: "hand.raised.fill")
                    .accessibilityIdentifier("call-refused")
            } else if let text = session.hintText {
                message(text, icon: "lightbulb.fill")
            } else if let text = session.shortfall {
                message(text, icon: "exclamationmark.circle.fill")
                    .accessibilityIdentifier("short-of-points")
            } else if let text = session.aimNote {
                message(text, icon: "scope")
                    .accessibilityIdentifier("aim-note")
            }
            if !session.jokerChoices.isEmpty {
                // Choosing how to take a joker back: the ways need a row to themselves, and
                // scroll sideways where there are more than fit.
                prompt.frame(maxWidth: compact ? .infinity : nil, alignment: .leading)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { jokerChoiceButtons }
                    ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { jokerChoiceButtons } }
                }
            } else if stacked {
                prompt.frame(maxWidth: .infinity, alignment: .leading)
                // Sort gives way when the calls on offer fill the row.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { buttons(withSort: true) }
                    HStack(spacing: 6) { buttons(withSort: false) }
                    // More ways to call than the row holds (a joker adds chows): they scroll.
                    ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { buttons(withSort: false) } }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                HStack(spacing: 8) {
                    prompt
                    Spacer(minLength: 0)
                    if compact {
                        buttons(withSort: true)
                    } else {
                        // On a wide table the buttons are never the ones to be squeezed: the
                        // prompt wraps, and the player's sets beside the bar are drawn smaller.
                        HStack(spacing: 8) { buttons(withSort: true) }
                            .fixedSize()
                    }
                }
            }
            if session.advanced {
                // Always takes up its space, so the table does not shift as windows open and close.
                CallCountdown(window: session.callWindow)
                    .frame(width: compact ? nil : 260, height: 3)
            }
        }
        .frame(maxWidth: compact ? .infinity : nil)
        .frame(minHeight: 38)
    }

    private func message(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(look.theme.onAccent.color)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(look.theme.accent.color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var promptText: String? {
        let game = session.game
        switch session.mode {
        case .waiting:
            if game.phase == .charleston { return "Waiting for the others to pass…" }
            if let w = game.claimWindow, !w.pending.isEmpty { return "Waiting for calls…" }
            return "\(session.name(game.current)) to play"
        case .discard:
            if session.inRiichi { return session.turnOptions.canWin ? "\(session.readyTitle): this tile wins" : "\(session.readyTitle): waiting to win" }
            if !session.jokerChoices.isEmpty { return "Take Joker: the tile you give, and the set you put down" }
            if session.turnOptions.heldFlower != nil { return "A flower: throw it, or set it aside" }
            return game.lastDrawnID == nil ? "Discard a tile" : "Your turn"
        case .setAside:
            let flower = game.players[session.seat].hand.contains { game.isBonusTile($0.face) }
            return flower ? "Before play: set the flower aside, or keep it to throw" : "Before play: raise any jokers to set aside, or keep them"
        case .claim:
            guard let w = game.claimWindow else { return nil }
            let what = w.tile.face.name(american: session.isAmerican)
            if w.from == session.seat { return "You have thrown enough to win at once, if nobody goes out on it" }
            return game.phase == .robKong ? "\(session.name(w.from)) is adding a \(what)" : "\(session.name(w.from)) discarded the \(what)"
        case .charlestonPass(let count, let blind):
            guard let c = game.charleston else { return nil }
            if c.step == .courtesyPass { return "Courtesy pass: choose \(count) for \(session.name((session.seat + 2) % 4))" }
            let target = session.name(game.passTarget(of: session.seat) ?? (session.seat + c.step.offset) % 4)
            // An exchange between two players, each giving and getting, is said as one.
            if game.exchangesInPairs { return "Goulash: exchange 3 with \(target)" }
            return "\(c.title) (to \(target))" + (blind ? " — fewer is a blind pass" : "")
        case .voidSuit: return "Choose a suit to give up for this hand"
        case .vote: return "Do a second Charleston?"
        case .courtesyOffer: return "Courtesy pass: how many tiles will you trade across?"
        case .finished: return session.game.result?.headline
        }
    }

    @ViewBuilder private var prompt: some View {
        if let text = promptText {
            Text(text)
                .font(.system(size: compact ? 12 : 14, weight: .medium))
                .foregroundStyle(look.theme.text.color)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }

    /// Sorting the hand is on offer whoever's turn it is.
    @ViewBuilder private func sortButton(_ shown: Bool) -> some View {
        if shown {
            // Not while a hand is aimed for: the tiles are kept in its order. The button keeps
            // its place, so nothing on the table moves.
            TableButton(sort == .labelled ? "Sort" : "", systemImage: "arrow.up.arrow.down", key: "s") { session.sortHand() }
                .accessibilityLabel("Sort")
                .accessibilityIdentifier("sort-hand")
                .disabled(session.aimed != nil)
        }
    }

    @ViewBuilder private func buttons(withSort: Bool) -> some View {
        switch session.mode {
        case .waiting:
            sortButton(withSort)
            if session.game.phase != .charleston {
                // The same buttons as on your own turn, greyed out, so that Sort stays put as
                // the turn goes round the table.
                TableButton(compact && session.advanced ? "" : "Hint", systemImage: "lightbulb") {}
                    .accessibilityLabel("Hint")
                    .disabled(true)
                TableButton("Discard", prominent: true) {}
                    .disabled(true)
            }
        case .discard:
            if !session.jokerChoices.isEmpty {
                jokerChoiceButtons
            } else if session.advanced {
                advancedTurnButtons(withSort: withSort)
            } else {
                turnButtons(withSort: withSort)
            }
        case .claim:
            sortButton(withSort)
            if session.advanced { advancedClaimButtons } else { claimButtons }
        case .charlestonPass(let count, let blind):
            sortButton(withSort)
            TableButton("Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
            let n = session.selection.count
            let ready = n == count || (blind && n < 3)
            TableButton(blind && n < 3 ? "Pass \(n) + \(3 - n) blind" : "Pass \(n)/\(count)", prominent: true, key: .return) {
                session.passCharleston()
            }
            .disabled(!ready)
        case .setAside:
            sortButton(withSort)
            TableButton(compact ? "" : "Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
                .accessibilityLabel("Hint")
            let n = session.selection.count
            TableButton(n == 0 ? "Keep" : "Set Aside \(n)", prominent: true, key: .return) { session.setAside() }
                .accessibilityIdentifier("set-aside")
        case .voidSuit:
            sortButton(withSort)
            TableButton(compact ? "" : "Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
                .accessibilityLabel("Hint")
            ForEach(Suit.allCases, id: \.self) { suit in
                TableButton(GameSession.suitName(suit), prominent: true) { session.voidSuit(suit) }
            }
        case .vote:
            sortButton(withSort)
            TableButton("Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
            TableButton("Stop", key: .escape) { session.vote(false) }
            TableButton("Continue", prominent: true, key: .return) { session.vote(true) }
        case .courtesyOffer:
            sortButton(withSort)
            ForEach(0..<4, id: \.self) { n in
                TableButton("\(n)", prominent: n == 0, key: KeyEquivalent(Character("\(n)"))) { session.offerCourtesy(n) }
            }
        case .finished:
            sortButton(withSort)
            TableButton("Show Result", prominent: true, key: .return) { withAnimation(.snappy) { session.showResult = true } }
        }
    }

    @ViewBuilder private func turnButtons(withSort: Bool) -> some View {
        let o = session.turnOptions
        let american = session.isAmerican
        if o.canWin {
            TableButton("Mahjong", systemImage: "crown.fill", prominent: true, key: "m") { session.declareWin() }
        }
        if o.canAbort {
            TableButton("Nine Terminals", key: "9") { session.abortHand() }
        }
        if !o.riichiDiscards.isEmpty {
            TableButton(session.readyTitle, key: "r") { session.declareRiichi() }
        }
        ForEach(o.concealedKongs, id: \.self) { face in
            TableButton("Kong \(face.name(american: american))", key: "k") { session.kong(face, concealed: true) }
        }
        ForEach(o.addKongs, id: \.self) { face in
            TableButton("Add to Kong \(face.name(american: american))", key: "k") { session.kong(face, concealed: false) }
        }
        if session.rules == .vietnamese { vietnameseButtons(o) }
        if session.rules == .indian {
            // One button, however many ways there are; the ways are offered once it is pressed.
            if !o.jokerExchanges.isEmpty {
                TableButton(compact ? "Joker" : "Take Joker", systemImage: compact ? nil : "arrow.left.arrow.right", key: "j") { session.takeJoker() }
                    .accessibilityLabel("Take Joker")
                    .accessibilityIdentifier("take-joker")
            }
        } else {
            ForEach(o.jokerExchanges, id: \.self) { x in
                TableButton("Swap joker (\(session.name(x.owner)))", systemImage: "arrow.left.arrow.right", key: "j") { session.exchange(x) }
            }
        }
        sortButton(withSort)
        // On a phone, anything else on offer leaves no room for the word.
        let crowded = compact && (o.canWin || o.canAbort || !o.riichiDiscards.isEmpty || !o.concealedKongs.isEmpty || !o.addKongs.isEmpty || !o.jokerExchanges.isEmpty
                                  || !o.setAside.isEmpty || !o.bounces.isEmpty)
        TableButton(crowded ? "" : "Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
            .accessibilityLabel("Hint")
        TableButton("Discard", prominent: !o.canWin, key: .return) { session.discardSelected() }
            .disabled(session.selection.count != 1 && o.mustDiscard == nil)
    }

    /// Vietnamese: setting a joker (or a flower held back) aside, and pushing a joker out of a
    /// pung on the table with the real tile.
    @ViewBuilder private func vietnameseButtons(_ o: TurnOptions) -> some View {
        ForEach(o.bounces, id: \.self) { b in
            TableButton(compact ? "Push Out" : "Push Out Joker", key: "j") { session.bounce(b) }
                .accessibilityIdentifier("push-out-joker")
        }
        if session.asidePair != nil {
            TableButton(compact ? "Both Aside" : "Set Both Aside", key: "b") { session.setAsidePair() }
                .accessibilityIdentifier("set-both-aside")
        }
        if !o.setAside.isEmpty {
            TableButton("Set Aside", key: "a") { session.setAside() }
                .disabled(!(session.selection.count == 1 && o.setAside.contains(session.selection[0])) && o.heldFlower == nil)
                .accessibilityIdentifier("set-aside")
        }
    }

    /// Indian: the ways to take a joker back, each shown as the tile given and the set that
    /// goes down with the joker.
    @ViewBuilder private var jokerChoiceButtons: some View {
        TableButton("Cancel", key: .escape) { session.cancelJokerChoice() }
        let hand = session.game.players[session.seat].hand
        ForEach(session.jokerChoices, id: \.self) { x in
            let give = hand.first { $0.id == x.handTileID }?.face
            let melds = session.game.players[x.owner].melds
            let joker = (x.meldIndex < melds.count ? melds[x.meldIndex].tiles.first { session.game.isWild($0) }?.face : nil) ?? .flower(1)
            let set = hand.filter { x.with.contains($0.id) }.map(\.face).sorted() + [joker]
            if let give {
                JokerChoiceButton(give: give, set: set, from: x.owner == session.seat ? "your own set" : session.name(x.owner)) { session.exchange(x) }
            }
        }
    }

    @ViewBuilder private var claimButtons: some View {
        // On a phone, several ways to claim leave no room for the word.
        TableButton(compact && session.claimOptions.count > 1 ? "" : "Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
            .accessibilityLabel("Hint")
        TableButton("Pass", key: .escape) { session.claim(.pass) }
        ForEach(session.claimOptions, id: \.self) { claimChoice($0) }
    }

    /// One specific claim, as a button that makes it.
    @ViewBuilder private func claimChoice(_ option: Claim) -> some View {
        let hand = session.game.players[session.seat].hand
        switch option {
        case .win:
            TableButton("Mahjong", systemImage: "crown.fill", prominent: true, key: "m") { session.claim(.win) }
        case .pung:
            TableButton("Pung", prominent: true, key: "p") { session.claim(.pung) }
        case .kong:
            TableButton("Kong", prominent: true, key: "k") { session.claim(.kong) }
        case .chow(let ids):
            let faces = (hand.filter { ids.contains($0.id) }.map(\.face) + [session.game.claimWindow?.tile.face].compactMap { $0 }).sorted()
            ChowButton(faces: faces, showsWord: !compact) { session.claim(option) }
        case .expose(let ids) where session.rules == .vietnamese:
            // A pung made with jokers, or on a joker thrown: shown tile by tile.
            let faces = (hand.filter { ids.contains($0.id) }.map(\.face) + [session.game.claimWindow?.tile.face].compactMap { $0 }).sorted()
            ChowButton(faces: faces, showsWord: !compact, word: "Pung", key: "p") { session.claim(option) }
        case .expose(let ids):
            let jokers = hand.filter { ids.contains($0.id) && $0.face.isJoker }.count
            let title = Meld.Kind.ofSize(ids.count + 1).title + (jokers > 0 ? " (\(jokers) joker\(jokers == 1 ? "" : "s"))" : "")
            TableButton(title, prominent: true, key: ids.count == 2 ? "p" : ids.count == 3 ? "k" : "q") { session.claim(option) }
        case .pass:
            EmptyView()
        }
    }

    // MARK: Advanced play
    //
    // The same buttons are offered every time, whether or not the call is possible, so the
    // buttons themselves say nothing about the player's hand.

    @ViewBuilder private func advancedTurnButtons(withSort: Bool) -> some View {
        TableButton("Mahjong", systemImage: compact ? nil : "crown.fill", key: "m") { session.call(.mahjong) }
        if session.isAmerican {
            TableButton("Joker", systemImage: compact ? nil : "arrow.left.arrow.right", key: "j") { session.call(.joker) }
        } else {
            TableButton("Kong", key: "k") { session.call(.kong) }
            // Indian: always offered, like the other calls, where jokers are in play.
            if session.jokersCanBeTaken { TableButton("Joker", key: "j") { session.call(.joker) } }
            if session.rules == .vietnamese {
                TableButton(compact ? "Push" : "Push Out", key: "j") { session.call(.joker) }
                TableButton(compact ? "Aside" : "Set Aside", key: "a") { session.setAside() }
            }
        }
        if session.turnOptions.canAbort {
            TableButton("Nine Terminals", key: "9") { session.abortHand() }
        }
        if session.rules == .riichi && !session.inRiichi {
            // Always offered, like the other calls, so that it says nothing about the hand.
            TableButton("Riichi", key: "r") { session.declareRiichi() }
        } else if !session.turnOptions.riichiDiscards.isEmpty {
            TableButton(session.readyTitle, key: "r") { session.declareRiichi() }
        }
        sortButton(withSort)
        TableButton(compact ? "" : "Hint", systemImage: "lightbulb", key: "h") { session.requestHint() }
            .accessibilityLabel("Hint")
        TableButton("Discard", prominent: true, key: .return) { session.discardSelected() }
            .disabled(session.selection.count != 1 && session.turnOptions.mustDiscard == nil)
    }

    @ViewBuilder private var advancedClaimButtons: some View {
        TableButton("Pass", key: .escape) { session.claim(.pass) }
        if !session.callChoices.isEmpty {
            // The call has been announced; these are the ways to make it.
            ForEach(session.callChoices, id: \.self) { claimChoice($0) }
        } else {
            if session.isAmerican {
                TableButton("Call", key: "p") { session.call(.expose) }
            } else {
                TableButton("Chow", key: "c") { session.call(.chow) }
                TableButton("Pung", key: "p") { session.call(.pung) }
                TableButton("Kong", key: "k") { session.call(.kong) }
            }
            TableButton("Mahjong", key: "m") { session.call(.mahjong) }
        }
    }
}

/// A thin bar that empties as the time to call a discard runs out.
private struct CallCountdown: View {
    @Environment(\.look) private var look
    var window: (start: Date, duration: TimeInterval)?

    var body: some View {
        GeometryReader { geo in
            if let window {
                TimelineView(.animation) { timeline in
                    let left = max(0, 1 - timeline.date.timeIntervalSince(window.start) / max(window.duration, 0.01))
                    Capsule()
                        .fill(look.theme.accent.color)
                        .frame(width: geo.size.width * left)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A button styled for the felt: accent-filled when it is the main choice.
struct TableButton: View {
    @Environment(\.look) private var look
    @Environment(\.isEnabled) private var enabled
    var title: String
    var systemImage: String?
    var prominent: Bool
    var key: KeyEquivalent?
    var action: () -> Void

    init(_ title: String, systemImage: String? = nil, prominent: Bool = false, key: KeyEquivalent? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.prominent = prominent
        self.key = key
        self.action = action
    }

    var body: some View {
        let button = Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage) }
                if !title.isEmpty { Text(title).lineLimit(1) }
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(prominent ? look.theme.onAccent.color : look.theme.text.color)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(prominent ? look.theme.accent.color : look.theme.panel.color, in: Capsule())
            .overlay(Capsule().strokeBorder(look.theme.text.opacity(prominent ? 0 : 0.25), lineWidth: 1))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        if let key {
            button.keyboardShortcut(key, modifiers: [])
        } else {
            button
        }
    }
}

/// One way of taking a joker back: the tile given for it, and the set that goes down with it.
private struct JokerChoiceButton: View {
    @Environment(\.look) private var look
    var give: TileFace
    var set: [TileFace]
    var from: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                TileView(face: give, width: 18, style: look.tiles, showIndex: false, american: false)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(look.theme.onAccent.color)
                HStack(spacing: 1) {
                    ForEach(Array(set.enumerated()), id: \.offset) { _, f in
                        TileView(face: f, width: 18, style: look.tiles, showIndex: false, american: false)
                    }
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 36)
            .background(look.theme.accent.color, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Give the \(give.name()) for the joker in \(from), and put down " + set.map { $0.isFlower ? "the joker" : $0.name() }.joined(separator: ", "))
        .accessibilityIdentifier("joker-choice")
    }
}

/// A chow choice shown as the three tiles it would make.
private struct ChowButton: View {
    @Environment(\.look) private var look
    var faces: [TileFace]
    /// Show the word as well as the tiles. Left out on a phone, where the tiles say enough.
    var showsWord = true
    var word = "Chow"
    var key: KeyEquivalent = "c"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if showsWord {
                    Text(word).font(.system(size: 14, weight: .semibold)).foregroundStyle(look.theme.onAccent.color)
                        .lineLimit(1).fixedSize()
                }
                HStack(spacing: 1) {
                    ForEach(Array(faces.enumerated()), id: \.offset) { _, f in
                        TileView(face: f, width: 18, style: look.tiles, showIndex: false, american: false)
                    }
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 36)
            .background(look.theme.accent.color, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(key, modifiers: [])
        .accessibilityLabel(word + " " + faces.map { $0.name() }.joined(separator: ", "))
    }
}
