import Foundation

/// "Tiles away" calculations for Chinese hands: 0 means complete, 1 means ready (waiting).
enum Shanten {
    /// Fewest tiles still needed to make `need` sets and a pair from `counts` (34 entries).
    ///
    /// `maxRuns` limits how many of the sets may be chows (British rules allow one).
    static func standard(_ counts: [Int], need: Int, pungsOnly: Bool = false, maxRuns: Int = .max) -> Int {
        var c = counts
        var runs = 0
        var best = 0
        let target = 2 * need + 1
        var remaining = c.reduce(0, +)

        func go(_ start: Int, _ sets: Int, _ partials: Int, _ pair: Int) {
            let value = 2 * sets + min(partials, need - sets) + pair
            if value > best { best = value }
            if best == target { return }
            // Even perfect use of what is left cannot beat the best so far.
            if value + (remaining / 3) * 2 + min(remaining % 3, 1) + 1 <= best { return }
            var i = start
            while i < 34 && c[i] == 0 { i += 1 }
            if i == 34 { return }
            let suited = !pungsOnly && i < 27 && runs < maxRuns
            let pos = i % 9
            if sets < need {
                if c[i] >= 3 {
                    c[i] -= 3; remaining -= 3
                    go(i, sets + 1, partials, pair)
                    c[i] += 3; remaining += 3
                }
                if suited && pos <= 6 && c[i + 1] > 0 && c[i + 2] > 0 {
                    c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1; remaining -= 3; runs += 1
                    go(i, sets + 1, partials, pair)
                    c[i] += 1; c[i + 1] += 1; c[i + 2] += 1; remaining += 3; runs -= 1
                }
            }
            if c[i] >= 2 {
                c[i] -= 2; remaining -= 2
                if pair == 0 { go(i, sets, partials, 1) } else if sets + partials < need { go(i, sets, partials + 1, pair) }
                c[i] += 2; remaining += 2
            }
            if suited && sets + partials < need {
                if pos <= 7 && c[i + 1] > 0 {
                    c[i] -= 1; c[i + 1] -= 1; remaining -= 2; runs += 1
                    go(i, sets, partials + 1, pair)
                    c[i] += 1; c[i + 1] += 1; remaining += 2; runs -= 1
                }
                if pos <= 6 && c[i + 2] > 0 {
                    c[i] -= 1; c[i + 2] -= 1; remaining -= 2; runs += 1
                    go(i, sets, partials + 1, pair)
                    c[i] += 1; c[i + 2] += 1; remaining += 2; runs -= 1
                }
            }
            let saved = c[i]
            c[i] = 0; remaining -= saved
            go(i + 1, sets, partials, pair)
            c[i] = saved; remaining += saved
        }
        go(0, 0, 0, 0)
        return target - best
    }

    /// The sets, part-made sets and pair behind `standard`'s answer: the nearest way to a hand.
    struct Reading {
        var sets: [[Int]] = []
        /// Two tiles of a set: two alike, or two of a run.
        var partials: [[Int]] = []
        var pair: Int?
        var distance = 0
    }

    /// The same search as `standard`, keeping the pieces that give its answer. Part-made sets
    /// beyond the number the hand still has room for are left out.
    static func reading(_ counts: [Int], need: Int, pungsOnly: Bool = false, maxRuns: Int = .max) -> Reading {
        enum Step { case set([Int]), partial([Int]), pair(Int) }
        var c = counts
        var runs = 0
        var best = 0
        let target = 2 * need + 1
        var remaining = c.reduce(0, +)
        var path: [Step] = []
        var bestPath: [Step] = []

        func go(_ start: Int, _ sets: Int, _ partials: Int, _ pair: Int) {
            let value = 2 * sets + min(partials, need - sets) + pair
            if value > best { best = value; bestPath = path }
            if best == target { return }
            if value + (remaining / 3) * 2 + min(remaining % 3, 1) + 1 <= best { return }
            var i = start
            while i < 34 && c[i] == 0 { i += 1 }
            if i == 34 { return }
            let suited = !pungsOnly && i < 27 && runs < maxRuns
            let pos = i % 9
            func take(_ tiles: [Int], run: Bool, _ step: Step, _ next: () -> Void) {
                for t in tiles { c[t] -= 1 }
                remaining -= tiles.count
                if run { runs += 1 }
                path.append(step)
                next()
                path.removeLast()
                if run { runs -= 1 }
                remaining += tiles.count
                for t in tiles { c[t] += 1 }
            }
            if sets < need {
                if c[i] >= 3 { take([i, i, i], run: false, .set([i, i, i])) { go(i, sets + 1, partials, pair) } }
                if suited && pos <= 6 && c[i + 1] > 0 && c[i + 2] > 0 {
                    take([i, i + 1, i + 2], run: true, .set([i, i + 1, i + 2])) { go(i, sets + 1, partials, pair) }
                }
            }
            if c[i] >= 2 {
                if pair == 0 {
                    take([i, i], run: false, .pair(i)) { go(i, sets, partials, 1) }
                } else if sets + partials < need {
                    take([i, i], run: false, .partial([i, i])) { go(i, sets, partials + 1, pair) }
                }
            }
            if suited && sets + partials < need {
                if pos <= 7 && c[i + 1] > 0 { take([i, i + 1], run: true, .partial([i, i + 1])) { go(i, sets, partials + 1, pair) } }
                if pos <= 6 && c[i + 2] > 0 { take([i, i + 2], run: true, .partial([i, i + 2])) { go(i, sets, partials + 1, pair) } }
            }
            let saved = c[i]
            c[i] = 0; remaining -= saved
            go(i + 1, sets, partials, pair)
            c[i] = saved; remaining += saved
        }
        go(0, 0, 0, 0)
        var out = Reading(distance: target - best)
        for step in bestPath {
            switch step {
            case .set(let tiles): out.sets.append(tiles)
            case .partial(let tiles): out.partials.append(tiles)
            case .pair(let tile): out.pair = tile
            }
        }
        out.partials = Array(out.partials.prefix(max(0, need - out.sets.count)))
        return out
    }

    static func sevenPairs(_ c: [Int]) -> Int {
        let pairs = c.reduce(0) { $0 + ($1 >= 2 ? 1 : 0) }
        let kinds = c.reduce(0) { $0 + ($1 >= 1 ? 1 : 0) }
        return 7 - pairs + max(0, 7 - kinds)
    }

    static func thirteenOrphans(_ c: [Int]) -> Int {
        let kinds = ChineseScorer.orphans.reduce(0) { $0 + (c[$1] >= 1 ? 1 : 0) }
        let hasPair = ChineseScorer.orphans.contains { c[$0] >= 2 }
        return 14 - kinds - (hasPair ? 1 : 0)
    }
}
