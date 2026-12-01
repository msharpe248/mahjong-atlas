import Foundation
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

    @MainActor @Test func theWallFitsBetweenItsNeighbours() {
        let size = CGSize(width: 734, height: 558)
        let w = WallRing.tileWidth(perSide: 18, in: size, maxTile: 40)
        #expect(w != nil)
        if let w {
            // A wall and the two it runs between fit in the shorter direction.
            #expect(18 * w + 2 * WallRing.inset(tile: w) <= 558)
            let bounds = WallRing.bounds(perSide: 18, tile: w, in: size)
            #expect(bounds.width <= 734 && bounds.height == 558)
        }
        #expect(WallRing.tileWidth(perSide: 18, in: CGSize(width: 600, height: 150), maxTile: 40) == nil, "too small to draw")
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
            #expect(layout.recentColumns * layout.recentRows >= TidyLayout.recentCount)
            #expect(layout.chartColumns * layout.chartRows >= 36)
        }
    }

    @Test func aShortWideSpaceUsesTheThreeRowChartAndATallOneStacks() {
        let wide = TidyLayout.best(in: CGSize(width: 560, height: 120), maxTile: 90)
        #expect(wide.chartRows == 3 && !wide.stacked)
        let tall = TidyLayout.best(in: CGSize(width: 388, height: 570), maxTile: 90)
        #expect(tall.chartRows == 4 && tall.stacked)
    }

    @Test func everyKindOfTileHasItsOwnPlaceInTheChart() {
        for layout in [TidyLayout.best(in: CGSize(width: 560, height: 120), maxTile: 90),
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
            let recent = (0..<TidyLayout.recentCount).map { layout.recentCenter($0) }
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
        #expect(AppSettings(defaults: defaults).wallStyle == .line, "the wall is a line unless the player chooses otherwise")
        defaults.set(try JSONSerialization.data(withJSONObject: ["separateDiscards": true, "themeID": "jade"]), forKey: "mahjong.settings.v1")
        let old = AppSettings(defaults: defaults)
        #expect(old.discardStyle == .byPlayer)
        old.discardStyle = .pile
        #expect(AppSettings(defaults: defaults).discardStyle == .pile)
    }

    @MainActor @Test func aWallSwitchedOffBeforeStylesExistedStaysHidden() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(try JSONSerialization.data(withJSONObject: ["showWall": false]), forKey: "mahjong.settings.v1")
        #expect(AppSettings(defaults: defaults).wallStyle == .hidden)
        defaults.set(try JSONSerialization.data(withJSONObject: ["showWall": true]), forKey: "mahjong.settings.v1")
        #expect(AppSettings(defaults: defaults).wallStyle == .line)
        let settings = AppSettings(defaults: defaults)
        settings.wallStyle = .tiles
        #expect(AppSettings(defaults: defaults).wallStyle == .tiles, "the choice is saved")
        #expect(WallStyle.allCases.map(\.title) == ["A line", "Tiles", "Hidden"])
    }
}
