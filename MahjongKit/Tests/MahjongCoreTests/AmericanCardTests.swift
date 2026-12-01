import Testing
@testable import MahjongCore

private func tally(_ text: String) -> (counts: [Int], jokers: Int) { AmericanCard.tally(TileFace.parse(text)) }

@Suite struct AmericanCardTests {
    let card = AmericanCard.standard

    @Test func everyVariantIsFourteenPlayableTiles() {
        #expect(card.hands.count >= 45)
        for h in card.hands { #expect(!card.variants.filter { $0.handID == h.id }.isEmpty, "\(h.pattern) has no variants") }
        for v in card.variants {
            let h = card.hand(v.handID)
            #expect(v.groups.reduce(0) { $0 + $1.count } == 14, "\(h.pattern)")
            var jokersNeeded = 0
            for n in v.needs {
                let available = n.face == 34 ? 8 : 4
                #expect(n.small <= available, "\(h.pattern) needs too many natural tiles")
                jokersNeeded += max(0, n.small + n.big - available)
            }
            #expect(jokersNeeded <= 8, "\(h.pattern)")
            #expect(v.groups.allSatisfy { (0...34).contains($0.face) }, "\(h.pattern)")
        }
    }

    @Test func recognisesAWin() {
        let t = tally("NNNN EEEE WWWW SS")
        let m = card.winningHand(counts: t.counts, jokers: t.jokers, exposures: [])
        #expect(m?.hand.pattern == "NNNN EEEE WWWW SS")
        let withJokers = tally("NNJJ EEEJ WWWW SS")
        #expect(card.winningHand(counts: withJokers.counts, jokers: withJokers.jokers, exposures: []) != nil)
        let jokerInPair = tally("NNNN EEEE WWWW SJ")
        #expect(card.winningHand(counts: jokerInPair.counts, jokers: jokerInPair.jokers, exposures: []) == nil)
    }

    @Test func runsShiftAndSuitsPermute() {
        // "11a 222a 3333a 444a 55a" shifted to 5-9 in bamboo.
        let t = tally("55s 666s 7777s 888s 99s")
        #expect(card.winningHand(counts: t.counts, jokers: t.jokers, exposures: [])?.hand.category == "Runs")
        // Mixed suits do not fit that hand.
        let bad = tally("55s 666s 7777p 888s 99s")
        #expect(card.winningHand(counts: bad.counts, jokers: bad.jokers, exposures: []) == nil)
    }

    @Test func exposuresAndConcealedHands() {
        // Exposed kong of norths + the rest in hand.
        let t = tally("EEEE WWWW SS")
        let north = CardGroup(face: 30, count: 4)
        #expect(card.winningHand(counts: t.counts, jokers: 0, exposures: [north]) != nil)
        // An exposed pung of norths does not fit a hand that wants a kong of them.
        #expect(card.winningHand(counts: tally("N EEEE WWWW SS").counts, jokers: 0, exposures: [CardGroup(face: 30, count: 3)]) == nil)
        // A concealed-only hand cannot be won with an exposure.
        let pairs = tally("NN EE WW SS 11m 11p 11s")
        #expect(card.winningHand(counts: pairs.counts, jokers: 0, exposures: [])?.hand.concealed == true)
        #expect(card.allowsExposure(north, with: []))
        #expect(!card.allowsExposure(CardGroup(face: 30, count: 6), with: []))
    }

    @Test func distanceCountsMissingTiles() {
        let t = tally("NNN EEEE WWWW S 1m")
        let best = card.closest(counts: t.counts, jokers: 0, exposures: [], limit: 1)[0]
        #expect(best.hand.pattern == "NNNN EEEE WWWW SS")
        #expect(best.distance == 2)
    }
}
