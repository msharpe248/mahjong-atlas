import SwiftUI
import MahjongCore

/// The table: three opponents, the discards, and the human's hand and controls.
/// Lays itself out for a wide table (Mac, iPad, phone in landscape) or a tall one (phone upright).
public struct GameView: View {
    @Environment(AppModel.self) private var app
    @Namespace private var tileSpace
    @State private var drag = TableDrag()
    var session: GameSession
    /// Stands in for the screen's own margins when a picture of the table is drawn off screen.
    var margins: EdgeInsets?

    public init(session: GameSession) { self.session = session }

    /// A table drawn as it would be on a screen with these margins round it.
    public init(session: GameSession, margins: EdgeInsets) {
        self.session = session
        self.margins = margins
    }

    public var body: some View {
        let look = TableLook(theme: app.theme, tiles: app.tileStyle, showIndex: app.settings.showIndices,
                             american: session.isAmerican,
                             // Riichi is played reading who threw what, so its discards are always by player.
                             discards: session.rules == .riichi ? .byPlayer : app.settings.discardStyle,
                             namespace: tileSpace)
        GeometryReader { geo in
            let tall = geo.size.width < 640 && geo.size.height > geo.size.width
            // A column the system keeps at one side for the clock: the table is laid over it.
            let strip = tall ? SideStrip.none : SideStrip(size: geo.size, margins: margins ?? geo.safeAreaInsets)
            let size = CGSize(width: geo.size.width + strip.width, height: geo.size.height)
            ZStack {
                // On screen the felt runs under the margins by itself; in a picture drawn off
                // screen it is stretched over the margins that were given.
                FeltBackground(theme: look.theme)
                    .padding(margins.map { EdgeInsets(top: -$0.top, leading: -$0.leading, bottom: -$0.bottom, trailing: -$0.trailing) } ?? EdgeInsets())
                Group {
                    Group {
                        if tall { TallTable(session: session, size: size) } else { WideTable(session: session, size: size, strip: strip) }
                    }
                    .padding(.top, 4)
                    BannerView(session: session)
                }
                .padding(.leading, -strip.leading)
                .padding(.trailing, -strip.trailing)
                if session.showResult {
                    Color.black.opacity(0.45).ignoresSafeArea()
                        .onTapGesture {}
                    let short = geo.size.height < 480 && geo.size.width > geo.size.height
                    ResultView(session: session, wide: short)
                        .padding(tall ? 10 : short ? 12 : 24)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
            }
            .coordinateSpace(.named(TableDrag.space))
        }
        .environment(\.look, look)
        .environment(drag)
        .modifier(ArrowKeys(session: session))
        .sensoryFeedback(.impact(weight: .light), trigger: session.feedbackTick)
        .onAppear { session.start() }
        .onDisappear { session.stop() }
    }
}

/// A column down one side of the screen that the system keeps clear for the clock and the
/// signal marks, as on the inner screen of an iPhone Duo, where it is 84 points wide and the
/// marks fill only its top. The felt already runs under it; on a table with room to spare the
/// table does too, keeping clear of the marks, which makes the middle of the table that much
/// wider.
///
/// It is told apart from the margins of an ordinary phone on its side by being on one side
/// only: those are the same on both sides.
struct SideStrip: Equatable {
    /// How far the table reaches past the screen's own margin on each side.
    var leading: CGFloat = 0
    var trailing: CGFloat = 0
    /// The height to keep clear at the top of the table on the strip's side, for the marks.
    var top: CGFloat = 0

    var width: CGFloat { leading + trailing }
    var isEmpty: Bool { width == 0 }

    static let none = SideStrip()

    /// The narrowest margin that counts as a strip, beyond the margin on the other side.
    static let narrowest: CGFloat = 40
    /// How far down the screen the clock and signal marks reach. Nothing in the system says, so
    /// this is measured: on the inner screen of an iPhone Duo they end about 110 points down.
    static let marks: CGFloat = 118

    init() {}

    /// - Parameters:
    ///   - size: The room inside the screen's margins.
    ///   - margins: The screen's margins (its safe area).
    init(size: CGSize, margins: EdgeInsets) {
        let extra = abs(margins.leading - margins.trailing)
        let wide = size.width + extra
        // Only a table with room to spare, and wider than it is tall: there the players at the
        // sides stand below the marks and the one at the top between them. A phone's outer
        // screen, or any screen held upright, is left as the system gives it.
        guard extra >= Self.narrowest, size.height >= 560, wide >= 700, size.height <= wide * 1.1 else { return }
        if margins.trailing > margins.leading { trailing = extra } else { leading = extra }
        // The table starts four points below the top margin.
        top = max(0, Self.marks - margins.top - 4)
    }
}

/// Left and right arrows move the raised tile along the hand. Mac only.
///
/// On iOS a view that takes key presses through focus makes the system bring up the on-screen
/// keyboard (it appeared whenever the menu was opened), so the table does not do it there. A
/// hardware keyboard on an iPad still has the letter shortcuts on the buttons.
private struct ArrowKeys: ViewModifier {
    var session: GameSession
    #if os(macOS)
    @FocusState private var focused: Bool
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .focusable()
            .focused($focused)
            .focusEffectDisabled()
            .onKeyPress(.leftArrow) { session.selectNeighbour(-1); return .handled }
            .onKeyPress(.rightArrow) { session.selectNeighbour(1); return .handled }
            .onAppear { focused = true }
        #else
        content
        #endif
    }
}

// MARK: - Wide layout

private struct WideTable: View {
    var session: GameSession
    var size: CGSize
    /// A column at the side of the screen that the table has been laid over.
    var strip = SideStrip.none

    var body: some View {
        // A table with room to spare (a Mac window or an iPad, never a phone): everything grows
        // with the window, the side players get a wider strip, and the wall can be drawn.
        let roomy = size.height >= 560 && size.width >= 700
        let scale = roomy ? min(max(min(size.width / 1000, size.height / 680), 1), 2.2) : 1
        // A roomy table that is taller than it is wide (an iPad held upright). The width limits
        // the middle of the table, which leaves height to spare: the players at the top and the
        // bottom get larger tiles, and their sets a row of their own.
        let upright = roomy && size.height > size.width * 1.1
        let lift = upright ? min(1.45, size.height / size.width) : 1
        // Tall enough for the players at the top and bottom to have their sets in a row of
        // their own, on the table side of their tiles. Everything but a short Mac window.
        let stacked = roomy && size.height >= 700
        // The player at the top has two rows a little sooner than the one at the bottom, whose
        // tiles are larger: a short iPad or Mac window, and the inner screen of a folding phone.
        // The name then keeps its place and the sets have a row of their own.
        let tiered = roomy && size.height >= 600
        // A wide table (an iPad or a Mac window on its side): the wall is a rectangle, wider
        // than it is tall, and the height that saves goes to the player at the top.
        let spacious = stacked && !upright
        // The side players' concealed tiles stand on end and take very little width, so most of
        // the strip is for their sets, and the rest of the width goes to the middle.
        let side = roomy ? min(max(size.width * 0.17, 130), 230 * scale) : min(max(size.width * 0.11, 84), 150)
        // Room for a full hand in one row: fourteen tiles, or seventeen in the sixteen-tile game.
        let handWidth = min(66 * (1 + (scale - 1) * 0.7), (size.width - 28) / (CGFloat(session.rules.handSize) + 2.2))
        let middle = size.width - 16 - 2 * (side + 6)
        VStack(spacing: upright ? 8 : 4) {
            if upright {
                // The player opposite has the whole width, above the two at the sides.
                TopOpponent(session: session, seat: 2, width: size.width - 16, scale: scale * 1.1 * lift, stacked: true)
            }
            HStack(alignment: .top, spacing: 6) {
                // Both side players start below the clock when it is on one side, to match.
                SideOpponent(session: session, seat: 3, width: side, scale: scale, beside: roomy, lift: upright ? 1.15 : 1,
                             top: strip.top)
                VStack(spacing: 4) {
                    if !upright {
                        TopOpponent(session: session, seat: 2, width: middle, scale: roomy ? scale * 1.1 : 1, stacked: tiered,
                                    spacious: spacious)
                    }
                    TableCenter(session: session, roomy: roomy, scale: scale)
                }
                SideOpponent(session: session, seat: 1, width: side, scale: scale, beside: roomy, lift: upright ? 1.15 : 1,
                             top: strip.top)
            }
            .frame(maxHeight: .infinity)
            HumanArea(session: session, tileWidth: handWidth, rows: 1, tableWidth: size.width, setsAbove: stacked,
                      setSize: upright ? 0.85 : 0.64)
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }
}

/// The middle of the table: the discards, with the wall around them where there is room.
private struct TableCenter: View {
    @Environment(\.look) private var look
    var session: GameSession
    var roomy: Bool
    var scale: CGFloat

    var body: some View {
        GeometryReader { geo in
            // The wall stands round the discards wherever its tiles can be a sensible size. On a
            // wide table it is a rectangle, with longer walls at the top and bottom.
            let fit = roomy ? WallRing.fit(total: session.game.tileCount, in: geo.size,
                                           maxTile: WallRing.largestTile(in: geo.size, scale: scale)) : nil
            ZStack {
                if let fit {
                    let ring = WallRing.bounds(fit, in: geo.size)
                    let inset = WallRing.inset(tile: fit.tile)
                    WallRing(session: session, size: ring, fit: fit)
                    discards(CGSize(width: ring.width - 2 * inset, height: ring.height - 2 * inset))
                } else {
                    discards(geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .discardDropZone()
        }
    }

    @ViewBuilder private func discards(_ size: CGSize) -> some View {
        Group {
            switch look.discards {
            case .byPlayer:
                if size.height > size.width * 1.1 { upright(size) } else { level(size) }
            case .tidy, .pile:
                shared(size)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// One area for everybody's discards, under the wall counter.
    private func shared(_ size: CGSize) -> some View {
        let counter: CGFloat = (30 * min(scale, 1.4)).rounded()
        let room = CGSize(width: max(40, size.width - 24), height: max(40, size.height - counter - 16))
        return VStack(spacing: 4) {
            Compass(session: session, size: 40 * min(scale, 1.35))
                .frame(height: counter)
            if look.discards == .tidy {
                TidyDiscards(session: session, size: room, maxTile: 56 * scale)
            } else {
                DiscardPile(session: session, size: room, maxTile: 56 * scale)
            }
        }
    }

    /// A table that is wider than it is tall: side discards flank the top and bottom ones.
    private func level(_ size: CGSize) -> some View {
        // On a short, wide table (a phone on its side) use longer, shallower discard rows.
        let short = size.width > size.height * 2.3
        let across = short ? 12 : 9, acrossRows = short ? 2 : 3
        let down = short ? 5 : 4, downRows = short ? 5 : 7
        let unitsWide = CGFloat(across + 2 * down) + 1.6
        let unitsHigh = max(CGFloat(downRows), CGFloat(acrossRows) * 2 + 1.25) * 1.42 + 0.4
        let d = max(12, min(size.width / unitsWide, size.height / unitsHigh, 52 * scale)).rounded(.down)
        let h = TileView.height(for: d)
        return HStack(alignment: .center, spacing: d * 0.5) {
            DiscardZone(session: session, seat: 3, columns: down, rows: downRows, width: d)
            VStack(spacing: d * 0.2) {
                DiscardZone(session: session, seat: 2, columns: across, rows: acrossRows, width: d)
                HStack(spacing: d * 0.5) {
                    Compass(session: session, size: h * 1.15)
                        .fixedSize()
                    DoraStrip(session: session, tile: (h * 0.62).rounded())
                        .fixedSize()
                }
                .frame(height: h * 1.25)
                DiscardZone(session: session, seat: 0, columns: across, rows: acrossRows, width: d)
            }
            DiscardZone(session: session, seat: 1, columns: down, rows: downRows, width: d)
        }
    }

    /// A table that is taller than it is wide (an iPad held upright): the four discard areas
    /// form a cross around the wall counter, which lets the tiles be much larger.
    private func upright(_ size: CGSize) -> some View {
        let across = 9, acrossRows = 3, down = 5, downRows = 5
        let middle: CGFloat = 3.4
        let unitsWide = CGFloat(2 * down) + middle + 0.8
        let unitsHigh = CGFloat(2 * acrossRows + downRows) * 1.42 + 1.2
        let d = max(12, min(size.width / unitsWide, size.height / unitsHigh, 56 * scale)).rounded(.down)
        return VStack(spacing: d * 0.45) {
            DiscardZone(session: session, seat: 2, columns: across, rows: acrossRows, width: d)
            HStack(alignment: .center, spacing: d * 0.3) {
                DiscardZone(session: session, seat: 3, columns: down, rows: downRows, width: d)
                VStack(spacing: d * 0.2) {
                    Compass(session: session, size: d * 1.7)
                    DoraStrip(session: session, tile: (d * 0.8).rounded())
                }
                .frame(width: d * middle)
                DiscardZone(session: session, seat: 1, columns: down, rows: downRows, width: d)
            }
            DiscardZone(session: session, seat: 0, columns: across, rows: acrossRows, width: d)
        }
    }
}

private struct TopOpponent: View {
    var session: GameSession
    var seat: Seat
    /// The room there is across the table.
    var width: CGFloat
    var scale: CGFloat
    /// Put the exposed sets in a row of their own under the concealed tiles, on the side
    /// towards the middle of the table. Used where there is height to spare.
    var stacked = false
    /// With `stacked`, on a table that has height to give: larger sets, and air between the
    /// concealed tiles, the sets and the wall.
    var spacious = false

    var body: some View {
        let p = session.game.players[seat]
        let reveal = session.game.phase == .finished && session.game.result?.winner == seat
        // What everything would need at normal size, so the tiles can shrink to fit a busy row.
        let exposed = p.melds.reduce(0) { $0 + $1.tiles.count } + p.flowers.count
        let groups = CGFloat(p.melds.count + (p.flowers.isEmpty ? 0 : 1))
        let rack = CGFloat(p.hand.count) * (reveal ? 28 : 22) + 20
        let sets = CGFloat(exposed) * 27 + groups * 9
        let badge = 110 * min(scale, 1.5)
        if stacked {
            // Two rows. The concealed tiles are centred, in a space as wide as a full hand so
            // that they stay put as the hand shrinks; the name stands to the left of that space,
            // and the same room is left on the right so the centre does not shift.
            let full = CGFloat(session.rules.handSize + 1)
            let each: CGFloat = 28
            let name: CGFloat = 132
            let between = width - 2 * (name + 12)
            let k = max(0.5, min(scale, between / (full * each)))
            // The sets are centred under the concealed tiles, clear of the name, which stands
            // beside both rows. When there are too many for that at a size that can be read,
            // they start from where the concealed tiles do and run on to the right, into the
            // room that is otherwise left empty to balance the name.
            let largest = spacious ? scale * 1.3 : scale
            let centred = between / max(sets, 1)
            let runOn = centred < min(largest, 1.25)
            let m = max(0.5, min(largest, runOn ? (between + name) / max(sets, 1) : centred))
            let rackWidth = full * ((each - 2) * k + 2)
            VStack(spacing: spacious ? 10 : 5) {
                HStack(spacing: 2) {
                    ForEach(p.hand) { tile in
                        if reveal { Piece(tile: tile, width: (each - 2) * k) } else { StandingPiece(tile: tile, length: (each - 2) * k) }
                    }
                }
                // The row keeps its height when empty, so the table does not jump at the first call.
                MeldRow(player: p, width: 26 * m)
                    .fixedSize()
                    .frame(width: rackWidth, height: TileView.height(for: 26 * largest), alignment: runOn ? .leading : .center)
            }
            .frame(width: rackWidth)
            .overlay(alignment: .leading) {
                // Beside the two rows, which together are about as tall as it is. The same size
                // as the player's own name at the bottom: the tiles are what grow here.
                PlayerBadge(session: session, seat: seat, scale: 1.2)
                    .fixedSize()
                    .alignmentGuide(.leading) { $0[.trailing] + 12 }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, spacious ? 6 : 0)
            .padding(.bottom, spacious ? 8 : 0)
        } else {
            let k = max(0.5, min(scale, (width - badge) / max(rack + sets, 1)))
            HStack(spacing: 10) {
                PlayerBadge(session: session, seat: seat, scale: scale)
                HStack(spacing: 2) {
                    ForEach(p.hand) { tile in
                        if reveal { Piece(tile: tile, width: 26 * k) } else { StandingPiece(tile: tile, length: 20 * k) }
                    }
                }
                MeldRow(player: p, width: 26 * k)
            }
            .frame(maxWidth: .infinity)
            .frame(height: max(40, TileView.height(for: 26 * scale) + 4))
        }
    }
}

/// An opponent at the side of the table. Their concealed tiles stand in a column, seen from
/// above, as the player opposite's stand in a row.
private struct SideOpponent: View {
    @Environment(\.look) private var look
    var session: GameSession
    var seat: Seat
    var width: CGFloat
    var scale: CGFloat
    /// Stand the concealed tiles along the outer edge, with the exposed sets beside them on the
    /// side towards the middle of the table. Without it (a phone on its side, where the strip
    /// is very narrow) the sets go underneath the concealed tiles instead.
    var beside = true
    /// Enlarges the concealed tiles where the strip is tall (an iPad held upright).
    var lift: CGFloat = 1
    /// Height to leave empty above the name, where the screen shows the clock in that corner.
    var top: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            if beside {
                edged(max(120, geo.size.height - top))
                    .frame(height: geo.size.height, alignment: .bottom)
            } else {
                narrow(geo.size.height)
            }
        }
        .frame(width: width)
    }

    /// The concealed tiles in a column at the edge of the screen, the exposed sets beside them
    /// on the table side, and the name above the column.
    ///
    /// The name and the column each have a fixed place: the column is centred in a space as
    /// tall as a full hand, and the name sits a set distance above that space, at the edge.
    /// Neither moves as the player calls tiles and the column gets shorter.
    private func edged(_ height: CGFloat) -> some View {
        let p = session.game.players[seat]
        let reveal = session.game.phase == .finished && session.game.result?.winner == seat
        let badge = 46 * min(max(scale, 1), 1.5)
        let gap: CGFloat = lift > 1 ? 40 : 24
        let count = session.rules.handSize + 1
        let rackTile = Self.fit(count: count, into: height - badge - gap, limit: 24 * scale * lift)
        let rackDepth = TileEdge.depth(for: rackTile)
        let full = CGFloat(count) * (rackTile + 1.5)
        let room = reveal ? width : width - rackDepth - 8
        // Four tiles across a wide strip. In a narrower one, three across at a size that can be
        // read: a kong then shrinks to fit, and the flowers wrap sooner.
        let wanted = min(max(room / 4.2, min(room / 3.15, 38)), 64)
        // Many sets and flowers shrink a little rather than run past the column's space.
        let needed = Self.exposedHeight(p, tile: wanted, columns: Self.flowerColumns(room: room, tile: wanted, sets: p.melds.count))
        let tile = needed > full ? max(16, wanted * full / needed) : wanted
        return VStack(alignment: seat == 3 ? .leading : .trailing, spacing: gap) {
            PlayerBadge(session: session, seat: seat, scale: scale)
            HStack(alignment: .center, spacing: 8) {
                if seat == 3 && !reveal { concealed(p, tile: rackTile) }
                VStack(spacing: 6) {
                    if reveal { WrappedTiles(tiles: p.hand, columns: 5, width: min(tile, (width - 8) / 5.2)) }
                    exposed(p, tile: tile, room: room)
                }
                // The sets stand against the concealed tiles, not adrift in the strip.
                .frame(width: room, alignment: reveal ? .center : seat == 3 ? .leading : .trailing)
                if seat == 1 && !reveal { concealed(p, tile: rackTile) }
            }
            .frame(height: full)
        }
        .frame(width: width, height: height, alignment: .center)
    }

    /// A very narrow strip (a phone on its side): the name, the concealed tiles, and the sets
    /// underneath them.
    ///
    /// The name sits just above the tiles, part of the way down the side, not up in the corner
    /// beside the name of the player at the top. Its place is the one that centres a full
    /// concealed hand under it, and it stays there as tiles are called; it moves up only when
    /// the sets underneath need the room.
    private func narrow(_ height: CGFloat) -> some View {
        let p = session.game.players[seat]
        let reveal = session.game.phase == .finished && session.game.result?.winner == seat
        let badge = 46 * min(max(scale, 1), 1.5)
        let limit = 22 * scale
        let tile = max(14, (width - 8) / 4.4)
        let wrapped = ((width - 8) / 7 - 1).rounded(.down)
        // The concealed tiles share the height with whatever is exposed.
        let below = Self.exposedHeight(p, tile: tile) + 8
        let fitted = Self.fit(count: p.hand.count, into: height - badge - below, limit: limit)
        // What a full hand with nothing exposed takes: a column, or rows where a column would be
        // too tall. Whichever it is at the deal it stays for the hand, so that the tiles do not
        // change from rows to a column, and the name jump, when the player calls.
        let count = session.rules.handSize + 1
        let whole = Self.fit(count: count, into: height - badge, limit: limit)
        let column = whole >= 12
        let resting = column ? CGFloat(count) * (whole + 1.5)
            : CGFloat((count + 6) / 7) * (TileEdge.depth(for: wrapped) + 1)
        let top = max(0, (height - badge - 6 - resting) / 2)
        return VStack(spacing: 6) {
            // Takes what is left over, up to the name's resting place.
            Color.clear.frame(minHeight: 0, maxHeight: top)
            PlayerBadge(session: session, seat: seat, scale: scale)
            if reveal {
                WrappedTiles(tiles: p.hand, columns: 4, width: tile)
            } else if column && fitted >= 12 {
                concealed(p, tile: fitted)
            } else {
                // Too little height for a column: rows of standing tiles.
                WrappedTiles(tiles: p.hand, columns: 7, width: wrapped, faceUp: false)
            }
            exposed(p, tile: tile, room: width)
            Spacer(minLength: 0).layoutPriority(-1)
        }
        .frame(width: width, height: height, alignment: .top)
    }

    /// The width of a tile such that `count` of them, in a column, fit a height.
    static func fit(count: Int, into height: CGFloat, limit: CGFloat) -> CGFloat {
        let each = (height - 6) / CGFloat(max(count, 1)) - 1.5
        return (min(limit, max(7, each)) * 2).rounded(.down) / 2
    }

    /// How many flowers fit across the room beside the column.
    static func flowerColumns(room: CGFloat, tile: CGFloat, sets: Int) -> Int {
        min(4, max(2, Int(room / (tile * (sets > 2 ? 0.8 : 1) + 1))))
    }

    /// How much height the exposed sets and flowers take.
    static func exposedHeight(_ p: PlayerState, tile: CGFloat, columns: Int = 4) -> CGFloat {
        let gap = max(3, tile * 0.1)
        let flowerRows = CGFloat((p.flowers.count + columns - 1) / columns)
        let flowerTile = tile * (p.melds.count > 2 ? 0.8 : 1)
        return CGFloat(p.melds.count) * (TileView.height(for: tile) + gap) + flowerRows * (TileView.height(for: flowerTile) + 1)
    }

    /// The concealed tiles: standing in a column, their backs towards the middle of the table.
    private func concealed(_ p: PlayerState, tile w: CGFloat) -> some View {
        VStack(spacing: 1.5) {
            ForEach(p.hand) { StandingPiece(tile: $0, length: w, back: seat == 3 ? .trailing : .leading) }
        }
        .frame(width: TileEdge.depth(for: w))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.hand.count) concealed tiles")
    }

    /// Exposed sets and flowers, one set to a row.
    private func exposed(_ p: PlayerState, tile: CGFloat, room: CGFloat) -> some View {
        VStack(spacing: max(3, tile * 0.1)) {
            ForEach(p.melds) { meld in
                HStack(spacing: 1) {
                    ForEach(Array(meld.tiles.enumerated()), id: \.element.id) { i, t in
                        Piece(tile: t, faceUp: !(meld.concealed && (i == 0 || i == meld.tiles.count - 1)),
                              width: min(tile, (room - 6) / CGFloat(meld.tiles.count) - 1))
                    }
                }
            }
            if !p.flowers.isEmpty {
                WrappedTiles(tiles: p.flowers, columns: Self.flowerColumns(room: room, tile: tile, sets: p.melds.count),
                             width: tile * (p.melds.count > 2 ? 0.8 : 1))
            }
        }
    }
}

struct WrappedTiles: View {
    var tiles: [Tile]
    var columns: Int
    var width: CGFloat
    var faceUp = true

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(0..<max(1, (tiles.count + columns - 1) / columns), id: \.self) { row in
                HStack(spacing: 1) {
                    ForEach(tiles.dropFirst(row * columns).prefix(columns)) { tile in
                        if faceUp { Piece(tile: tile, width: width) } else { StandingPiece(tile: tile, length: width) }
                    }
                }
            }
        }
    }
}

// MARK: - Tall layout

private struct TallTable: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize

    var body: some View {
        // Two rows: seven tiles each, or nine in the sixteen-tile game.
        let perRow = CGFloat((session.rules.handSize + 2) / 2)
        let handWidth = min(58, (size.width - 20) / (perRow + 0.35))
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                ForEach([3, 2, 1], id: \.self) { CompactOpponent(session: session, seat: $0) }
            }
            GeometryReader { geo in
                Group {
                    if look.discards == .byPlayer {
                        let d = max(12, min((geo.size.width - 12) / 12.3, (geo.size.height - 60) / 11.4)).rounded(.down)
                        VStack(spacing: 6) {
                            HStack(alignment: .top, spacing: 10) {
                                zone(3, d)
                                zone(2, d)
                            }
                            HStack(spacing: 8) {
                                WallStrip(session: session)
                                DoraStrip(session: session, tile: 20)
                            }
                            HStack(alignment: .top, spacing: 10) {
                                zone(0, d)
                                zone(1, d)
                            }
                        }
                    } else {
                        let room = CGSize(width: max(40, geo.size.width - 12), height: max(40, geo.size.height - 44))
                        VStack(spacing: 6) {
                            WallStrip(session: session)
                            if look.discards == .tidy {
                                TidyDiscards(session: session, size: room)
                            } else {
                                DiscardPile(session: session, size: room)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .discardDropZone()
            }
            HumanArea(session: session, tileWidth: handWidth, rows: 2, tableWidth: size.width)
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }

    func zone(_ seat: Seat, _ d: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(seat == 0 ? "Your discards" : session.name(seat))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(look.theme.secondaryText.color)
            DiscardZone(session: session, seat: seat, columns: 6, rows: 4, width: d)
        }
    }
}

private struct WallStrip: View {
    @Environment(\.look) private var look
    var session: GameSession

    var body: some View {
        let game = session.game
        HStack(spacing: 8) {
            Text(session.isAmerican || session.rules == .sichuan ? "\(session.roundLabel) of \(session.config.hands)"
                 : "\(session.roundLabel) · hand \(session.match.handNumber) of \(session.config.hands)")
            Text("·")
            Text("\(game.tilesToDraw) tiles left").monospacedDigit()
            JokerMark(session: session, tile: 15)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(look.theme.text.color)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .panel(radius: 10)
    }
}

private struct CompactOpponent: View {
    @Environment(\.look) private var look
    var session: GameSession
    var seat: Seat

    var body: some View {
        let p = session.game.players[seat]
        let reveal = session.game.phase == .finished && session.game.result?.winner == seat
        VStack(alignment: .leading, spacing: 3) {
            PlayerBadge(session: session, seat: seat, compact: true)
            if reveal {
                WrappedTiles(tiles: p.hand, columns: 7, width: 15)
            } else {
                HStack(spacing: 1) {
                    // Three players share the width of a phone, so these are very small.
                    ForEach(p.hand) { StandingPiece(tile: $0, length: p.hand.count > 14 ? 6 : 7, thickness: 9) }
                }
            }
            ForEach(p.melds) { meld in
                HStack(spacing: 1) {
                    ForEach(Array(meld.tiles.enumerated()), id: \.element.id) { i, tile in
                        // As large as a kong allows in a third of the narrowest phone.
                        Piece(tile: tile, faceUp: !(meld.concealed && (i == 0 || i == meld.tiles.count - 1)), width: 22)
                    }
                }
            }
            if !p.flowers.isEmpty { WrappedTiles(tiles: p.flowers, columns: 6, width: 17) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - The human's side of the table

private struct HumanArea: View {
    @Environment(\.look) private var look
    var session: GameSession
    var tileWidth: CGFloat
    var rows: Int
    var tableWidth: CGFloat
    /// Give the player's own sets and flowers a row to themselves above the buttons, at a
    /// larger size. Used where there is height to spare (an iPad held upright).
    var setsAbove = false
    /// The size of those sets, as a fraction of a hand tile.
    var setSize: CGFloat = 0.85

    var body: some View {
        let p = session.game.players[session.seat]
        VStack(spacing: 5) {
            if rows == 1 && setsAbove && !(p.melds.isEmpty && p.flowers.isEmpty) {
                // As large as the hand's tiles allow, shrinking only when there are many of them.
                let count = CGFloat(p.melds.reduce(0) { $0 + $1.tiles.count } + p.flowers.count)
                let groups = CGFloat(p.melds.count + (p.flowers.isEmpty ? 0 : 1))
                MeldRow(player: p, width: min(tileWidth * setSize, (tableWidth - 32) / (count * 1.03 + groups * 0.35)))
                    .frame(maxWidth: .infinity)
            }
            HelperStrip(session: session)
            if rows == 1 {
                if setsAbove || (p.melds.isEmpty && p.flowers.isEmpty) {
                    controls(p, sets: nil)
                } else {
                    // The sets share the row with the buttons, and it is the sets that give way:
                    // they are drawn smaller until the buttons and the prompt have the room they
                    // need, and as a last resort they scroll.
                    ViewThatFits(in: .horizontal) {
                        ForEach(Self.setSizes, id: \.self) { controls(p, sets: tileWidth * $0) }
                        controls(p, sets: tileWidth * (Self.setSizes.last ?? 0.3), scrolling: true)
                    }
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    TableMenu(session: session)
                    PlayerBadge(session: session, seat: session.seat, compact: true)
                    ScrollView(.horizontal, showsIndicators: false) { MeldRow(player: p, width: 22) }
                }
                ActionBar(session: session, compact: true, sort: .icon)
            }
            HandView(session: session, tileWidth: tileWidth, rows: rows)
        }
    }

    /// The sizes tried for sets that share the row with the buttons, as fractions of a hand
    /// tile, largest first.
    static let setSizes: [CGFloat] = [0.6, 0.52, 0.45, 0.38, 0.32]

    /// The row of controls on a wide table: the menu, the player's name, their sets where they
    /// are not in a row of their own, and the buttons, which keep their full width.
    private func controls(_ p: PlayerState, sets: CGFloat?, scrolling: Bool = false) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            TableMenu(session: session)
            PlayerBadge(session: session, seat: session.seat, scale: setsAbove ? 1.2 : 1)
                .fixedSize()
            if let sets {
                if scrolling {
                    ScrollView(.horizontal, showsIndicators: false) { MeldRow(player: p, width: sets) }
                } else {
                    MeldRow(player: p, width: sets)
                }
            }
            Spacer(minLength: 4)
            ActionBar(session: session, compact: false, sort: tableWidth >= 900 ? .labelled : .icon)
        }
    }
}

/// The human's concealed tiles. Tap to select, tap again (or drag up) to discard, drag to
/// rearrange: along the row, or from one row to the other where there are two.
struct HandView: View {
    var session: GameSession
    var tileWidth: CGFloat
    var rows: Int
    @Environment(TableDrag.self) private var table

    var body: some View {
        let tiles = session.handTiles
        let drawn = session.drawnTileID
        let perRow = rows == 1 ? max(tiles.count, 1) : (session.rules.handSize + 2) / 2
        let places = Dictionary(uniqueKeysWithValues: tiles.enumerated().map { ($1.id, $0) })
        VStack(spacing: 4) {
            ForEach(0..<max(1, (tiles.count + perRow - 1) / perRow), id: \.self) { row in
                HStack(spacing: 1.5) {
                    ForEach(tiles.dropFirst(row * perRow).prefix(perRow)) { tile in
                        HandTile(session: session, tile: tile, width: tileWidth,
                                 index: places[tile.id] ?? 0, count: tiles.count, perRow: perRow, rows: rows,
                                 drawn: rows == 1 ? drawn.flatMap { places[$0] } : nil)
                            .padding(.leading, tile.id == drawn && rows == 1 ? tileWidth * 0.3 : 0)
                    }
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(TableDrag.space)) } action: { table.handFrame = $0 }
        .frame(minHeight: TileView.height(for: tileWidth) * CGFloat(rows == 1 ? 1 : 2) + (rows == 1 ? 0 : 4), alignment: .bottom)
        .padding(.top, tileWidth * 0.3)
    }
}

private struct HandTile: View {
    @Environment(\.look) private var look
    var session: GameSession
    var tile: Tile
    var width: CGFloat
    /// Where the tile is in the hand, and how the hand is laid out.
    var index: Int
    var count: Int
    var perRow: Int
    var rows: Int
    /// Where the tile just drawn is, if it is set apart from the rest.
    var drawn: Int?
    @Environment(TableDrag.self) private var table
    @State private var drag: CGSize = .zero
    @State private var hovering = false
    /// True while this tile is being dragged. It falls back by itself however the drag ends.
    @GestureState private var held = false
    /// How faint a tile is drawn when the hand being aimed for has no use for it.
    static let faded = 0.42

    var body: some View {
        let selected = session.selection.contains(tile.id)
        let hinted = session.hintTileIDs.contains(tile.id)
        let lift: CGFloat = selected ? -width * 0.28 : (hovering ? -width * 0.08 : 0)
        let hand = HandDrop.Hand(index: index, count: count, perRow: perRow, rows: rows, tile: width,
                                 rowPitch: TileView.height(for: width) + 4, frame: table.handFrame, drawn: drawn)
        // While another tile is carried along the hand, this one stands aside to show where it would go.
        let aside = table.carried.map { HandDrop.aside(from: $0.from, to: $0.to, hand: hand) } ?? CGSize.zero
        let settle = HandDrop.settle(tile.id)
        // Aiming for a hand: the tiles it has no use for are faded, and the tiles keep its order.
        let aiming = session.aimed != nil
        let spare = session.isSpare(tile.id)
        Piece(tile: tile, width: width)
            .opacity(spare ? Self.faded : 1)
            .overlay {
                if hinted {
                    RoundedRectangle(cornerRadius: width * 0.16)
                        .strokeBorder(look.theme.accent.color, lineWidth: 3)
                }
            }
            .overlay(alignment: .topTrailing) {
                // Filipino: a copy of the tile turned up after the deal is a joker. Indian: every
                // flower and season is one.
                if session.game.isWild(tile) && !tile.face.isJoker {
                    Image(systemName: "star.circle.fill")
                        .font(.system(size: max(11, width * 0.34)))
                        .foregroundStyle(look.theme.onAccent.color, look.theme.accent.color)
                        .padding(width * 0.04)
                }
            }
            .shadow(color: .black.opacity(selected ? 0.35 : 0.18), radius: selected ? 5 : 1.5, y: selected ? 4 : 1)
            // Roughly in line, as a person sets tiles down.
            .rotationEffect(.degrees(settle.angle))
            .offset(x: drag.width + aside.width + settle.x * width, y: lift + drag.height + aside.height + settle.y * width)
            .zIndex(drag == .zero ? 0 : 10)
            .onHover { hovering = $0 }
            .onTapGesture { session.tap(tile.id) }
            // Recognised alongside the single tap rather than instead of it, so raising a tile
            // never has to wait to find out whether a second tap is coming.
            .simultaneousGesture(TapGesture(count: 2).onEnded { session.doubleTap(tile.id) })
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .named(TableDrag.space))
                    .updating($held) { _, held, _ in held = true }
                    .onChanged { value in
                        drag = value.translation
                        let over = table.pileFrame.contains(value.location)
                        if session.mode == .discard {
                            table.active = true
                            table.overPile = over
                        }
                        // Over the discards there is nowhere in the hand it is going. Nor is there
                        // while the tiles are kept in the order of the hand being aimed for.
                        table.carry(tile.id, from: index, to: over || aiming ? index : HandDrop.place(translation: value.translation, location: value.location, hand: hand))
                    }
                    .onEnded { value in
                        let drop = HandDrop.decide(translation: value.translation, location: value.location,
                                                   predicted: value.predictedEndLocation, pile: table.pileFrame,
                                                   hand: hand, canDiscard: session.mode == .discard)
                        // The tiles that stood aside are already where the move leaves them. Closing
                        // the gap and re-ordering the hand in one animation keeps them still.
                        withAnimation(HandDrop.slide) {
                            drag = .zero
                            table.end()
                            if case .move(let by) = drop, !aiming { session.move(tile.id, by: by, animated: false) }
                        }
                        if drop == .discard { session.discard(tile.id) }
                    }
            )
            .animation(HandDrop.slide, value: aside)
            .onChange(of: held) { _, now in
                // A drag the system takes over is never ended, only dropped. Put the tile and
                // the gap back, or the hand would stay parted.
                if !now, drag != .zero || table.carried?.id == tile.id {
                    withAnimation(HandDrop.slide) {
                        drag = .zero
                        table.end()
                    }
                }
            }
            .animation(.snappy(duration: 0.18), value: selected)
            .animation(.snappy(duration: 0.18), value: hovering)
            .animation(.easeInOut(duration: 0.25), value: spare)
            // One element a tile, whatever is drawn over it: the star on a joker would
            // otherwise be read, and counted, as a thing of its own.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((tile.isRed ? "Red " : "") + tile.face.name(american: look.american))
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityIdentifier("hand-tile")
            .accessibilityValue([session.game.isWild(tile) && !tile.face.isJoker ? "joker" : nil,
                                 spare ? "not needed for the hand you are aiming for" : nil].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint(session.mode == .discard ? "Raises or lowers the tile. Use the Discard button to throw a raised tile." : "")
    }
}

/// "Closest hands" hints: card lines for American play, scoring patterns for Chinese.
private struct HelperStrip: View {
    @Environment(\.look) private var look
    var session: GameSession
    /// A hand in the strip that can be opened: a named one, or a line of the American card.
    enum Entry: Equatable {
        case plan(String)
        case card(Int)

        /// The same hand as something to aim for.
        var aim: Aim {
            switch self {
            case .plan(let name): .named(name)
            case .card(let id): .card(id)
            }
        }

        init(_ aim: Aim) {
            switch aim {
            case .named(let name): self = .plan(name)
            case .card(let id): self = .card(id)
            }
        }
    }
    /// The hand being shown laid out with the player's tiles.
    @State private var shown: Entry?
    @Environment(\.horizontalSizeClass) private var widthClass

    var body: some View {
        if !session.progress.isEmpty || !session.plans.isEmpty || session.handValue != nil || session.furiten {
            // Scrolls only when there is too much to show at once.
            ViewThatFits(in: .horizontal) {
                chips.frame(maxWidth: .infinity, alignment: .leading)
                ScrollView(.horizontal, showsIndicators: false) { chips }
            }
            .frame(height: Self.height)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Closest hands")
            .task {
                // A demo can ask for a hand to be opened: once any autoplay has paused.
                guard let name = session.demoHand else { return }
                while session.autoplay || session.plans.isEmpty {
                    try? await Task.sleep(for: .seconds(0.3))
                    if Task.isCancelled { return }
                }
                try? await Task.sleep(for: .seconds(0.6))
                session.demoHand = nil
                if session.plans.contains(where: { $0.name == name }) {
                    shown = .plan(name)
                } else {
                    shown = session.plans.first.map { .plan($0.name) } ?? session.progress.first.map { .card($0.hand.id) }
                }
            }
        }
    }

    /// The panel opens above the strip, over the table, leaving the player's tiles in view. The
    /// Mac names the side of the strip the panel sits on; iOS names the side the arrow points to.
    #if os(macOS)
    private static let arrowEdge = Edge.top
    #else
    private static let arrowEdge = Edge.bottom
    #endif

    /// Whether this hand's panel is open: each chip carries its own, so the panel points at the
    /// chip that was pressed.
    private func showing(_ entry: Entry) -> Binding<Bool> {
        Binding(get: { shown == entry }, set: { if !$0, shown == entry { shown = nil } })
    }

    private func panel(_ entry: Entry) -> some View {
        // Worked out afresh each time, so it follows the hand as tiles come and go.
        ViewThatFits(in: .vertical) {
            sheetHand(entry)
            ScrollView { sheetHand(entry) }
        }
        // The strip keeps its chips to one line; the panel's text wraps.
        .lineLimit(nil)
        .presentationCompactAdaptation(.popover)
        // A plain background: the table showing through makes the faint tiles and the orange
        // hard to read.
        .presentationBackground(.background)
    }

    private func sheetHand(_ entry: Entry) -> some View {
        // Larger where there is a large screen to read it on.
        #if os(macOS)
        let tile: CGFloat = 30
        #else
        let tile: CGFloat = widthClass == .regular ? 31 : 24
        #endif
        let name: String, layout: HandLayout?
        switch entry {
        case .plan(let plan):
            name = plan
            layout = session.game.handLayout(named: plan, for: session.seat)
        case .card(let id):
            name = session.game.card.hand(id).title
            layout = session.game.cardLayout(id, for: session.seat)
        }
        // Ticking the box aims for this hand, and so stops aiming for any other.
        let aiming = Binding(get: { session.aim == entry.aim }, set: { session.aim(for: $0 ? entry.aim : nil) })
        return SheetHandView(name: name, layout: layout, tile: tile, aiming: aiming) { shown = nil }
            .environment(\.look, look)
    }

    /// The strip is a little taller where it is pressed with a finger, and each chip takes
    /// presses over its whole height.
    #if os(macOS)
    private static let height: CGFloat = 22
    #else
    private static let height: CGFloat = 30
    #endif

    /// A chip that opens its hand laid out with the player's tiles.
    private func opening<Chip: View>(_ entry: Entry, @ViewBuilder chip: () -> Chip) -> some View {
        Button { shown = entry } label: { chip().frame(height: Self.height).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityHint("Shows this hand laid out with your tiles")
            .accessibilityIdentifier("sheet-hand-chip")
            .popover(isPresented: showing(entry), attachmentAnchor: .rect(.bounds), arrowEdge: Self.arrowEdge) { panel(entry) }
    }

    private var chevron: some View {
        Image(systemName: "chevron.up").font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.7))
    }

    /// The hand being aimed for: filled in, where the others are dark. It opens like the
    /// others, and its cross lets the hand go.
    private func aimChip(_ aimed: AimedHand) -> some View {
        // A line of the American card is written in its suits' colours, which need the dark
        // ground the other hands have: it is ringed in the accent colour instead of filled.
        let filled = aimed.layout.card == nil
        let ink = filled ? look.theme.onAccent.color : look.theme.accent.color
        let away = aimed.layout.away
        return HStack(spacing: 2) {
            opening(Entry(aimed.aim)) {
                HStack(spacing: 5) {
                    Image(systemName: "scope").font(.system(size: 10, weight: .bold))
                    if let card = aimed.layout.card {
                        CardPatternText(hand: card, size: 12, onDark: true)
                    } else {
                        Text(aimed.layout.name).font(.system(size: 11, weight: .bold))
                    }
                    Text(away == 0 ? "complete" : away == 1 ? "ready" : "\(away) away")
                        .font(.system(size: 11, weight: .semibold))
                        .opacity(0.8)
                }
                .foregroundStyle(ink)
                .padding(.leading, 8)
            }
            .accessibilityLabel("Aiming for \(aimed.layout.name), \(SheetHandView.distance(away))")
            Button { session.aim(for: nil) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(ink.opacity(0.75))
                    .frame(width: 22, height: Self.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop aiming for this hand")
            .accessibilityIdentifier("aim-clear")
        }
        .frame(height: Self.height - 6)
        .background(filled ? look.theme.accent.color : Color.black.opacity(0.45), in: Capsule())
        .overlay { if !filled { Capsule().strokeBorder(look.theme.accent.color, lineWidth: 1.5) } }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aim-chip")
    }

    private var chips: some View {
        HStack(spacing: 6) {
            if session.furiten {
                Text("Furiten: you can only win by drawing")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.55))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.black.opacity(0.45), in: Capsule())
                    .accessibilityIdentifier("furiten")
            }
            if let value = session.handValue { HandValueChip(value: value, needed: session.game.pointsToGoOut, rules: session.rules) }
            // The hand being aimed for comes first, and stays whether or not it is still among
            // the closest.
            if let aimed = session.aimed {
                aimChip(aimed)
                // "Wins on" already shows the tiles of a hand that is one away.
                if session.handValue == nil && !aimed.wanted.isEmpty { NeedsChip(wanted: aimed.wanted) }
            }
            ForEach(session.progress.filter { session.aim != .card($0.hand.id) }) { p in
                opening(.card(p.hand.id)) {
                    HStack(spacing: 6) {
                        CardPatternText(hand: p.hand, size: 12, onDark: true)
                        Text(p.distance == 0 ? "Mahjong" : "\(p.distance) away")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(look.theme.accent.color)
                        Text("\(p.hand.value) pts")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                        chevron
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.black.opacity(0.45), in: Capsule())
                }
            }
            ForEach(session.plans.filter { session.aim != .named($0.name) }) { p in
                // Every hand in the strip opens to show it laid out with your tiles.
                opening(.plan(p.name)) {
                    HStack(spacing: 5) {
                        Text(p.name).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                        Text(p.tilesAway <= 1 ? (p.tilesAway == 0 ? (session.completeButShort ? "complete, too few \(session.rules.unit)" : "complete") : "ready") : "\(p.tilesAway) away")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(look.theme.accent.color)
                        chevron
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.black.opacity(0.45), in: Capsule())
                }
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// The tiles the hand being aimed for still needs, each with how many of it are yet to be seen.
private struct NeedsChip: View {
    @Environment(\.look) private var look
    var wanted: [AimedHand.Wanted]
    /// More than this many are not all shown: the hand laid out shows the rest.
    private static let most = 7

    var body: some View {
        HStack(spacing: 6) {
            Text("Needs").foregroundStyle(.white)
            ForEach(wanted.prefix(Self.most)) { want in
                HStack(spacing: 2) {
                    TileView(face: want.face, width: 13, style: look.tiles)
                        .opacity(want.unseen == 0 ? 0.45 : 1)
                    Text(want.unseen == 0 ? "none left" : "\(want.unseen) left")
                        .foregroundStyle(want.unseen == 0 ? Color(red: 1, green: 0.62, blue: 0.55) : look.theme.accent.color)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(want.face.name(american: look.american)): \(want.unseen == 0 ? "none" : "\(want.unseen)") left")
            }
            if wanted.count > Self.most {
                Text("and \(wanted.count - Self.most) more").foregroundStyle(.white.opacity(0.7))
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Color.black.opacity(0.45), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aim-needs")
    }
}

/// What the hand is worth right now: its points if it is complete, or the tiles that would
/// complete it and what each would score.
private struct HandValueChip: View {
    @Environment(\.look) private var look
    var value: GameSession.HandValue
    /// What a hand needs to go out in this match.
    var needed: Int
    var rules: RuleSet
    /// Too few points to go out.
    private var short: Color { Color(red: 1, green: 0.62, blue: 0.55) }

    var body: some View {
        HStack(spacing: 6) {
            switch value {
            case .complete(let points, let exact):
                let enough = points >= needed
                if rules == .indian {
                    // Nothing to add up: the hand is complete, and that is all there is to say.
                    Text("Your hand").foregroundStyle(.white)
                    Text("complete").foregroundStyle(look.theme.accent.color)
                } else {
                    Text("Hand value").foregroundStyle(.white)
                    Text("\(exact ? "" : "at most ")\(rules.amount(points))" + (enough ? "" : " (\(needed) needed)"))
                        .foregroundStyle(enough ? look.theme.accent.color : short)
                }
            case .waiting(let waits, let afterDiscard):
                Text(afterDiscard ? "Discard it and win on" : "Wins on").foregroundStyle(.white)
                ForEach(waits) { wait in
                    HStack(spacing: 3) {
                        TileView(face: wait.face, width: 13, style: look.tiles)
                            .opacity(wait.unseen == 0 ? 0.45 : 1)
                        worth(wait)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(wait.face.name()): \(label(wait))")
                }
                // Where one way of winning is worth too little, say what it takes.
                if rules != .indian, waits.contains(where: { $0.unseen > 0 && min($0.onDiscard, $0.selfDrawn) < needed }) {
                    Text("\(needed) needed to go out").foregroundStyle(short)
                }
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Color.black.opacity(0.45), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hand-value")
    }

    /// "7 points, or 9 if you draw it": what the hand would be worth on claiming the tile from
    /// a discard, then on drawing it yourself. The unit is there because a bare number beside a
    /// tile reads as another tile.
    private func label(_ wait: HandWait) -> String {
        if wait.unseen == 0 { return "none left" }
        // Indian: every win counts the same, so say how many of the tile are still unseen.
        if rules == .indian { return "\(wait.unseen) left" }
        return wait.onDiscard == wait.selfDrawn ? rules.amount(wait.onDiscard)
            : "\(rules.amount(wait.onDiscard)), or \(wait.selfDrawn) if you draw it"
    }

    /// The same words, with each of the two values in red if it is too little to go out.
    private func worth(_ wait: HandWait) -> Text {
        let fine = look.theme.accent.color
        guard wait.unseen > 0, rules != .indian, wait.onDiscard != wait.selfDrawn else {
            return Text(label(wait)).foregroundStyle(max(wait.onDiscard, wait.selfDrawn) >= needed ? fine : short)
        }
        return Text(rules.amount(wait.onDiscard)).foregroundStyle(wait.onDiscard >= needed ? fine : short)
            + Text(", or ").foregroundStyle(.white)
            + Text("\(wait.selfDrawn) if you draw it").foregroundStyle(wait.selfDrawn >= needed ? fine : short)
    }
}

struct BannerView: View {
    @Environment(\.look) private var look
    var session: GameSession

    var body: some View {
        VStack {
            if let text = session.banner {
                Text(text)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(look.theme.onAccent.color)
                    .padding(.horizontal, 22).padding(.vertical, 10)
                    .background(look.theme.accent.color, in: Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                    .id(session.bannerTick)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: -40)
        .allowsHitTesting(false)
        .animation(.spring(duration: 0.3), value: session.bannerTick)
    }
}

/// The table's menu: rules, winning hands, the hands played so far and settings without leaving the game.
private struct TableMenu: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var app
    var session: GameSession

    var body: some View {
        @Bindable var settings = app.settings
        Menu {
            Button("Winning Hands", systemImage: "list.star") { app.sheet = .reference }
            Button("Tile Guide", systemImage: "character.book.closed") { app.sheet = .tiles }
            Button("How to Play", systemImage: "book") { app.sheet = .help }
            Button("Hands", systemImage: "list.number") { app.sheet = .hands }
            Button("Settings", systemImage: "gearshape") { app.sheet = .settings }
            Divider()
            Toggle("Numbers on Tiles", systemImage: "textformat.123", isOn: $settings.showIndices)
            Divider()
            Button("Leave Table", systemImage: "rectangle.portrait.and.arrow.right") { app.leaveTable() }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(look.theme.text.color)
                .frame(width: 36, height: 36)
                .background(look.theme.panel.color, in: Circle())
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Menu")
    }
}
