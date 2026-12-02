import Foundation
import Testing
@testable import MahjongCore

/// A hand on the sheet laid out with a player's tiles: what is in place, what is missing.
@Suite struct AustralianLayoutTests {
    private func hand(_ name: String) -> AustralianHand { AustralianScorer.hands.first { $0.name == name }! }

    private func held(_ group: AustralianLayout.Group) -> [TileFace] {
        group.slots.compactMap { if case .held(let f) = $0 { f } else { nil } }
    }

    @Test func aHandIsLaidOutWithWhatIsHeldAndWhatIsMissing() throws {
        // Three mixed chows are made, and three of the five winds and dragons are in hand.
        let tiles = TileFace.parse("468m 347p 5567s EE CF")
        let layout = try #require(AustralianScorer.layout(hand("Teachers"), counts: tiles.counts34, melds: []))
        #expect(layout.away == 2)
        #expect(layout.groups.count == 4)
        for group in layout.groups.prefix(3) {
            #expect(group.word == "mixed chow")
            #expect(group.short == 0)
            #expect(held(group).count == 3)
        }
        let last = layout.groups[3]
        #expect(held(last) == TileFace.parse("E CF"))
        #expect(last.anyCount == 2)
        #expect(last.anyOf == TileFace.parse("SWN P"))
        // The second East and the 7 of Bamboo are no use to this hand.
        #expect(layout.spare.sorted { $0.index < $1.index } == TileFace.parse("7s E"))
    }

    @Test func aTileThatMustBeOneTileIsShownAsThatTile() throws {
        let tiles = TileFace.parse("12345678m ESWN E")
        let layout = try #require(AustralianScorer.layout(hand("Wriggly Snake"), counts: tiles.counts34, melds: []))
        #expect(layout.away == 1)
        #expect(layout.groups[0].slots.contains(.missing(TileFace.parse("9m")[0])))
        #expect(layout.spare.isEmpty)
    }

    @Test func aTileWithAChoiceListsTheChoice() throws {
        // 3 Dots and 4 Characters make a mixed chow with the 2 or the 5 of Bamboo.
        let tiles = TileFace.parse("123m 4m 3p 789p 789s EE")
        let layout = try #require(AustralianScorer.layout(hand("Anything"), counts: tiles.counts34, melds: []))
        #expect(layout.away == 1)
        let mixed = try #require(layout.groups.first { $0.word == "mixed chow" })
        #expect(mixed.slots.last == .oneOf(TileFace.parse("25s")))
    }

    @Test func setsOnTheTableComeFirst() throws {
        let tiles = TileFace.parse("999m EE CC 55m")
        let melds = [ChineseMeld(.pung, TileFace.parse("1m")[0])]
        let layout = try #require(AustralianScorer.layout(hand("Basic Hand"), counts: tiles.counts34, melds: melds))
        #expect(layout.groups[0].onTable)
        #expect(held(layout.groups[0]) == TileFace.parse("111m"))
        #expect(layout.away == AustralianScorer.distance(hand("Basic Hand"), counts: tiles.counts34, melds: melds))
        // A chow on the table rules out a hand that has none.
        #expect(AustralianScorer.layout(hand("Winds and Dragons"), counts: tiles.counts34, melds: [ChineseMeld(.chow, TileFace.parse("1m")[0])]) == nil)
    }

    /// The layout is the reading the count of tiles away came from: the same distance, every
    /// tile of the hand either in a part or spare, and as many gaps as tiles away.
    @Test func theLayoutAccountsForEveryTile() {
        var rng = SeededRNG(seed: 7)
        var wrong: [String] = []
        for (_, tiles) in AustralianTests.examples {
            for round in 0..<6 {
                var faces = TileFace.parse(tiles)
                for _ in 0..<Int.random(in: 0...5, using: &rng) {
                    let i = Int.random(in: 0..<faces.count, using: &rng)
                    let f = Int.random(in: 0..<34, using: &rng)
                    var c = faces.counts34
                    c[faces[i].index] -= 1
                    if c[f] < 4 { faces[i] = TileFace(index: f) }
                }
                // Thirteen tiles as often as fourteen: the hand between turns.
                if round % 2 == 1 { faces.removeLast() }
                let counts = faces.counts34
                for h in AustralianScorer.hands {
                    let d = AustralianScorer.distance(h, counts: counts, melds: [])
                    guard let layout = AustralianScorer.layout(h, counts: counts, melds: []) else {
                        if d != nil { wrong.append("\(h.name): no layout") }
                        continue
                    }
                    let label = "\(h.name) with \(faces.map(\.description).joined())"
                    if layout.away != d { wrong.append("\(label): \(layout.away) away, counted \(String(describing: d))") }
                    let inPlace = layout.groups.flatMap(held)
                    if inPlace.count != 14 - layout.away { wrong.append("\(label): \(inPlace.count) in place") }
                    if layout.groups.reduce(0, { $0 + $1.short }) != layout.away { wrong.append("\(label): gaps") }
                    if (inPlace + layout.spare).counts34 != counts { wrong.append("\(label): tiles lost") }
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(6))")
    }

    /// Filling the gaps with the tiles the layout names makes the hand.
    @Test func fillingTheGapsMakesTheHand() {
        var rng = SeededRNG(seed: 21)
        var wrong: [String] = []
        var checked = 0
        for (name, tiles) in AustralianTests.examples {
            let h = hand(name)
            for _ in 0..<10 {
                var faces = TileFace.parse(tiles)
                // Take up to three tiles away and put strangers in their place.
                for _ in 0..<Int.random(in: 1...3, using: &rng) {
                    let i = Int.random(in: 0..<faces.count, using: &rng)
                    let f = Int.random(in: 0..<34, using: &rng)
                    var c = faces.counts34
                    c[faces[i].index] -= 1
                    if c[f] < 4 { faces[i] = TileFace(index: f) }
                }
                guard let layout = AustralianScorer.layout(h, counts: faces.counts34, melds: []) else { continue }
                // Each choice in turn, with the first of every other.
                var choices: [[[TileFace]]] = []
                var open = false
                for group in layout.groups {
                    // A run mixed between the suits lists what each gap could take beside the
                    // tiles in hand; two gaps side by side also have to differ from each other.
                    let gaps = group.slots.filter { if case .held = $0 { false } else { true } }.count
                    if group.word == "mixed run" && gaps > 1 { open = true }
                    for slot in group.slots {
                        switch slot {
                        case .held(let f): choices.append([[f]])
                        case .missing(let f): choices.append([[f]])
                        case .oneOf(let fs): choices.append(fs.map { [$0] })
                        case .blank: open = true
                        }
                    }
                    if group.anyCount > 0 {
                        choices.append((0..<group.anyOf.count).map { i in (0..<group.anyCount).map { group.anyOf[(i + $0) % group.anyOf.count] } })
                    }
                    if !group.either.isEmpty { choices.append(group.either) }
                }
                guard !open else { continue }
                for (at, options) in choices.enumerated() {
                    for option in options {
                        var full = option
                        for (other, o) in choices.enumerated() where other != at { full += o[0] }
                        let counts = full.counts34
                        guard counts.allSatisfy({ $0 <= 4 }) else { continue }
                        checked += 1
                        if AustralianScorer.reading(h, counts: counts, melds: []) == nil {
                            wrong.append("\(name) from \(faces.map(\.description).joined()): \(full.map(\.description).joined()) is not the hand")
                        }
                    }
                }
            }
        }
        #expect(checked > 2000)
        #expect(wrong.isEmpty, "\(wrong.prefix(6))")
    }
}
