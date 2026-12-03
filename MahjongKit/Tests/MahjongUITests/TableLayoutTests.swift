import Foundation
import SwiftUI
import Testing
import MahjongCore
@testable import MahjongUI

@Suite struct TableLayoutTests {
    // MARK: The wall

    @Test func aChineseWallIsEighteenStacksASideAndAnAmericanOneNineteen() {
        #expect(WallLayout(total: 144, breakStack: 0).perSide == 18)
        #expect(WallLayout(total: 152, breakStack: 0).perSide == 19)
        #expect(WallLayout(total: 144, breakStack: 0).ringCount == 72)
    }

    @Test func aFullWallIsTwoHighEverywhere() {
        let wall = WallLayout(total: 144, breakStack: 5)
        let slots = wall.slots(wallCount: 144, replacements: 0)
        #expect(slots.count == 144)
        #expect(slots.filter(\.top).count == 72)
        #expect(Set(slots.map(\.ring)).count == 72)
        // The next tile to be drawn (the end of the game's wall array) is on top at the break.
        #expect(slots.last == WallLayout.Slot(ring: 5, top: true))
    }

    @Test func drawingTakesTheTopTileThenTheOneUnderItThenMovesClockwise() {
        let wall = WallLayout(total: 144, breakStack: 70)
        var slots = wall.slots(wallCount: 143, replacements: 0)
        #expect(slots.last == WallLayout.Slot(ring: 70, top: false), "the first stack is down to one tile")
        slots = wall.slots(wallCount: 142, replacements: 0)
        #expect(slots.last == WallLayout.Slot(ring: 71, top: true), "then the next stack along")
        slots = wall.slots(wallCount: 140, replacements: 0)
        #expect(slots.last == WallLayout.Slot(ring: 0, top: true), "and round past the end of the ring")
        #expect(!slots.contains { $0.ring == 70 || $0.ring == 71 })
    }

    @Test func replacementsComeOffTheOtherEndTopTileFirst() {
        let wall = WallLayout(total: 144, breakStack: 10)
        let full = wall.slots(wallCount: 144, replacements: 0)
        // The last stack before the break, counting clockwise from it.
        #expect(full.first == WallLayout.Slot(ring: 9, top: true))
        let one = wall.slots(wallCount: 143, replacements: 1)
        #expect(one.first == WallLayout.Slot(ring: 9, top: false))
        #expect(one.last == WallLayout.Slot(ring: 10, top: true), "the drawing end is untouched")
        let two = wall.slots(wallCount: 142, replacements: 2)
        #expect(two.first == WallLayout.Slot(ring: 8, top: true))
        #expect(!two.contains { $0.ring == 9 })
    }

    @Test func everyTileLeftHasItsOwnPlace() {
        let wall = WallLayout(total: 152, dealer: 2, handNumber: 3)
        for (count, back) in [(152, 0), (99, 0), (60, 7), (1, 3), (0, 0)] {
            let slots = wall.slots(wallCount: count, replacements: back)
            #expect(slots.count == count)
            #expect(Set(slots.map { $0.ring * 2 + ($0.top ? 1 : 0) }).count == count, "\(count) left")
            for slot in slots where slot.top {
                #expect(slots.contains { $0.ring == slot.ring && !$0.top }, "a top tile has one under it")
            }
        }
    }

    @Test func theBreakFallsOnOneOfTheFourWallsAndStaysPutDuringAHand() {
        for dealer in 0..<4 {
            for hand in 1...16 {
                let wall = WallLayout(total: 144, dealer: dealer, handNumber: hand)
                #expect((0..<72).contains(wall.breakStack))
                #expect(wall == WallLayout(total: 144, dealer: dealer, handNumber: hand))
            }
        }
    }

    @Test func theEngineCountsTilesTakenFromTheBackOfTheWall() throws {
        // A Chinese deal sets aside every flower and replaces it from the back of the wall.
        for seed in 1...20 {
            var game = Game(rules: .chinese, seed: UInt64(seed))
            var rng = SeededRNG(seed: UInt64(seed))
            #expect(game.tileCount == 144)
            var steps = 0
            while game.phase != .finished && steps < 400 {
                steps += 1
                guard let seat = game.seatsToAct.first else { break }
                _ = try game.apply(Bot(level: .expert).decide(game, seat: seat, rng: &rng), by: seat)
                #expect(game.tileCount == 144)
                // Every flower set aside and every kong took one replacement.
                #expect(game.replacementsDrawn ?? 0 == WallRing.estimatedReplacements(game), "seed \(seed), step \(steps)")
            }
        }
        #expect(Game(rules: .american, seed: 4).tileCount == 152)
        #expect(Game(rules: .american, seed: 4).replacementsDrawn == nil)
    }

    @MainActor @Test func theWallFitsBetweenItsNeighbours() throws {
        // A square space, a wide one (an iPad on its side) and a tall one (an iPad held upright).
        for size in [CGSize(width: 558, height: 558), CGSize(width: 772, height: 430), CGSize(width: 772, height: 360),
                     CGSize(width: 1100, height: 600), CGSize(width: 514, height: 700)] {
            for total in [108, 136, 144, 152] {
                let fit = try #require(WallRing.fit(total: total, in: size, maxTile: 40), "\(size)")
                let w = fit.tile, inset = WallRing.inset(tile: w)
                // Each wall and the two it runs between fit in its own direction.
                #expect(CGFloat(fit.sides.across) * w + 2 * inset <= size.width, "\(total) in \(size)")
                #expect(CGFloat(fit.sides.down) * w + 2 * inset <= size.height, "\(total) in \(size)")
                let bounds = WallRing.bounds(fit, in: size)
                #expect(bounds.width <= size.width && bounds.height <= size.height)
                // There is room inside for the discards.
                #expect(bounds.width - 2 * inset > 200 && bounds.height - 2 * inset > 150, "\(total) in \(size)")
            }
        }
        #expect(WallRing.fit(total: 144, in: CGSize(width: 600, height: 150), maxTile: 40) == nil, "too small to draw")
    }

    @Test func theWallsAreEqualInASquareOrTallSpaceAndLongerAtTopAndBottomInAWideOne() {
        typealias Sides = WallLayout.Sides
        #expect(Sides(total: 144) == Sides(across: 18, down: 18))
        #expect(Sides(total: 144, in: CGSize(width: 500, height: 500)) == Sides(across: 18, down: 18))
        #expect(Sides(total: 144, in: CGSize(width: 514, height: 700)) == Sides(across: 18, down: 18), "an iPad held upright")
        let wide = Sides(total: 144, in: CGSize(width: 772, height: 430))
        #expect(wide.across > 18 && wide.down < 18, "an iPad on its side: \(wide)")
        // The largest tile that fits is much the same in both directions, so the walls stay as
        // near the corners one way as the other.
        let fitAcross = 772 / (CGFloat(wide.across) + WallLayout.corners), fitDown = 430 / (CGFloat(wide.down) + WallLayout.corners)
        #expect(abs(fitAcross - fitDown) / fitDown < 0.08)
        // However wide the space, a side wall is still a wall.
        #expect(Sides(total: 144, in: CGSize(width: 3000, height: 200)).down == Sides.shortest)
        // The same stacks whatever the shape.
        for total in [108, 136, 144, 152] {
            for size in [CGSize(width: 772, height: 430), CGSize(width: 1100, height: 400), CGSize(width: 600, height: 590)] {
                let sides = Sides(total: total, in: size)
                #expect(sides.across + sides.down == 2 * WallLayout.perSide(total: total))
                #expect(WallLayout(total: total, breakStack: 0, sides: sides).ringCount == WallLayout(total: total, breakStack: 0).ringCount)
            }
        }
    }

    @Test func aRectangularWallGoesRoundTheTableInTheSameOrder() {
        let sides = WallLayout.Sides(across: 24, down: 12)
        let wall = WallLayout(total: 144, breakStack: 5, sides: sides)
        #expect(wall.ringCount == 72)
        // Bottom, left, top, right: clockwise from the bottom player's right-hand end.
        #expect(wall.place(of: 0) == (0, 0))
        #expect(wall.place(of: 23) == (0, 23))
        #expect(wall.place(of: 24) == (1, 0))
        #expect(wall.place(of: 35) == (1, 11))
        #expect(wall.place(of: 36) == (2, 0))
        #expect(wall.place(of: 60) == (3, 0))
        #expect(wall.place(of: 71) == (3, 11))
        #expect(wall.place(of: 72) == (0, 0), "and round again")
        // Every stack has a place of its own, and a full wall fills them all.
        let places = (0..<72).map { wall.place(of: $0) }
        #expect(Set(places.map { $0.side * 100 + $0.along }).count == 72)
        let slots = wall.slots(wallCount: 144, replacements: 0)
        #expect(Set(slots.map(\.ring)).count == 72)
        #expect(slots.last == WallLayout.Slot(ring: 5, top: true))
    }

    @Test func theBreakFallsOnTheWallTheDiceChoseWhateverItsLength() {
        let wide = WallLayout.Sides(across: 26, down: 10)
        for dealer in 0..<4 {
            for hand in 1...16 {
                let even = WallLayout(total: 144, dealer: dealer, handNumber: hand)
                let wall = WallLayout(total: 144, dealer: dealer, handNumber: hand, sides: wide)
                #expect((0..<72).contains(wall.breakStack))
                // The same wall as at a table with four equal walls.
                #expect(wall.place(of: wall.breakStack).side == even.place(of: even.breakStack).side, "dealer \(dealer), hand \(hand)")
            }
        }
    }

    // MARK: Tidy discards

    @Test func tidyDiscardsFitTheSpaceInEveryShape() {
        let spaces = [CGSize(width: 560, height: 120), CGSize(width: 360, height: 330), CGSize(width: 640, height: 430),
                      CGSize(width: 970, height: 588), CGSize(width: 388, height: 570), CGSize(width: 200, height: 900)]
        for space in spaces {
            let layout = TidyLayout.best(in: space, maxTile: 90)
            let block = layout.blockSize
            #expect(block.width <= space.width + 0.5 && block.height <= space.height + 0.5, "\(space)")
            #expect(layout.tile >= 20, "\(space) gives \(layout.tile)")
            #expect(layout.recentCount == 10 || layout.recentCount == 7)
            #expect(layout.chartColumns * layout.chartRows >= 36)
        }
    }

    @Test func aPhoneHeldUprightKeepsSevenLooseDiscardsInOneRow() {
        // The middle of the table on a phone: narrow for its height.
        let phone = TidyLayout.best(in: CGSize(width: 374, height: 342), maxTile: 56)
        #expect(phone.stacked && phone.recentRows == 1 && phone.recentCount == 7)
        // Larger tiles than ten in a row or two rows of five would allow there.
        #expect(phone.tile >= 38)
        // Where the height decides the size, ten cost nothing and are kept.
        let short = TidyLayout.best(in: CGSize(width: 600, height: 300), maxTile: 56)
        #expect(short.recentCount == 10)
    }

    @Test func theChartLosesRowsAsTheSpaceGetsShorter() {
        // The middle of an iPad held upright: a row for each suit and one for the winds and dragons.
        let tall = TidyLayout.best(in: CGSize(width: 388, height: 570), maxTile: 90)
        #expect(tall.chartRows == 4 && tall.chartColumns == 9)
        // Inside the wall of an iPad on its side: three rows, the winds and dragons beside the suits.
        for inside in [CGSize(width: 660, height: 316), CGSize(width: 660, height: 246)] {
            let wide = TidyLayout.best(in: inside, maxTile: 90)
            #expect(wide.chartRows == 3 && wide.chartColumns == 12, "\(inside)")
        }
        // A phone on its side: two rows the width of the table.
        for phone in [CGSize(width: 530, height: 134), CGSize(width: 610, height: 160)] {
            let spread = TidyLayout.best(in: phone, maxTile: 56)
            #expect(spread.chartRows == 2 && spread.chartColumns == 18, "\(phone)")
            #expect(spread.tile >= 20, "\(phone) gives \(spread.tile)")
        }
    }

    @Test func theLooseDiscardsAlwaysLieInOneRowUnderTheChart() {
        let spaces = [CGSize(width: 560, height: 120), CGSize(width: 530, height: 134), CGSize(width: 360, height: 330),
                      CGSize(width: 640, height: 430), CGSize(width: 970, height: 588), CGSize(width: 660, height: 246),
                      CGSize(width: 388, height: 570), CGSize(width: 200, height: 900)]
        for space in spaces {
            let layout = TidyLayout.best(in: space, maxTile: 90)
            #expect(layout.stacked && layout.recentRows == 1, "\(space)")
            let recent = (0..<layout.recentCount).map { layout.recentCenter($0) }
            // One row, left to right, below every place in the chart and inside the block.
            #expect(Set(recent.map(\.y)).count == 1)
            #expect(recent.map(\.x) == recent.map(\.x).sorted())
            let lowest = (0..<36).map { layout.chartCenter($0).y }.max() ?? 0
            #expect((recent.first?.y ?? 0) >= lowest + layout.pitch.height - 0.5, "\(space)")
            #expect((recent.first?.x ?? 0) >= layout.tile / 2 && (recent.last?.x ?? 0) <= layout.blockSize.width - layout.tile / 2)
        }
    }

    @Test func theTwoRowChartKeepsEachSuitTogether() {
        let layout = TidyLayout.best(in: CGSize(width: 530, height: 134), maxTile: 56)
        #expect(layout.chartRows == 2)
        let row = { (key: Int) in layout.chartCenter(key).y }
        let column = { (key: Int) in layout.chartCenter(key).x }
        // Characters then dots in the first row; bamboo, winds, dragons, flowers and jokers in the second.
        #expect(Set((0..<18).map(row)).count == 1)
        #expect(Set((18..<36).map(row)).count == 1)
        #expect(row(0) < row(18))
        #expect((0..<18).map(column) == (0..<18).map(column).sorted())
        #expect(column(9) > column(8), "dots follow characters")
        #expect(column(27) > column(26), "winds follow bamboo")
        #expect(column(0) == column(18))
    }

    @Test func everyKindOfTileHasItsOwnPlaceInTheChart() {
        for layout in [TidyLayout.best(in: CGSize(width: 560, height: 120), maxTile: 90),
                       TidyLayout.best(in: CGSize(width: 660, height: 246), maxTile: 90),
                       TidyLayout.best(in: CGSize(width: 640, height: 430), maxTile: 90)] {
            let centres = (0..<36).map { layout.chartCenter($0) }
            let block = layout.blockSize
            for (a, p) in centres.enumerated() {
                #expect(p.x > 0 && p.y > 0 && p.x < block.width && p.y < block.height)
                for q in centres[(a + 1)...] {
                    #expect(abs(p.x - q.x) >= layout.pitch.width - 0.5 || abs(p.y - q.y) >= layout.pitch.height - 0.5)
                }
            }
            // The recent discards sit clear of the chart.
            let recent = (0..<layout.recentCount).map { layout.recentCenter($0) }
            for r in recent {
                #expect(!centres.contains { abs($0.x - r.x) < layout.pitch.width - 0.5 && abs($0.y - r.y) < layout.pitch.height - 0.5 })
            }
        }
    }

    @Test func flowersShareOnePlaceAndJokersAnother() {
        #expect(TidyLayout.key(for: .suited(.dots, 1)) == 9)
        #expect(TidyLayout.key(for: .flower(1)) == 34)
        #expect(TidyLayout.key(for: .season(4)) == 34)
        #expect(TidyLayout.key(for: .joker) == 35)
    }

    // MARK: Settings

    @MainActor @Test func anEarlierChoiceToSeparateDiscardsCarriesOver() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(AppSettings(defaults: defaults).discardStyle == .tidy)
        defaults.set(try JSONSerialization.data(withJSONObject: ["separateDiscards": true, "themeID": "jade"]), forKey: "mahjong.settings.v1")
        let old = AppSettings(defaults: defaults)
        #expect(old.discardStyle == .byPlayer)
        old.discardStyle = .pile
        #expect(AppSettings(defaults: defaults).discardStyle == .pile)
    }

    // MARK: - A column kept for the clock

    /// The inner screen of an iPhone Duo on its side: 951 by 669, with an 84-point column down
    /// one side for the clock. The table is laid over the column and stays clear of the clock.
    @Test func theTableIsLaidOverAColumnKeptForTheClock() {
        let inside = CGSize(width: 867, height: 648)
        let right = SideStrip(size: inside, margins: EdgeInsets(top: 0, leading: 0, bottom: 21, trailing: 84))
        #expect(right.trailing == 84 && right.leading == 0)
        #expect(right.width == 84)
        #expect(right.top >= 110, "the side players start below the clock and the signal marks")
        // Turned the other way round, the column is on the left.
        let left = SideStrip(size: inside, margins: EdgeInsets(top: 0, leading: 84, bottom: 21, trailing: 0))
        #expect(left.leading == 84 && left.trailing == 0)
        // A margin at the top is already clear of some of the clock's height.
        let lower = SideStrip(size: CGSize(width: 867, height: 615), margins: EdgeInsets(top: 20, leading: 0, bottom: 34, trailing: 84))
        #expect(lower.top == right.top - 20)
        // The other side's margin is matched, not ignored.
        let both = SideStrip(size: inside, margins: EdgeInsets(top: 0, leading: 10, bottom: 21, trailing: 84))
        #expect(both.trailing == 74)
    }

    @Test func otherScreensKeepTheirMargins() {
        // A phone on its side has the same margin on both sides.
        #expect(SideStrip(size: CGSize(width: 750, height: 381), margins: EdgeInsets(top: 0, leading: 62, bottom: 21, trailing: 62)).isEmpty)
        // An iPad and a Mac window have none.
        #expect(SideStrip(size: CGSize(width: 1210, height: 790), margins: EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 0)).isEmpty)
        #expect(SideStrip(size: CGSize(width: 1240, height: 820), margins: EdgeInsets()).isEmpty)
        // The Duo's outer screen has the column, but not the room: upright and on its side.
        #expect(SideStrip(size: CGSize(width: 382, height: 644), margins: EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)).isEmpty)
        #expect(SideStrip(size: CGSize(width: 594, height: 445), margins: EdgeInsets(top: 0, leading: 0, bottom: 21, trailing: 84)).isEmpty)
        // Its inner screen held upright is a tall table, which is left alone.
        #expect(SideStrip(size: CGSize(width: 585, height: 917), margins: EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)).isEmpty)
        // A few points' difference between the sides is not a column.
        #expect(SideStrip(size: CGSize(width: 900, height: 640), margins: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 20)).isEmpty)
    }
}
