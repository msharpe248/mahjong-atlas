import Foundation
import Testing
@testable import MahjongCore

@Suite struct AustralianConsistencyTests {
    /// The quick count of tiles away and the exact reading must agree about finished hands,
    /// and a hand one tile short of an example must be seen as waiting for that tile.
    @Test func theCountOfTilesAwayAgreesWithTheReading() {
        var rng = SeededRNG(seed: 99)
        var disagreements: [String] = []
        // Hands near real ones: each example with up to three tiles swapped at random.
        for (name, tiles) in AustralianTests.examples {
            let hand = AustralianScorer.hands.first { $0.name == name }!
            for _ in 0..<12 {
                var faces = TileFace.parse(tiles)
                for _ in 0..<Int.random(in: 0...3, using: &rng) {
                    let i = Int.random(in: 0..<faces.count, using: &rng)
                    let f = Int.random(in: 0..<34, using: &rng)
                    var c = faces.counts34
                    c[faces[i].index] -= 1
                    if c[f] < 4 { faces[i] = TileFace(index: f) }
                }
                let counts = faces.counts34
                for h in AustralianScorer.hands {
                    let exact = AustralianScorer.reading(h, counts: counts, melds: []) != nil
                    let d = AustralianScorer.distance(h, counts: counts, melds: [])
                    if exact != (d == 0) { disagreements.append("\(h.name): \(faces.map(\.description).joined()) exact \(exact) distance \(String(describing: d))") }
                }
                _ = hand
            }
        }
        #expect(disagreements.isEmpty, "\(disagreements.prefix(5))")
    }

    @Test func everyTileOfAnExampleIsWaitedFor() {
        var missed: [String] = []
        for (name, tiles) in AustralianTests.examples {
            let hand = AustralianScorer.hands.first { $0.name == name }!
            let faces = TileFace.parse(tiles)
            for i in faces.indices {
                var short = faces
                let gone = short.remove(at: i)
                if AustralianScorer.distance(hand, counts: short.counts34, melds: []) != 1 { missed.append("\(name) without \(gone)") }
                var back = short.counts34
                back[gone.index] += 1
                if AustralianScorer.made(back, melds: []) == nil { missed.append("\(name) is not made with \(gone) back") }
            }
        }
        #expect(missed.isEmpty, "\(missed.prefix(8))")
    }
}
