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
    /// How the stacks are shared between the walls.
    var sides: Sides

    /// The number of stacks in each wall. At a real table the four walls are the same length.
    /// On a screen that is much wider than it is tall, the walls in front of the players at the
    /// top and bottom are drawn longer and the two at the sides shorter, so that the ring can
    /// be a rectangle: the same stacks, in the same order round the table.
    struct Sides: Equatable {
        /// Stacks in the wall in front of the top player, and in the one in front of the bottom player.
        var across: Int
        /// Stacks in each of the walls at the sides.
        var down: Int

        /// Four equal walls.
        init(total: Int) {
            across = WallLayout.perSide(total: total)
            down = across
        }

        init(across: Int, down: Int) {
            self.across = across
            self.down = down
        }

        /// The walls for a space of a given shape: equal where it is square or tall, longer at
        /// the top and bottom where it is wide. The space left at the corners is then about
        /// the same in both directions.
        init(total: Int, in size: CGSize) {
            let even = WallLayout.perSide(total: total)
            guard size.width > size.height, size.height > 0 else {
                self.init(total: total)
                return
            }
            let around = CGFloat(2 * even) + 2 * WallLayout.corners
            let share = (around * size.height / (size.width + size.height) - WallLayout.corners).rounded()
            let down = min(even, max(Self.shortest, Int(share)))
            self.init(across: 2 * even - down, down: down)
        }

        /// The fewest stacks a side wall is drawn with, however wide the table.
        static let shortest = 8
    }

    var stacks: Int { (total + 1) / 2 }
    /// Stacks in each wall when the four are equal.
    var perSide: Int { Self.perSide(total: total) }
    static func perSide(total: Int) -> Int { ((total + 1) / 2 + 3) / 4 }
    /// Ring positions, counted clockwise from the bottom player's right-hand end.
    var ringCount: Int { 2 * (sides.across + sides.down) }

    /// What the two walls a wall runs between take from its direction, in tile widths: the
    /// depth of a wall (a tile's height) and a gap, at each end.
    static let corners: CGFloat = 2 * (1.38 + 0.4)

    struct Slot: Equatable {
        /// Position around the ring.
        var ring: Int
        /// Sitting on top of another tile.
        var top: Bool
    }

    init(total: Int, breakStack: Int, sides: Sides? = nil) {
        self.total = total
        self.breakStack = breakStack
        self.sides = sides ?? Sides(total: total)
    }

    /// The wall for a hand. The break is found as at a real table: a throw of the dice is
    /// counted round from the dealer to pick a wall, then along that wall from its right end.
    init(total: Int, dealer: Seat, handNumber: Int, sides: Sides? = nil) {
        self.total = total
        self.sides = sides ?? Sides(total: total)
        breakStack = 0
        let roll = 2 + (handNumber * 7 + dealer * 5 + 3) % 11
        let seat = (dealer + roll - 1) % 4
        // Sides in clockwise order: bottom (seat 0), left (3), top (2), right (1).
        let side = (4 - seat) % 4
        // A short side wall can be shorter than the highest throw: the count stops at its end.
        breakStack = start(of: side) + min(roll, length(of: side) - 1)
    }

    /// The number of stacks in a side: 0 bottom, 1 left, 2 top, 3 right.
    func length(of side: Int) -> Int { side % 2 == 0 ? sides.across : sides.down }

    /// The ring position a side starts at.
    func start(of side: Int) -> Int { (0..<side).reduce(0) { $0 + length(of: $1) } }

    /// The side a ring position is on, and how far along it.
    func place(of ring: Int) -> (side: Int, along: Int) {
        var along = ((ring % ringCount) + ringCount) % ringCount
        for side in 0..<4 {
            if along < length(of: side) { return (side, along) }
            along -= length(of: side)
        }
        return (0, 0)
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

/// The wall drawn as a ring of face-down tiles around the middle of the table.
struct WallRing: View {
    @Environment(\.look) private var look
    var session: GameSession
    var size: CGSize
    /// The walls and the width of their tiles, from `fit(total:in:maxTile:)`.
    var fit: Fit

    /// Room left around the ring so the raised top layer is not clipped.
    static let margin: CGFloat = 3

    /// A ring that fits a space: how long each wall is, and how wide its tiles are.
    struct Fit: Equatable {
        var sides: WallLayout.Sides
        var tile: CGFloat
    }

    /// The largest wall tile for a space of a given shape and a table of a given scale.
    ///
    /// A square or tall space has the size it always had. A wide one is short for its width,
    /// and what the wall takes from the height it takes from the discards, so its tiles are
    /// kept smaller there.
    static func largestTile(in size: CGSize, scale: CGFloat) -> CGFloat {
        let wide = size.height > 0 ? min(max((size.width / size.height - 1) / 0.3, 0), 1) : 0
        return (30 - 9 * wide) * scale
    }

    /// The ring for `size`, or `nil` if its tiles would be too small to be worth drawing.
    static func fit(total: Int, in size: CGSize, maxTile: CGFloat) -> Fit? {
        let sides = WallLayout.Sides(total: total, in: size)
        // A wall runs between the two walls at right angles to it: its length plus twice the
        // depth of a wall (a tile's height) and a gap at each corner.
        let across = (size.width - 2 * margin) / (CGFloat(sides.across) + WallLayout.corners)
        let down = (size.height - 2 * margin) / (CGFloat(sides.down) + WallLayout.corners)
        var w = (min(across, down, maxTile) * 2).rounded(.down) / 2
        // The space inside is measured in whole points, which can come to a little more than
        // the proportions above: give way until each wall fits between its neighbours.
        while w >= 13, CGFloat(sides.across) * w + 2 * inset(tile: w) > size.width
                || CGFloat(sides.down) * w + 2 * inset(tile: w) > size.height {
            w -= 0.5
        }
        return w >= 13 ? Fit(sides: sides, tile: w) : nil
    }

    /// How far inside the ring's bounds the space for the discards starts.
    static func inset(tile w: CGFloat) -> CGFloat { margin + TileView.height(for: w) + (w * 0.45).rounded() }

    /// The bounds of the ring within `size`: no longer in either direction than a little more
    /// than its walls, so that the walls stay near the corners.
    static func bounds(_ fit: Fit, in size: CGSize) -> CGSize {
        let w = fit.tile
        let width = (CGFloat(fit.sides.across) * w + 2 * inset(tile: w)) * 1.3
        let height = (CGFloat(fit.sides.down) * w + 2 * inset(tile: w)) * 1.3
        return CGSize(width: min(size.width, width), height: min(size.height, height))
    }

    private func layout() -> WallLayout {
        WallLayout(total: session.game.tileCount, dealer: session.game.dealer, handNumber: session.match.handNumber, sides: fit.sides)
    }

    var body: some View {
        let game = session.game
        let layout = layout()
        let w = fit.tile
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
            let across = CGFloat(layout.sides.across) * w, down = CGFloat(layout.sides.down) * w
            // The centre of the stack at a ring position, and whether it lies across the table.
            let place: (Int) -> (CGPoint, Bool) = { ring in
                let (side, along) = layout.place(of: ring)
                let i = CGFloat(along) + 0.5
                let edge = Self.margin + h / 2
                switch side {
                case 0: return (CGPoint(x: size.width / 2 + across / 2 - i * w, y: size.height - edge), false)
                case 1: return (CGPoint(x: edge, y: size.height / 2 + down / 2 - i * w), true)
                case 2: return (CGPoint(x: size.width / 2 - across / 2 + i * w, y: edge), false)
                default: return (CGPoint(x: size.width - edge, y: size.height / 2 - down / 2 + i * w), true)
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
            .accessibilityIdentifier("wall")
        }
    }

    /// For a match saved before replacement draws were counted: every flower set aside and every
    /// kong took one tile from the back of the wall.
    nonisolated static func estimatedReplacements(_ game: Game) -> Int {
        guard game.rules.isClassic else { return 0 }
        return game.players.reduce(0) { $0 + $1.flowers.count + $1.melds.filter { $0.kind == .kong }.count }
    }
}
