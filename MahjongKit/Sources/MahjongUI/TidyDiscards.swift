import SwiftUI
import MahjongCore

/// How the tidy discard layout divides its space: a chart with one place for every kind of
/// tile, and a row under it for the most recent discards.
struct TidyLayout: Equatable {
    /// The chart is 9 across by 4 down (a row for each suit, then winds and dragons); or 12 by 3
    /// (winds and dragons in a block beside the suits) where height is short; or 18 by 2 (two
    /// suits in the first row; the third, the winds and the dragons in the second) where it is
    /// shorter still, as on a phone held on its side.
    var chartColumns: Int
    var chartRows: Int
    var recentColumns: Int
    var recentRows: Int
    /// The recent discards go below the chart rather than beside it. Every arrangement in use
    /// has them below; the other is kept for the geometry, which handles both.
    var stacked: Bool
    /// Tile width.
    var tile: CGFloat

    /// The most of the latest discards that are left lying loose.
    static let mostRecent = 10
    /// How many are: ten, or seven where the space is narrow and one row of seven lets every
    /// tile be larger than two rows of five would.
    var recentCount: Int { min(Self.mostRecent, recentColumns * recentRows) }
    /// The gap between the chart and the recent discards, in tile widths (or heights, if stacked).
    static let gap: CGFloat = 0.5

    var tileHeight: CGFloat { (tile * 1.38).rounded() }
    /// The distance from one tile to the next, across and down.
    var pitch: CGSize { CGSize(width: (tile * 1.08).rounded(), height: (tileHeight * 1.07).rounded()) }

    /// The loose discards always lie in one row under the chart, the width of the table's
    /// middle, never in a patch beside it.
    private static let shapes: [(Int, Int, Int, Int, Bool)] = [
        (9, 4, 10, 1, true), (12, 3, 10, 1, true), (18, 2, 10, 1, true),
        // A phone held upright: the width decides the size of the tiles, and seven loose ones in
        // a row are no wider than the chart. Listed last, so ten are kept wherever they cost nothing.
        (9, 4, 7, 1, true),
    ]

    private static func units(_ s: (Int, Int, Int, Int, Bool)) -> (across: CGFloat, down: CGFloat) {
        s.4 ? (CGFloat(max(s.0, s.2)), CGFloat(s.1 + s.3) + gap * 0.7)
            : (CGFloat(s.0 + s.2) + gap, CGFloat(max(s.1, s.3)))
    }

    /// The arrangement that gives the largest tiles in `size`.
    static func best(in size: CGSize, maxTile: CGFloat) -> TidyLayout {
        var best = TidyLayout(chartColumns: 9, chartRows: 4, recentColumns: 10, recentRows: 1, stacked: true, tile: 0)
        for s in shapes {
            let u = units(s)
            let w = min(size.width / (u.across * 1.09), size.height / (u.down * 1.38 * 1.08), maxTile).rounded(.down)
            if w > best.tile {
                best = TidyLayout(chartColumns: s.0, chartRows: s.1, recentColumns: s.2, recentRows: s.3, stacked: s.4, tile: max(8, w))
            }
        }
        return best
    }

    /// The size of the whole arrangement.
    var blockSize: CGSize {
        let chart = CGSize(width: CGFloat(chartColumns) * pitch.width, height: CGFloat(chartRows) * pitch.height)
        let recent = CGSize(width: CGFloat(recentColumns) * pitch.width, height: CGFloat(recentRows) * pitch.height)
        return stacked
            ? CGSize(width: max(chart.width, recent.width), height: chart.height + recent.height + Self.gap * 0.7 * pitch.height)
            : CGSize(width: chart.width + recent.width + Self.gap * pitch.width, height: max(chart.height, recent.height))
    }

    /// Which place in the chart a tile belongs to: 0–33 for the suits, winds and dragons, 34 for
    /// any flower or season, 35 for a joker.
    static func key(for face: TileFace) -> Int {
        face.isJoker ? 35 : face.isFlower ? 34 : face.index
    }

    /// The centre of a chart place within the block.
    func chartCenter(_ key: Int) -> CGPoint {
        let column: Int, row: Int
        if chartRows == 2 {
            (column, row) = (key % 18, key / 18)
        } else if key < 27 {
            (column, row) = (key % 9, key / 9)
        } else if chartRows == 4 {
            (column, row) = (key - 27, 3)
        } else {
            (column, row) = (9 + (key - 27) % 3, (key - 27) / 3)
        }
        let block = blockSize
        let width = CGFloat(chartColumns) * pitch.width, height = CGFloat(chartRows) * pitch.height
        let origin = stacked ? CGPoint(x: (block.width - width) / 2, y: 0) : CGPoint(x: 0, y: (block.height - height) / 2)
        return CGPoint(x: origin.x + (CGFloat(column) + 0.5) * pitch.width, y: origin.y + (CGFloat(row) + 0.5) * pitch.height)
    }

    /// The centre of one of the places for recent discards within the block.
    func recentCenter(_ slot: Int) -> CGPoint {
        let block = blockSize
        let width = CGFloat(recentColumns) * pitch.width, height = CGFloat(recentRows) * pitch.height
        let origin = stacked
            ? CGPoint(x: (block.width - width) / 2, y: block.height - height)
            : CGPoint(x: block.width - width, y: (block.height - height) / 2)
        return CGPoint(x: origin.x + (CGFloat(slot % recentColumns) + 0.5) * pitch.width,
                       y: origin.y + (CGFloat(slot / recentColumns) + 0.5) * pitch.height)
    }
}

/// The discards, kept tidy: the latest (ten, or seven where the space is narrow) lie loose in the
/// order thrown, and everything thrown before that is sorted into a chart with one of each tile
/// and a count.
struct TidyDiscards: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize
    var maxTile: CGFloat = 56

    var body: some View {
        let pile = session.game.pile
        let layout = TidyLayout.best(in: size, maxTile: maxTile)
        let d = layout.tile
        let recentStart = max(0, pile.count - layout.recentCount)
        let groups = Dictionary(grouping: pile.prefix(recentStart)) { TidyLayout.key(for: $0.face) }
        // Indian: a joker thrown away is a flower or season, and has a place of its own.
        let keys = Array(0..<34) + (look.american ? [34, 35] : session.jokersCanBeTaken ? [34] : [])
        let last = session.game.lastDiscard?.id
        let block = layout.blockSize
        ZStack(alignment: .topLeading) {
            // A faint place for every kind of tile.
            Canvas { ctx, _ in
                for key in keys {
                    let c = layout.chartCenter(key)
                    let rect = CGRect(x: c.x - d / 2, y: c.y - layout.tileHeight / 2, width: d, height: layout.tileHeight)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: d * 0.14), with: .color(.black.opacity(0.1)))
                }
            }
            .frame(width: block.width, height: block.height)
            ForEach(groups.keys.sorted(), id: \.self) { key in
                let tiles = groups[key] ?? []
                if let first = tiles.first {
                    Piece(tile: first, width: d)
                        .overlay(alignment: .bottomTrailing) {
                            if tiles.count > 1 {
                                Text("×\(tiles.count)")
                                    .font(.system(size: max(9, d * 0.3), weight: .heavy, design: .rounded).monospacedDigit())
                                    .foregroundStyle(look.theme.onAccent.color)
                                    .padding(.horizontal, d * 0.09)
                                    .padding(.vertical, d * 0.02)
                                    .background(look.theme.accent.color, in: Capsule())
                                    .overlay(Capsule().strokeBorder(.black.opacity(0.25), lineWidth: 0.5))
                                    .offset(x: d * 0.1, y: d * 0.08)
                                    .contentTransition(.numericText())
                            }
                        }
                        .accessibilityValue(tiles.count > 1 ? "\(tiles.count) discarded" : "")
                        .position(layout.chartCenter(key))
                }
            }
            ForEach(Array(pile.enumerated()).dropFirst(recentStart), id: \.element.id) { index, tile in
                let s = DiscardPile.scatter(tile.id)
                let isLast = tile.id == last
                Piece(tile: tile, width: d)
                    .lastDiscardHighlight(isLast, width: d)
                    .rotationEffect(.degrees(isLast ? 0 : s.angle))
                    .offset(x: isLast ? 0 : s.x * d, y: isLast ? 0 : s.y * d)
                    // In the order thrown, filling from the left. Once the row is full the oldest
                    // is tidied away and the rest slide along, so the newest is always at the end.
                    .position(layout.recentCenter(index - recentStart))
                    .zIndex(isLast ? 2 : 1)
            }
        }
        .frame(width: block.width, height: block.height)
        .frame(width: size.width, height: size.height, alignment: .center)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Discards")
    }
}

extension View {
    /// Marks the latest discard: an outline in the accent colour with a glow around it.
    func lastDiscardHighlight(_ on: Bool, width: CGFloat) -> some View {
        modifier(LastDiscardHighlight(on: on, width: width))
    }
}

private struct LastDiscardHighlight: ViewModifier {
    @Environment(\.look) private var look
    var on: Bool
    var width: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            if on {
                RoundedRectangle(cornerRadius: width * 0.16)
                    .strokeBorder(look.theme.accent.color, lineWidth: max(2, width * 0.08))
                    .shadow(color: look.theme.accent.color, radius: width * 0.18)
                    .shadow(color: look.theme.accent.opacity(0.7), radius: width * 0.32)
                    // Appear once the tile has arrived, not while it is still on its way.
                    .transition(.asymmetric(insertion: .opacity.animation(.easeIn(duration: 0.18).delay(0.3)),
                                            removal: .opacity.animation(.easeOut(duration: 0.1))))
            }
        }
    }
}
