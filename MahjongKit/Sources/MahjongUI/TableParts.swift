import SwiftUI
import MahjongCore

/// Everything a table view needs to know to draw itself.
struct TableLook {
    var theme: TableTheme = .jade
    var tiles: TileStyle = .ivory
    var showIndex = false
    var american = false
    /// How the discards are laid out.
    var discards = DiscardStyle.tidy
    var namespace: Namespace.ID?
}

/// Where a tile being dragged from the hand can be dropped to discard it.
@MainActor @Observable
final class TableDrag {
    /// The name of the coordinate space that `pileFrame` and drag locations are measured in.
    nonisolated static let space = "table"

    /// The discard area, in the table's coordinate space.
    var pileFrame: CGRect = .zero
    /// The rows of the player's own tiles, in the same space.
    var handFrame: CGRect = .zero
    /// A tile that may be discarded is being dragged.
    var active = false
    /// ...and it is currently over the discard area.
    var overPile = false
    /// A tile being carried along the player's hand: where it came from and where it would be
    /// put if it were let go now. The tiles in between stand aside to show the place.
    struct Carried: Equatable {
        var id: Int
        var from: Int
        var to: Int
    }
    private(set) var carried: Carried?

    /// Notes where the carried tile would land. Set only when it changes, so the hand is not
    /// redrawn for every point the finger moves.
    func carry(_ id: Int, from: Int, to: Int) {
        let now = Carried(id: id, from: from, to: to)
        if carried != now { carried = now }
    }

    func end() {
        active = false
        overPile = false
        carried = nil
    }
}

/// What letting go of a tile dragged from the hand does.
enum HandDrop: Equatable {
    case discard
    /// Move the tile this many places along the hand.
    case move(by: Int)
    case nothing

    /// How tiles slide when one is carried along the hand: the same for standing aside and for
    /// the move itself, so that the two cancel out exactly when the tile is let go.
    static let slide = Animation.snappy(duration: 0.2)

    /// The tile that was dragged and the hand it is in.
    struct Hand {
        /// The tile's place in the hand, counting from 0.
        var index: Int
        var count: Int
        /// Tiles in a full row, and how many rows the hand is shown in (two on a phone held upright).
        var perRow: Int
        var rows: Int
        /// The width of a tile, and the distance from one row down to the next.
        var tile: CGFloat
        var rowPitch: CGFloat
        /// Where the rows of tiles are.
        var frame: CGRect
        /// The place of the tile just drawn, where the hand is one row: it is set a little
        /// apart from the tile before it, and takes that space with it wherever it goes.
        var drawn: Int? = nil

        /// The space left before the tile just drawn.
        var apart: CGFloat { tile * 0.3 }

        /// Where the tile in place `i` is along its row, given where the drawn tile is.
        func along(_ i: Int, drawn: Int?) -> CGFloat {
            let perRow = max(1, perRow), row = i / perRow
            let size = min(perRow, count - row * perRow)
            return (CGFloat(i % perRow) - CGFloat(size - 1) / 2) * (tile + 1.5) + (drawn.map { i >= $0 } == true ? apart : 0)
        }

        /// The place a tile ends up in when another is taken from `from` and put in at `to`.
        func after(_ i: Int, from: Int, to: Int) -> Int {
            if i == from { return to }
            if from < to, i > from, i <= to { return i - 1 }
            if to < from, i >= to, i < from { return i + 1 }
            return i
        }
    }

    /// - Parameters:
    ///   - location: where the finger was when it let go.
    ///   - predicted: where the drag would have come to rest had it carried on.
    ///   - pile: the discard area; empty if the table has not placed it.
    nonisolated static func decide(translation t: CGSize, location: CGPoint, predicted: CGPoint, pile: CGRect,
                                   hand: Hand, canDiscard: Bool) -> HandDrop {
        let perRow = max(1, hand.perRow)
        let row = hand.index / perRow
        let rowCount = max(1, (hand.count + perRow - 1) / perRow)
        let targetRow = hand.rows > 1 ? min(max(row + Int((t.height / hand.rowPitch).rounded()), 0), rowCount - 1) : row
        // Let go over another row of the hand: the tile is being put there, however fast it was
        // moving. Without this a tile carried from the lower row to the upper one was thrown,
        // because a drag that is still moving is headed for the discards beyond.
        let amongTiles = targetRow != row && hand.frame.insetBy(dx: -hand.tile, dy: 0).contains(location)
        // Dropped on the discards, or swiped firmly enough towards them to get there.
        let dropped = pile.contains(location)
        let upward = t.height < -hand.tile * 0.9 && abs(t.height) > abs(t.width)
        let swiped = upward && !amongTiles && (pile.isEmpty || pile.contains(predicted))
        if canDiscard && (dropped || swiped) { return .discard }
        if dropped { return .nothing }
        let to = place(translation: t, location: location, hand: hand)
        return to == hand.index ? .nothing : .move(by: to - hand.index)
    }

    /// The place in the hand the tile would be put if it were let go here and not thrown: its
    /// own place if it would stay where it is. The hand opens a gap at this place while the
    /// tile is carried, so what is shown is exactly what letting go does.
    nonisolated static func place(translation t: CGSize, location: CGPoint, hand: Hand) -> Int {
        let pitch = hand.tile + 1.5
        let perRow = max(1, hand.perRow)
        let row = hand.index / perRow
        let rowCount = max(1, (hand.count + perRow - 1) / perRow)
        func size(_ r: Int) -> Int { min(perRow, hand.count - r * perRow) }
        let targetRow = hand.rows > 1 ? min(max(row + Int((t.height / hand.rowPitch).rounded()), 0), rowCount - 1) : row
        if targetRow != row && hand.frame.insetBy(dx: -hand.tile, dy: 0).contains(location) {
            // Rows are centred, so a shorter row sits half a tile in from a longer one.
            let x = (CGFloat(hand.index % perRow) - CGFloat(size(row) - 1) / 2) * pitch + t.width
            let column = min(max(Int((x / pitch + CGFloat(size(targetRow) - 1) / 2).rounded()), 0), size(targetRow) - 1)
            return targetRow * perRow + column
        }
        guard abs(t.width) > hand.tile * 0.6, abs(t.width) > abs(t.height) else { return hand.index }
        // Along its own row, and no further than the row's ends: the place whose tile would
        // sit nearest to where this one is being held.
        let held = hand.along(hand.index, drawn: hand.drawn) + t.width
        let places = (row * perRow)..<(row * perRow + size(row))
        return places.min { a, b in
            abs(hand.along(a, drawn: hand.drawn.map { hand.after($0, from: hand.index, to: a) }) - held)
                < abs(hand.along(b, drawn: hand.drawn.map { hand.after($0, from: hand.index, to: b) }) - held)
        } ?? hand.index
    }

    /// How far the tile at `hand.index` stands aside while another is carried from `from` to
    /// `to`: from where it is to where it will be once the carried tile is put down.
    nonisolated static func aside(from: Int, to: Int, hand: Hand) -> CGSize {
        guard from != to, hand.index != from else { return .zero }
        let perRow = max(1, hand.perRow)
        let place = hand.after(hand.index, from: from, to: to)
        let drawn = hand.drawn.map { hand.after($0, from: from, to: to) }
        return CGSize(width: hand.along(place, drawn: drawn) - hand.along(hand.index, drawn: hand.drawn),
                      height: CGFloat(place / perRow - hand.index / perRow) * hand.rowPitch)
    }

    /// A slight, fixed tilt and nudge for each tile in the hand, so that it looks set down by
    /// a person and not ruled: about half of what the loose discards get.
    nonisolated static func settle(_ id: Int) -> (angle: Double, x: CGFloat, y: CGFloat) {
        let a = Double((id &* 41 + 7) % 9 - 4) * 0.4
        let x = CGFloat((id &* 59 + 2) % 5 - 2) * 0.006
        let y = CGFloat((id &* 31 + 4) % 7 - 3) * 0.009
        return (a, x, y)
    }
}

private struct TableLookKey: EnvironmentKey {
    static let defaultValue = TableLook()
}

extension EnvironmentValues {
    var look: TableLook {
        get { self[TableLookKey.self] }
        set { self[TableLookKey.self] = newValue }
    }
}

/// A tile on the table. Tiles keep their identity as they move between hand, discards and sets,
/// so SwiftUI can slide them from one place to the next.
struct Piece: View {
    @Environment(\.look) private var look
    var tile: Tile
    var faceUp = true
    var width: CGFloat

    var body: some View {
        let view = TileView(face: faceUp ? tile.face : nil, width: width, style: look.tiles,
                            showIndex: look.showIndex, american: look.american, red: tile.isRed, frame: tile.frame)
        if let ns = look.namespace {
            view.matchedGeometryEffect(id: tile.id, in: ns)
        } else {
            view
        }
    }
}

/// One of another player's concealed tiles, standing on its end with its back to the table.
struct StandingPiece: View {
    @Environment(\.look) private var look
    var tile: Tile
    /// The tile's width, along its row or column.
    var length: CGFloat
    /// The side the back is on: the one towards the middle of the table.
    var back: Edge = .bottom
    var thickness: CGFloat?

    var body: some View {
        let view = TileEdge(length: length, back: back, style: look.tiles, thickness: thickness)
        if let ns = look.namespace {
            view.matchedGeometryEffect(id: tile.id, in: ns)
        } else {
            view
        }
    }
}

struct FeltBackground: View {
    var theme: TableTheme

    var body: some View {
        GeometryReader { geo in
            RadialGradient(colors: [theme.feltCenter.color, theme.feltEdge.color], center: .center,
                           startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.75)
        }
        .ignoresSafeArea()
    }
}

/// A rounded translucent container used for badges, bars and prompts.
struct PanelBackground: ViewModifier {
    @Environment(\.look) private var look
    var radius: CGFloat = 12

    func body(content: Content) -> some View {
        content.background(look.theme.panel.color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    func panel(radius: CGFloat = 12) -> some View { modifier(PanelBackground(radius: radius)) }
}

/// Wind marker, name and score for one player.
struct PlayerBadge: View {
    @Environment(\.look) private var look
    var session: GameSession
    var seat: Seat
    var compact = false
    /// Enlarges the badge on a big table.
    var scale: CGFloat = 1

    var body: some View {
        let game = session.game
        let wind = game.seatWind(seat)
        let k = min(max(scale, 1), 1.5)
        let active = game.phase != .finished && game.seatsToAct.contains(seat) && game.phase != .charleston
        HStack(spacing: 6) {
            Text(wind.letter)
                .font(.system(size: (compact ? 12 : 14) * k, weight: .heavy, design: .rounded))
                .foregroundStyle(wind == .east ? look.theme.onAccent.color : look.theme.text.color)
                .frame(width: (compact ? 20 : 24) * k, height: (compact ? 20 : 24) * k)
                .background(wind == .east ? look.theme.accent.color : look.theme.text.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(session.name(seat))
                        .font(.system(size: (compact ? 12 : 13) * k, weight: .semibold))
                        .foregroundStyle(look.theme.text.color)
                        .lineLimit(1)
                    if !compact { marks(k) }
                }
                HStack(spacing: 4) {
                    Text("\(session.runningScore(seat))")
                        .font(.system(size: (compact ? 11 : 12) * k, weight: .medium).monospacedDigit())
                        .foregroundStyle(look.theme.secondaryText.color)
                    // On a phone the name has the first line to itself, so that it is not cut
                    // short to make room for a mark.
                    if compact { marks(k) }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .panel(radius: 10)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(look.theme.accent.color, lineWidth: active ? 2 : 0))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("player-\(seat)")
        .accessibilityLabel("\(session.name(seat)), \(wind.name), \(session.runningScore(seat)) points\(game.hasDeclaredRiichi(seat) ? ", declared \(session.readyWord)" : "")\(game.calling?[seat] == true ? (session.fishes ? ", fishing" : ", calling") : "")\(active ? ", to play" : "")")
    }

    /// The marks that go with a name: gone out, the suit given up, calling or fishing, ready.
    /// A mark is short and has to be read whole, so it never gives way to the name.
    @ViewBuilder private func marks(_ k: CGFloat) -> some View {
        let game = session.game
        if game.hasWon(seat) {
            // Sichuan: this player has gone out and is watching the rest.
            mark("Won", k)
        } else if let gone = session.voidedSuit(seat) {
            // The suit this player gave up: they will throw any tile of it.
            Text("no \(["萬", "●", "‖"][gone.rawValue])")
                .font(.system(size: (compact ? 9 : 10) * k, weight: .semibold))
                .foregroundStyle(look.theme.secondaryText.color)
                .accessibilityLabel("gave up \(GameSession.suitName(gone))")
        }
        if game.calling?[seat] == true && game.phase != .finished {
            // British: one tile from going out, which has to be said. Indian: fishing.
            mark(session.fishes ? "Fishing" : "Calling", k)
        }
        // The stake on the table, as a mark by the name.
        if game.hasDeclaredRiichi(seat) { mark(session.readyTitle, k) }
    }

    private func mark(_ text: String, _ k: CGFloat) -> some View {
        Text(text)
            .font(.system(size: (compact ? 9 : 10) * k, weight: .heavy))
            .foregroundStyle(look.theme.onAccent.color)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(look.theme.accent.color, in: Capsule())
    }
}

/// A player's exposed sets and flowers.
struct MeldRow: View {
    var player: PlayerState
    var width: CGFloat
    var showFlowers = true

    var body: some View {
        HStack(spacing: width * 0.35) {
            ForEach(player.melds) { meld in
                HStack(spacing: 1) {
                    ForEach(Array(meld.tiles.enumerated()), id: \.element.id) { i, tile in
                        Piece(tile: tile, faceUp: !(meld.concealed && (i == 0 || i == meld.tiles.count - 1)), width: width)
                    }
                }
            }
            if showFlowers && !player.flowers.isEmpty {
                HStack(spacing: 1) {
                    ForEach(player.flowers) { Piece(tile: $0, width: width) }
                }
            }
        }
    }
}

/// One player's discards, laid out in rows.
struct DiscardZone: View {
    @Environment(\.look) private var look
    var session: GameSession
    var seat: Seat
    var columns: Int
    var rows: Int
    var width: CGFloat

    var body: some View {
        let tiles = session.game.players[seat].discards
        let height = TileView.height(for: width)
        let last = session.game.lastDiscard?.id
        let riichiTile = session.game.riichi?[seat].tileID
        VStack(alignment: .leading, spacing: 1) {
            ForEach(0..<max(rows, (tiles.count + columns - 1) / columns), id: \.self) { row in
                HStack(spacing: 1) {
                    ForEach(tiles.dropFirst(row * columns).prefix(columns)) { tile in
                        // The tile thrown when declaring riichi lies on its side.
                        let sideways = tile.id == riichiTile
                        Piece(tile: tile, width: width)
                            .lastDiscardHighlight(tile.id == last, width: width)
                            .rotationEffect(.degrees(sideways ? 90 : 0))
                            .frame(width: sideways ? height : width, height: height)
                            .zIndex(tile.id == last ? 1 : 0)
                    }
                }
                .frame(width: CGFloat(columns) * (width + 1) - 1, height: height, alignment: .leading)
            }
        }
        .frame(height: CGFloat(rows) * (height + 1) - 1, alignment: .top)
    }
}

/// Every discard in one pile in the middle of the table, in the order thrown. Tiles sit a
/// little askew, as they do when tossed onto a real table, and shrink only if a long hand
/// fills the space.
struct DiscardPile: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize
    var maxTile: CGFloat = 56

    /// The column count and tile width for a pile of `capacity` tiles. Tiles are made as large
    /// as the space allows; among layouts that are about equally large, the one whose outline
    /// best suits the space wins, leaning towards a pile that is wider than it is tall.
    static func grid(capacity: Int, in size: CGSize, maxTile: CGFloat) -> (columns: Int, width: CGFloat) {
        func width(_ columns: Int) -> CGFloat {
            let rows = (capacity + columns - 1) / columns
            return min(size.width / (CGFloat(columns) * 1.07), size.height / (CGFloat(rows) * 1.38 * 1.06), maxTile)
        }
        let candidates = 5...30
        let largest = candidates.map(width).max() ?? 10
        let target = max(size.width / max(size.height, 1), 1.3)
        func shape(_ columns: Int) -> CGFloat {
            let rows = (capacity + columns - 1) / columns
            return (CGFloat(columns) * 1.07) / (CGFloat(rows) * 1.38 * 1.06)
        }
        let columns = candidates.filter { width($0) >= largest * 0.97 }
            .min { abs(shape($0) - target) < abs(shape($1) - target) } ?? 12
        return (columns, max(10, width(columns).rounded(.down)))
    }

    /// A small, fixed tilt and nudge for each tile so the pile does not look machine-laid.
    static func scatter(_ id: Int) -> (angle: Double, x: CGFloat, y: CGFloat) {
        let a = Double((id &* 37 + 11) % 11 - 5) * 0.55
        let x = CGFloat((id &* 53 + 5) % 7 - 3) * 0.012
        let y = CGFloat((id &* 29 + 3) % 7 - 3) * 0.012
        return (a, x, y)
    }

    var body: some View {
        let tiles = session.game.pile
        // Room for a typical hand; grows in steps so the tiles rarely change size mid-hand.
        let capacity = max(60, (tiles.count + 11) / 12 * 12)
        let grid = Self.grid(capacity: capacity, in: size, maxTile: maxTile)
        let d = grid.width, height = TileView.height(for: d)
        let last = session.game.lastDiscard?.id
        let rows = max(1, (tiles.count + grid.columns - 1) / grid.columns)
        VStack(alignment: .leading, spacing: height * 0.06) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: d * 0.07) {
                    ForEach(tiles.dropFirst(row * grid.columns).prefix(grid.columns)) { tile in
                        let s = Self.scatter(tile.id)
                        Piece(tile: tile, width: d)
                            .lastDiscardHighlight(tile.id == last, width: d)
                            .rotationEffect(.degrees(tile.id == last ? 0 : s.angle))
                            .offset(x: tile.id == last ? 0 : s.x * d, y: tile.id == last ? 0 : s.y * d)
                            .zIndex(tile.id == last ? 1 : 0)
                    }
                }
                .frame(width: CGFloat(grid.columns) * d * 1.07 - d * 0.07, height: height, alignment: .leading)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .center)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Discards")
    }
}

/// Marks a region of the table as the place to drop a tile to discard it, and lights it up
/// while a tile is being dragged.
struct DiscardDropZone: ViewModifier {
    @Environment(\.look) private var look
    @Environment(TableDrag.self) private var drag

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(look.theme.accent.opacity(drag.overPile ? 0.2 : drag.active ? 0.07 : 0))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(look.theme.accent.opacity(drag.active ? (drag.overPile ? 1 : 0.6) : 0),
                                          style: StrokeStyle(lineWidth: 2, dash: [9, 7]))
                    }
            }
            .overlay(alignment: .bottom) {
                if drag.active {
                    Text(drag.overPile ? "Release to discard" : "Drag here to discard")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(look.theme.onAccent.color)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(look.theme.accent.color, in: Capsule())
                        .padding(.bottom, 8)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: drag.active)
            .animation(.easeOut(duration: 0.15), value: drag.overPile)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(TableDrag.space)) } action: { drag.pileFrame = $0 }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("discard-area")
    }
}

extension View {
    func discardDropZone() -> some View { modifier(DiscardDropZone()) }
}

/// Riichi: the dora indicators showing, with any counters and unclaimed stakes on the table.
struct DoraStrip: View {
    @Environment(\.look) private var look
    var session: GameSession
    var tile: CGFloat

    var body: some View {
        let shown = session.game.doraIndicators
        if session.rules == .riichi {
            HStack(spacing: 5) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Dora").font(.system(size: max(9, tile * 0.42), weight: .semibold))
                    let honba = session.game.honba ?? 0, sticks = session.game.sticks ?? 0
                    if honba > 0 || sticks > 0 {
                        Text([honba > 0 ? "+\(honba * 300)" : nil, sticks > 0 ? "\(sticks) staked" : nil].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: max(8, tile * 0.34)))
                            .foregroundStyle(look.theme.secondaryText.color)
                    }
                }
                .foregroundStyle(look.theme.text.color)
                HStack(spacing: 1) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, face in
                        TileView(face: face, width: tile, style: look.tiles, showIndex: look.showIndex)
                    }
                }
            }
            .padding(.horizontal, 7).padding(.vertical, 3)
            .panel(radius: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Dora indicators: " + shown.map { $0.name() }.joined(separator: ", "))
            .accessibilityIdentifier("dora")
        }
    }
}

/// The centre of the table: round, hand number and tiles left in the wall.
struct Compass: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGFloat

    var body: some View {
        let game = session.game
        // Rules without winds have no round to name.
        let round = session.roundLabel
        Group {
            if size < 56 {
                // Tight on space: one line.
                HStack(spacing: 6) {
                    Text(round).font(.system(size: max(9, size * 0.3), weight: .semibold))
                    // Which hand of the match this is, so that it is plain how long there is to go.
                    Text(session.isAmerican || session.rules == .sichuan ? "of \(session.config.hands)" : "hand \(session.match.handNumber) of \(session.config.hands)")
                        .font(.system(size: max(9, size * 0.28)))
                        .foregroundStyle(look.theme.secondaryText.color)
                        .accessibilityIdentifier("hand-of")
                    Text("·").font(.system(size: max(9, size * 0.28))).foregroundStyle(look.theme.secondaryText.color)
                    Text("\(game.tilesToDraw)")
                        .font(.system(size: max(11, size * 0.44), weight: .heavy, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                    Text("left").font(.system(size: max(9, size * 0.28))).foregroundStyle(look.theme.secondaryText.color)
                    JokerMark(session: session, tile: max(14, size * 0.5))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
            } else {
                HStack(spacing: size * 0.12) {
                VStack(spacing: 1) {
                    Text(round).font(.system(size: size * 0.17, weight: .semibold))
                    Text("\(game.tilesToDraw)")
                        .font(.system(size: size * 0.36, weight: .heavy, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                    Text(session.isAmerican || session.rules == .sichuan ? "of \(session.config.hands) · tiles left" : "hand \(session.match.handNumber) of \(session.config.hands) · wall")
                        .font(.system(size: size * 0.14))
                        .foregroundStyle(look.theme.secondaryText.color)
                }
                    JokerMark(session: session, tile: size * 0.3)
                }
                .padding(.horizontal, size * 0.3)
                .padding(.vertical, size * 0.08)
            }
        }
        .foregroundStyle(look.theme.text.color)
        .panel(radius: min(22, size * 0.3))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(round), hand \(session.match.handNumber) of \(session.config.hands), \(game.tilesToDraw) tiles left in the wall\(game.wildFace.map { ". The joker is the \($0.name())" } ?? "")")
    }
}

/// Filipino, with the joker: the tile turned up after the deal, which makes every copy wild.
struct JokerMark: View {
    @Environment(\.look) private var look
    var session: GameSession
    var tile: CGFloat

    var body: some View {
        if let wild = session.game.wildFace {
            HStack(spacing: 3) {
                Image(systemName: "star.circle.fill")
                    .font(.system(size: max(10, tile * 0.6)))
                    .foregroundStyle(look.theme.onAccent.color, look.theme.accent.color)
                TileView(face: wild, width: tile, style: look.tiles, showIndex: look.showIndex)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The joker this hand is the \(wild.name())")
            .accessibilityIdentifier("joker")
        }
    }
}

/// A coloured line from the American card.
struct CardPatternText: View {
    @Environment(\.colorScheme) private var scheme
    var hand: CardHand
    var size: CGFloat = 15
    var onDark = false

    static func color(_ index: Int?, dark: Bool) -> Color {
        switch index {
        case 0: dark ? Color(red: 0.45, green: 0.85, blue: 0.55) : Color(red: 0.1, green: 0.5, blue: 0.25)
        case 1: dark ? Color(red: 1, green: 0.5, blue: 0.47) : Color(red: 0.78, green: 0.15, blue: 0.15)
        case 2: dark ? Color(red: 0.5, green: 0.72, blue: 1) : Color(red: 0.13, green: 0.33, blue: 0.75)
        case 3: dark ? Color(red: 0.85, green: 0.65, blue: 1) : Color(red: 0.5, green: 0.25, blue: 0.7)
        default: dark ? .white : .primary
        }
    }

    var body: some View {
        let dark = onDark || scheme == .dark
        if hand.pattern.isEmpty {
            // An added hand that cannot be printed as a card prints it goes by its name.
            Text(hand.title)
                .font(.system(size: size, weight: .bold))
                .foregroundColor(dark ? .white : .primary)
        } else {
            hand.segments.reduce(Text("")) { text, seg in
                text + Text(seg.text + " ").foregroundColor(Self.color(seg.color, dark: dark))
            }
            .font(.system(size: size, weight: .bold, design: .monospaced))
            .accessibilityLabel(hand.pattern)
        }
    }
}
