import SwiftUI
import MahjongCore

/// A finished hand gone back over, step by step, with every player's tiles face up: what
/// each player held, drew and threw, and how close each hand was at every point.
struct ReviewView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    var record: HandRecord
    var rules: RuleSet
    var seats: Seats
    /// The step to open at. One past the end opens at the last.
    var start = 0

    @State private var steps: [ReviewStep]?
    @State private var loaded = false
    @State private var index = 0
    @State private var memo = Memo()
    /// The room the page has and the room its contents take, measured as they are laid out.
    @State private var room = Room()
    @State private var fit = Fit()

    /// The part of the page the contents scroll in, and the height of the bars above and
    /// below it (the title, and the controls), which with it make up the whole sheet.
    struct Room: Equatable {
        var width: CGFloat = 0
        var height: CGFloat = 0
        var bars: CGFloat = 0

        init() {}

        init(_ proxy: GeometryProxy) {
            width = proxy.size.width
            height = proxy.size.height
            bars = proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
        }
    }

    /// The tallest the contents have been as they are now laid out: at this width, in this
    /// many columns. Kept at the tallest so that the sheet on the Mac grows to hold a fuller
    /// step and then stays put, instead of changing size with every step.
    struct Fit: Equatable {
        var width: CGFloat = 0
        var columns = 0
        var tallest: CGFloat = 0

        mutating func take(_ size: CGSize, columns: Int) {
            if abs(size.width - width) >= 1 || columns != self.columns {
                width = size.width
                self.columns = columns
                tallest = size.height
            } else {
                tallest = max(tallest, size.height)
            }
        }
    }

    /// Two players fit side by side from this width, and with the smaller tiles of an
    /// iPhone or of a sheet on an iPad, from less.
    nonisolated static let sideBySide: CGFloat = 860
    nonisolated static let sideBySideSmall: CGFloat = 700

    nonisolated static func columns(width: CGFloat, small: Bool) -> Int {
        width >= (small ? sideBySideSmall : sideBySide) ? 2 : 1
    }

    /// How near each hand is at each step, worked out once and kept: going back and forth
    /// asks for the same steps again and again.
    final class Memo {
        var near: [Int: (away: Int, nearest: [NearHand])?] = [:]
    }

    var body: some View {
        Group {
            if let steps, !steps.isEmpty {
                page(steps)
            } else if loaded {
                Text("The play of this hand cannot be shown. It was recorded by an earlier version of the game, and the rules have changed since.")
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Hand \(record.number): the play")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onChange(of: room) { ask() }
        .onChange(of: fit) { ask() }
        .onDisappear { app.sheetWish = nil }
        .task {
            guard !loaded else { return }
            steps = record.review()
            index = min(max(start, 0), max((steps?.count ?? 1) - 1, 0))
            loaded = true
        }
    }

    private func page(_ steps: [ReviewStep]) -> some View {
        let step = steps[min(max(index, 0), steps.count - 1)]
        // In turn from the player.
        let order = (0..<4).map { (seats.seat + $0) % 4 }
        let wide = Self.columns(width: room.width, small: sizeClass == .compact) == 2
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                caption(step, of: steps.count)
                if wide {
                    ForEach([0, 2], id: \.self) { k in
                        HStack(alignment: .top, spacing: 28) {
                            panel(step, order[k]).frame(maxWidth: .infinity, alignment: .topLeading)
                            panel(step, order[k + 1]).frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                        if k == 0 { Divider() }
                    }
                } else {
                    ForEach(0..<4, id: \.self) { k in
                        panel(step, order[k])
                        if k < 3 { Divider() }
                    }
                }
            }
            .padding()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { fit.take($0, columns: wide ? 2 : 1) }
        }
        .onGeometryChange(for: Room.self) { Room($0) } action: { room = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) { controls(steps.count) }
    }

    /// Asks the sheet for the height that shows everything without scrolling: the tallest
    /// the contents have been, and the bars above and below them. Only the Mac and the iPad
    /// have a sheet that can be resized; elsewhere nothing comes of asking.
    private func ask() {
        guard room.height > 0, fit.tallest > 0 else { return }
        app.sheetWish = SheetWish(width: room.width, height: (fit.tallest + room.bars).rounded(.up))
    }

    // MARK: What happened

    private func caption(_ step: ReviewStep, of count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(step.id == 0 ? "The deal" : "Step \(step.id) of \(count - 1)")
                    .font(.headline)
                    .accessibilityIdentifier("review-step")
                Spacer(minLength: 8)
                Text(step.game.phase == .finished ? "The hand is over" : Self.wall(step.game.tilesToDraw))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(seats.telling(step.text))
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("review-text")
            let shown = step.game.doraIndicators
            if !shown.isEmpty {
                HStack(spacing: 6) {
                    Text(shown.count == 1 ? "Dora indicator" : "Dora indicators").font(.footnote).foregroundStyle(.secondary)
                    row(shown.enumerated().map { (id: $0.offset, face: $0.element, red: false) }, width: small)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Dora indicators: " + shown.map { $0.name() }.joined(separator: ", "))
            }
            if let wild = step.game.wildFace {
                Text("Every \(wild.name()) is a joker in this hand.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        // Tall enough for the usual two lines, so the hands below do not jump about.
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .topLeading)
    }

    static func wall(_ left: Int) -> String {
        left == 1 ? "1 tile left to draw" : "\(left) tiles left to draw"
    }

    // MARK: One player

    private var large: CGFloat { sizeClass == .compact ? 21 : 26 }
    private var small: CGFloat { sizeClass == .compact ? 15 : 18 }
    /// On the Mac, where the sheet can be made to fit, each part of a player's panel keeps its
    /// height from step to step, so the players below do not move up and down as sets are
    /// called and hands come ready. Elsewhere the room is too short to spend on that.
    private var steady: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
    private var american: Bool { rules == .american }

    private func panel(_ step: ReviewStep, _ s: Seat) -> some View {
        let game = step.game
        let p = game.players[s]
        let out = Self.hasGoneOut(s, in: game)
        let near = out ? nil : closest(step, s)
        let drawn = p.hand.first { $0.id == step.drawnID }
        let hand = p.hand.filter { $0.id != step.drawnID }.sorted { ($0.face, $0.id) < ($1.face, $1.id) }
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(seats.name(s)).font(.title3.bold())
                Text("\(game.seatWind(s).name)\(s == game.dealer ? ", dealer" : "")\(game.hasDeclaredRiichi(s) ? (rules == .riichi ? ", riichi declared" : ", ready hand declared") : "")")
                    .font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(Self.standing(out: out, ready: step.ready.contains(s), away: near?.away))
                    .font(.subheadline.bold())
                    .padding(.horizontal, 9).padding(.vertical, 2)
                    .background(out || step.ready.contains(s) ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(Color.secondary.opacity(0.18)), in: Capsule())
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("review-player-\(s)")
            Flow(spacing: 9, lineSpacing: 6) {
                HStack(spacing: 1) { tiles(hand, width: large) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("In hand: " + hand.map { $0.face.name(american: american) }.joined(separator: ", "))
                if let drawn {
                    tile(drawn, width: large, marked: true)
                        .accessibilityLabel("\(game.phase == .finished ? "Winning tile" : "Just drawn"): \(drawn.face.name(american: american))")
                }
                ForEach(p.melds) { meld in
                    VStack(spacing: 1) {
                        HStack(spacing: 1) { tiles(meld.tiles, width: large) }
                        Text(meld.kind.title + (meld.kind == .kong && meld.concealed ? ", concealed" : ""))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(meld.kind.title): " + meld.tiles.map { $0.face.name(american: american) }.joined(separator: ", "))
                }
                if !p.flowers.isEmpty {
                    HStack(spacing: 1) { tiles(p.flowers, width: small) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Set aside: " + p.flowers.map { $0.face.name(american: american) }.joined(separator: ", "))
                }
            }
            // Room for the name under a called set, whether or not one has been called yet.
            .frame(minHeight: steady ? TileView.height(for: large) + 13 : nil, alignment: .topLeading)
            ZStack(alignment: .topLeading) {
                if !out { heading(step, s, near) }
            }
            .frame(minHeight: steady ? TileView.height(for: small) : nil, alignment: .topLeading)
            HStack(alignment: .top, spacing: 6) {
                Text("Discards").font(.footnote).foregroundStyle(.secondary)
                if p.discards.isEmpty {
                    Text("none on the table").font(.footnote).foregroundStyle(.tertiary)
                } else {
                    Flow(spacing: 1, lineSpacing: 2) {
                        ForEach(p.discards) { t in tile(t, width: small, marked: t.id == step.thrownID) }
                    }
                }
            }
            // As tall with nothing thrown yet as with a row of discards.
            .frame(minHeight: TileView.height(for: small), alignment: .topLeading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Discards: " + (p.discards.isEmpty ? "none on the table" : p.discards.map { $0.face.name(american: american) }.joined(separator: ", ")))
            .accessibilityIdentifier("review-discards-\(s)")
        }
        .accessibilityElement(children: .contain)
    }

    /// What a hand that is still being played is waiting for, or what it is closest to.
    @ViewBuilder private func heading(_ step: ReviewStep, _ s: Seat, _ near: (away: Int, nearest: [NearHand])?) -> some View {
        let waiting = step.ready.contains(s) && rules.isClassic ? step.game.waitingFaces(for: s) : []
        if !waiting.isEmpty {
            HStack(spacing: 6) {
                Text("Waiting for").font(.footnote.weight(.semibold))
                row(waiting.map { (id: $0.index, face: $0, red: false) }, width: small)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Waiting for " + waiting.map { $0.name(american: american) }.joined(separator: ", "))
        } else if let near, let line = NearLine(near.nearest, rules: rules) {
            line.font(.footnote).foregroundStyle(.secondary)
        }
    }

    static func hasGoneOut(_ s: Seat, in game: Game) -> Bool {
        if game.hasWon(s) { return true }
        guard game.phase == .finished, let r = game.result else { return false }
        return r.winner == s || r.otherWinners?.contains { $0.seat == s } == true
    }

    static func standing(out: Bool, ready: Bool, away: Int?) -> String {
        if out { return "Went out" }
        if ready { return "Ready" }
        guard let away else { return "No hand in reach" }
        return away == 0 ? "Complete" : away == 1 ? "1 away" : "\(away) away"
    }

    private func closest(_ step: ReviewStep, _ s: Seat) -> (away: Int, nearest: [NearHand])? {
        let key = step.id * 4 + s
        if let known = memo.near[key] { return known }
        let found = Coach.closest(step.game, seat: s)
        memo.near[key] = found
        return found
    }

    // MARK: Tiles

    private func tiles(_ tiles: [Tile], width: CGFloat) -> some View {
        ForEach(tiles) { t in tile(t, width: width, marked: false) }
    }

    private func tile(_ t: Tile, width: CGFloat, marked: Bool) -> some View {
        TileView(face: t.face, width: width, style: app.tileStyle, showIndex: app.settings.showIndices, american: american, red: t.isRed, frame: t.frame)
            .overlay {
                if marked { RoundedRectangle(cornerRadius: width * 0.16).strokeBorder(Color.orange, lineWidth: 2.5) }
            }
    }

    private func row(_ faces: [(id: Int, face: TileFace, red: Bool)], width: CGFloat) -> some View {
        Flow(spacing: 1, lineSpacing: 2) {
            ForEach(faces, id: \.id) { f in
                TileView(face: f.face, width: width, style: app.tileStyle, showIndex: app.settings.showIndices, american: american, red: f.red)
            }
        }
    }

    // MARK: Moving through the hand

    private func controls(_ count: Int) -> some View {
        let last = count - 1
        return HStack(spacing: 14) {
            button("backward.end.fill", "First step", "review-first", disabled: index <= 0) { index = 0 }
            button("chevron.backward", "Back one step", "review-back", disabled: index <= 0) { index = max(0, index - 1) }
                .keyboardShortcut(.leftArrow, modifiers: [])
            Slider(value: Binding(get: { Double(min(index, last)) }, set: { index = Int($0.rounded()) }), in: 0...Double(max(last, 1)), step: 1)
                .accessibilityLabel("Step")
                .accessibilityValue("\(min(index, last)) of \(last)")
                .accessibilityIdentifier("review-slider")
            button("chevron.forward", "Forward one step", "review-forward", disabled: index >= last) { index = min(last, index + 1) }
                .keyboardShortcut(.rightArrow, modifiers: [])
            button("forward.end.fill", "Last step", "review-last", disabled: index >= last) { index = last }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func button(_ symbol: String, _ label: String, _ id: String, disabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.weight(.semibold)).frame(width: 34, height: 34).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(disabled ? AnyShapeStyle(Color.secondary.opacity(0.5)) : AnyShapeStyle(.tint))
        .disabled(disabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// "Closest to Half Flush (3 away) and All Pungs (4 away)." For the American game, the lines
/// of the card as they are printed.
struct NearLine: View {
    @Environment(AppModel.self) private var app
    var hands: [NearHand]
    var rules: RuleSet

    /// Nil when there is nothing to name beyond a complete hand of any kind.
    init?(_ nearest: [NearHand], rules: RuleSet) {
        let named = nearest.filter { $0.name != "Any complete hand" }
        guard !named.isEmpty else { return nil }
        self.hands = named
        self.rules = rules
    }

    var body: some View {
        if rules == .american {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(hands, id: \.self) { hand in
                    HStack(spacing: 6) {
                        // The card of the match at the table, which may have hands added to it.
                        if let id = hand.card, let card = Optional(app.session?.game.card ?? .standard), card.hands.indices.contains(id) {
                            CardPatternText(hand: card.hands[id], size: 12)
                        } else {
                            Text(hand.name)
                        }
                        Text(Self.distance(hand.away))
                    }
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            Text(Self.sentence(hands))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func distance(_ away: Int) -> String {
        away == 0 ? "complete" : "\(away) away"
    }

    static func sentence(_ hands: [NearHand]) -> String {
        let parts = hands.map { "\($0.name) (\(distance($0.away)))" }
        let list = parts.count > 1 ? parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1] : parts[0]
        return "Closest to \(list)."
    }
}

extension Seats {
    /// Sentences from the engine, with names put to the players and each begun with a capital.
    func telling(_ sentences: [String]) -> String {
        sentences.map { sentence in
            let named = naming(sentence)
            return named.prefix(1).uppercased() + named.dropFirst()
        }.joined(separator: " ")
    }
}
