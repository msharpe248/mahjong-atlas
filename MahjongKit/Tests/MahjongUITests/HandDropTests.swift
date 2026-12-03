import CoreGraphics
import Testing
@testable import MahjongUI

/// Letting go of a tile dragged from the hand: a move, a discard, or nothing.
@Suite struct HandDropTests {
    // A phone held upright: two rows of seven tiles 50 wide, the hand at the bottom and the
    // discards in the middle of the table, with the buttons in between.
    let pile = CGRect(x: 8, y: 150, width: 380, height: 380)
    let frame = CGRect(x: 20, y: 640, width: 359, height: 142)
    let rowPitch: CGFloat = 73

    func hand(_ index: Int, count: Int = 14, rows: Int = 2) -> HandDrop.Hand {
        HandDrop.Hand(index: index, count: count, perRow: rows == 1 ? count : 7, rows: rows, tile: 50, rowPitch: rowPitch, frame: frame)
    }

    /// Where the middle of a tile is.
    func centre(_ index: Int, count: Int = 14) -> CGPoint {
        let row = index / 7, size = min(7, count - row * 7)
        return CGPoint(x: frame.midX + (CGFloat(index % 7) - CGFloat(size - 1) / 2) * 51.5, y: frame.minY + 34.5 + CGFloat(row) * rowPitch)
    }

    func drop(_ index: Int, by t: CGSize, carriesOn extra: CGSize = .zero, count: Int = 14, rows: Int = 2, canDiscard: Bool = true) -> HandDrop {
        let start = centre(index, count: count)
        let end = CGPoint(x: start.x + t.width, y: start.y + t.height)
        return HandDrop.decide(translation: t, location: end, predicted: CGPoint(x: end.x + extra.width, y: end.y + extra.height),
                               pile: pile, hand: hand(index, count: count, rows: rows), canDiscard: canDiscard)
    }

    @Test func aTileCarriedToTheUpperRowIsMovedNotThrown() {
        // From the lower row straight up one row, let go while still moving fast enough to have
        // carried on into the discards: what used to throw the tile away.
        #expect(drop(9, by: CGSize(width: 0, height: -73), carriesOn: CGSize(width: 0, height: -260)) == .move(by: -7))
        // And up and across.
        #expect(drop(9, by: CGSize(width: 103, height: -70), carriesOn: CGSize(width: 0, height: -260)) == .move(by: -5))
        #expect(drop(13, by: CGSize(width: -309, height: -73)) == .move(by: -13))
    }

    @Test func aTileCanBeCarriedDownToTheLowerRow() {
        #expect(drop(2, by: CGSize(width: 0, height: 73)) == .move(by: 7))
        #expect(drop(0, by: CGSize(width: 309, height: 73)) == .move(by: 13))
    }

    @Test func aShorterLowerRowSitsHalfATileIn() {
        // Thirteen tiles: seven above, six below, centred. The first tile below lies between
        // the first two above, and lands on whichever it is carried nearer.
        #expect(drop(7, by: CGSize(width: -10, height: -73), count: 13) == .move(by: -7))
        #expect(drop(7, by: CGSize(width: 30, height: -73), count: 13) == .move(by: -6))
    }

    @Test func aTileCarriedAboveTheHandIsStillThrown() {
        // Dropped on the discards.
        #expect(drop(9, by: CGSize(width: 0, height: -400)) == .discard)
        // From the upper row, flicked upward: there is no row above to put it in.
        #expect(drop(3, by: CGSize(width: 0, height: -60), carriesOn: CGSize(width: 0, height: -260)) == .discard)
        // From the lower row, flicked right past the upper one.
        #expect(drop(9, by: CGSize(width: 0, height: -160), carriesOn: CGSize(width: 0, height: -200)) == .discard)
        // Not when it is not the player's turn to discard.
        #expect(drop(3, by: CGSize(width: 0, height: -60), carriesOn: CGSize(width: 0, height: -260), canDiscard: false) == .nothing)
    }

    @Test func alongTheRowIsAsBefore() {
        #expect(drop(2, by: CGSize(width: 103, height: 4)) == .move(by: 2))
        #expect(drop(2, by: CGSize(width: -60, height: 0)) == .move(by: -1))
        // A small nudge does nothing.
        #expect(drop(2, by: CGSize(width: 20, height: 0)) == .nothing)
        // One row (a Mac or an iPad): up is a throw, and there are no rows to move between.
        #expect(drop(9, by: CGSize(width: 0, height: -73), carriesOn: CGSize(width: 0, height: -260), rows: 1) == .discard)
        #expect(drop(9, by: CGSize(width: 103, height: 0), rows: 1) == .move(by: 2))
    }

    // MARK: The gap that shows where a carried tile will go

    @Test func theHandOpensAGapExactlyWhereLettingGoWouldPutTheTile() {
        // Wherever the tile is held along its row, the place shown is the place it is moved to.
        for index in [0, 2, 6, 9, 13] {
            for step in -40...40 {
                let t = CGSize(width: CGFloat(step) * 9, height: 3)
                let start = centre(index)
                let end = CGPoint(x: start.x + t.width, y: start.y + t.height)
                let shown = HandDrop.place(translation: t, location: end, hand: hand(index))
                let done = HandDrop.decide(translation: t, location: end, predicted: end, pile: pile, hand: hand(index), canDiscard: true)
                #expect(done == (shown == index ? .nothing : .move(by: shown - index)), "tile \(index) held \(t.width) along")
            }
        }
        // The same when it is carried to the other row.
        let t = CGSize(width: 103, height: -70), start = centre(9)
        #expect(HandDrop.place(translation: t, location: CGPoint(x: start.x + t.width, y: start.y + t.height), hand: hand(9)) == 4)
    }

    @Test func aTileCarriedAlongItsRowStopsAtTheEndOfTheRow() {
        // It used to run on into the other row.
        #expect(drop(2, by: CGSize(width: 900, height: 0)) == .move(by: 4))
        #expect(drop(9, by: CGSize(width: -900, height: 0)) == .move(by: -2))
    }

    @Test func theTilesInBetweenStandAsideByOnePlace() {
        let pitch: CGFloat = 51.5
        func aside(_ index: Int, from: Int, to: Int, rows: Int = 1) -> CGSize {
            HandDrop.aside(from: from, to: to, hand: hand(index, rows: rows))
        }
        // Carried to the right: the tiles passed over each move one place left.
        #expect((0..<14).map { aside($0, from: 2, to: 5).width } == [0, 0, 0, -pitch, -pitch, -pitch, 0, 0, 0, 0, 0, 0, 0, 0])
        // Carried to the left: they move one place right.
        #expect((0..<14).map { aside($0, from: 5, to: 2).width } == [0, 0, pitch, pitch, pitch, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        // Held over its own place, nothing moves.
        #expect((0..<14).allSatisfy { aside($0, from: 4, to: 4) == .zero })
        // In two rows, the first tile of the lower row goes up to the end of the upper one.
        #expect(aside(7, from: 2, to: 9, rows: 2) == CGSize(width: 6 * pitch, height: -rowPitch))
        #expect(aside(6, from: 9, to: 2, rows: 2) == CGSize(width: -6 * pitch, height: rowPitch))
    }

    @Test func theTileJustDrawnTakesItsSpaceWithIt() {
        // One row of fourteen with the drawn tile last, set a little apart.
        var last = hand(13, rows: 1)
        last.drawn = 13
        let pitch: CGFloat = 51.5, apart = last.apart
        func aside(_ index: Int, from: Int, to: Int) -> CGFloat {
            var h = hand(index, rows: 1)
            h.drawn = 13
            return HandDrop.aside(from: from, to: to, hand: h).width
        }
        // Carrying the drawn tile to the middle: the tiles it passes move right by a place and by its space.
        #expect((0..<13).map { aside($0, from: 13, to: 5) } == [0, 0, 0, 0, 0] + [CGFloat](repeating: pitch + apart, count: 8))
        // Carrying another tile past it: the drawn tile moves left one place and keeps its space.
        #expect(aside(13, from: 3, to: 13) == -pitch)
        #expect(aside(12, from: 3, to: 13) == -pitch)
        // The tile before it, carried right, has further to go than one place to get past it:
        // the drawn tile's space lies in between.
        var before = hand(12, rows: 1)
        before.drawn = 13
        #expect(HandDrop.place(translation: CGSize(width: 31, height: 0), location: .zero, hand: before) == 12)
        #expect(HandDrop.place(translation: CGSize(width: 36, height: 0), location: .zero, hand: before) == 13)
        // The drawn tile itself takes its space along, so the next place is one place away.
        #expect(HandDrop.place(translation: CGSize(width: -32, height: 0), location: .zero, hand: last) == 12)
    }

    @Test func tilesInTheHandAreSetDownRoughlyInLine() {
        let all = (0..<152).map(HandDrop.settle)
        #expect(all.allSatisfy { abs($0.angle) <= 1.6 && abs($0.x) <= 0.012 && abs($0.y) <= 0.027 }, "a slight tilt and nudge, no more")
        #expect(Set(all.map(\.angle)).count > 5 && Set(all.map(\.y)).count > 4, "and not the same for every tile")
        #expect(HandDrop.settle(40).angle == HandDrop.settle(40).angle, "a tile keeps its own")
    }
}
