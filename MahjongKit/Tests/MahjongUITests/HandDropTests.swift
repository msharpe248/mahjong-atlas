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
}
