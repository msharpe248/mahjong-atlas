import SwiftUI
import MahjongCore

/// Where the tiles left in the wall sit on the table.
///
/// The wall is a ring of two-high stacks, the same number in front of each player. Tiles are
/// dealt and drawn clockwise from the break; replacements for flowers and kongs come off the
/// other end. Positions are counted from the break: tile 0 is the first one dealt, and each
/// stack holds an even-numbered tile on top of the odd-numbered one that follows it.
struct WallLayout: Equatable {
    /// Tiles in the set (144 Chinese, 152 American).
    var total: Int
    /// The ring position of the stack the deal started from.
    var breakStack: Int

    var stacks: Int { (total + 1) / 2 }
    var perSide: Int { (stacks + 3) / 4 }
    /// Ring positions, counted clockwise from the bottom player's right-hand end.
    var ringCount: Int { perSide * 4 }

    struct Slot: Equatable {
        /// Position around the ring.
        var ring: Int
        /// Sitting on top of another tile.
        var top: Bool
    }

    init(total: Int, breakStack: Int) {
        self.total = total
        self.breakStack = breakStack
    }

    /// The wall for a hand. The break is found as at a real table: a throw of the dice is
    /// counted round from the dealer to pick a wall, then along that wall from its right end.
    init(total: Int, dealer: Seat, handNumber: Int) {
        self.total = total
        let roll = 2 + (handNumber * 7 + dealer * 5 + 3) % 11
        let seat = (dealer + roll - 1) % 4
        // Sides in clockwise order: bottom (seat 0), left (3), top (2), right (1).
        let side = (4 - seat) % 4
        let perSide = ((total + 1) / 2 + 3) / 4
        breakStack = side * perSide + roll
    }

    /// The slot of each tile still in the wall, in the order of the game's wall array (whose
    /// last element is the next tile to be drawn and whose first is the next replacement).
    func slots(wallCount: Int, replacements: Int) -> [Slot] {
        let count = min(wallCount, total)
        let taken = min(max(replacements, 0), total - count)
        // Array index a holds the tile at position total - 1 - taken - a.
        let nearest = total - taken - count        // the next tile to be drawn
        let farthest = total - 1 - taken           // the next replacement
        func present(_ position: Int) -> Bool { position >= nearest && position <= farthest }
        return (0..<count).map { a in
            let position = farthest - a
            let partner = position ^ 1
            var top = false
            if present(partner) && partner < total {
                // Both tiles of the stack are there. The even one is on top, except in the
                // stack replacements come from, whose next tile to go is the one on top.
                top = position / 2 == farthest / 2 ? position == farthest : position % 2 == 0
            }
            return Slot(ring: (breakStack + position / 2) % ringCount, top: top)
        }
    }
}

/// The wall drawn as a line round the middle of the table.
///
/// There is a dash for every stack, in the place the stack stands. It is thick while both tiles
/// are there, thinner with one left, and a faint hairline once they have been drawn, so the line
/// wears away from the break as the hand goes on. Tiles that are never drawn (a dead wall, a
/// kong box) are in the accent colour.
struct WallLine: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize

    /// How far inside the line's bounds the space for the discards starts.
    static let inset: CGFloat = 16

    var body: some View {
        let game = session.game
        let layout = WallLayout(total: game.tileCount, dealer: game.dealer, handNumber: session.match.handNumber)
        let per = layout.perSide
        // Riichi's indicator tiles are set aside from the wall array but still stand in the wall.
        let aside = game.indicators?.count ?? 0
        let slots = layout.slots(wallCount: game.wall.count + aside,
                                 replacements: game.replacementsDrawn ?? WallRing.estimatedReplacements(game))
        let held = game.reserve + aside
        let stacks: [(tiles: Int, kept: Bool)] = {
            var out = [(tiles: Int, kept: Bool)](repeating: (0, false), count: layout.ringCount)
            // The wall array starts at the end replacements come from, where the kept tiles are.
            for (a, slot) in slots.enumerated() {
                out[slot.ring].tiles += 1
                if a < held { out[slot.ring].kept = true }
            }
            return out
        }()
        let edge: CGFloat = 5, corner: CGFloat = 12
        let across = (size.width - 2 * (edge + corner)) / CGFloat(per)
        let down = (size.height - 2 * (edge + corner)) / CGFloat(per)
        ZStack {
            ForEach(0..<layout.ringCount, id: \.self) { ring in
                let side = ring / per, i = CGFloat(ring % per) + 0.5
                let stack = stacks[ring]
                let thick: CGFloat = stack.tiles >= 2 ? 6 : stack.tiles == 1 ? 3.5 : 1.5
                let flat = side % 2 == 0
                // The same way round as the wall of tiles: from the bottom player's right-hand
                // end, clockwise.
                let centre: CGPoint = switch side {
                case 0: CGPoint(x: size.width - edge - corner - i * across, y: size.height - edge - 3)
                case 1: CGPoint(x: edge + 3, y: size.height - edge - corner - i * down)
                case 2: CGPoint(x: edge + corner + i * across, y: edge + 3)
                default: CGPoint(x: size.width - edge - 3, y: edge + corner + i * down)
                }
                Capsule()
                    .fill(stack.tiles == 0 ? look.theme.text.color.opacity(0.28)
                          : stack.kept ? look.theme.accent.color.opacity(0.8) : look.theme.text.color.opacity(0.85))
                    .frame(width: flat ? max(2, across - 3) : thick, height: flat ? thick : max(2, down - 3))
                    .position(centre)
                    .animation(.easeOut(duration: 0.3), value: stack.tiles)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The wall, \(game.tilesToDraw) tiles left to draw")
        .accessibilityIdentifier("wall-line")
    }
}

/// The wall drawn as a ring of face-down tiles around the middle of the table.
struct WallRing: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize
    /// The width of a wall tile, from `tileWidth(perSide:in:maxTile:)`.
    var tile: CGFloat

    /// Room left around the ring so the raised top layer is not clipped.
    static let margin: CGFloat = 3

    /// The width of a wall tile for a ring that fits `size`, or `nil` if it would be too small
    /// to be worth drawing.
    static func tileWidth(perSide: Int, in size: CGSize, maxTile: CGFloat) -> CGFloat? {
        // A wall runs between the two walls at right angles to it: its length plus twice the
        // depth of a wall (a tile's height) and a gap at each corner.
        let units = CGFloat(perSide) + 2 * (1.38 + 0.4)
        let w = min((min(size.width, size.height) - 2 * margin) / units, maxTile)
        return w >= 13 ? (w * 2).rounded(.down) / 2 : nil
    }

    /// How far inside the ring's bounds the space for the discards starts.
    static func inset(tile w: CGFloat) -> CGFloat { margin + TileView.height(for: w) + (w * 0.45).rounded() }

    /// The bounds of the ring within `size`: no longer in either direction than a little more
    /// than its walls, so that the walls stay near the corners.
    static func bounds(perSide: Int, tile w: CGFloat, in size: CGSize) -> CGSize {
        let longest = (CGFloat(perSide) * w + 2 * inset(tile: w)) * 1.3
        return CGSize(width: min(size.width, longest), height: min(size.height, longest))
    }

    private func layout() -> WallLayout {
        WallLayout(total: session.game.tileCount, dealer: session.game.dealer, handNumber: session.match.handNumber)
    }

    var body: some View {
        let game = session.game
        let layout = layout()
        let per = layout.perSide
        let w = tile
        do {
            let h = TileView.height(for: w)
            // Riichi's indicator tiles are set aside from the wall array but still stand in the
            // wall, just behind the replacement tiles, with the dora indicators turned up.
            let behind = min(game.wall.count, max(0, 4 - (game.replacementsDrawn ?? 0)))
            let aside = game.indicators ?? []
            let standing: [Tile] = aside.isEmpty ? game.wall : Array(game.wall.prefix(behind)) + aside + Array(game.wall.dropFirst(behind))
            let shown = Set(stride(from: 0, to: aside.count, by: 2).prefix(game.doraIndicators.count).map { aside[$0].id })
            let slots = layout.slots(wallCount: standing.count, replacements: game.replacementsDrawn ?? Self.estimatedReplacements(game))
            let lift = CGSize(width: 0, height: -(w * 0.16).rounded())
            let length = CGFloat(per) * w
            // The centre of the stack at a ring position, and whether it lies across the table.
            let place: (Int) -> (CGPoint, Bool) = { ring in
                let side = ring / per, i = CGFloat(ring % per) + 0.5
                let edge = Self.margin + h / 2
                switch side {
                case 0: return (CGPoint(x: size.width / 2 + length / 2 - i * w, y: size.height - edge), false)
                case 1: return (CGPoint(x: edge, y: size.height / 2 + length / 2 - i * w), true)
                case 2: return (CGPoint(x: size.width / 2 - length / 2 + i * w, y: edge), false)
                default: return (CGPoint(x: size.width - edge, y: size.height / 2 - length / 2 + i * w), true)
                }
            }
            ZStack {
                // A faint footprint for every stack, so the gaps left by drawn tiles show.
                Canvas { ctx, _ in
                    for ring in 0..<layout.ringCount {
                        let (c, across) = place(ring)
                        let fw = (across ? h : w) - 2, fh = (across ? w : h) - 2
                        let rect = CGRect(x: c.x - fw / 2, y: c.y - fh / 2, width: fw, height: fh)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: w * 0.14), with: .color(.black.opacity(0.13)))
                    }
                }
                .frame(width: size.width, height: size.height)
                ForEach(Array(zip(standing, slots)), id: \.0.id) { tile, slot in
                    let (c, across) = place(slot.ring)
                    Piece(tile: tile, faceUp: shown.contains(tile.id), width: w - 1)
                        .rotationEffect(.degrees(across ? 90 : 0))
                        .position(x: c.x + (slot.top ? lift.width : 0), y: c.y + (slot.top ? lift.height : 0))
                        .zIndex(shown.contains(tile.id) ? 2 : slot.top ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: size.width, height: size.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The wall, \(game.wall.count) tiles left")
        }
    }

    /// For a match saved before replacement draws were counted: every flower set aside and every
    /// kong took one tile from the back of the wall.
    nonisolated static func estimatedReplacements(_ game: Game) -> Int {
        guard game.rules.isClassic else { return 0 }
        return game.players.reduce(0) { $0 + $1.flowers.count + $1.melds.filter { $0.kind == .kong }.count }
    }
}
