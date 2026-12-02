import Foundation
import Testing
import MahjongCore
@testable import MahjongUI

/// The Australian hand laid out with the player's tiles, as it is worded for VoiceOver.
@Suite struct SheetHandTests {
    @Test func eachPartSaysWhatIsHeldAndWhatIsStillToCome() throws {
        let tiles = TileFace.parse("468m 347p 5567s EE CF")
        let hand = try #require(AustralianScorer.hands.first { $0.name == "Teachers" })
        let layout = try #require(AustralianScorer.layout(hand, counts: tiles.counts34, melds: []))
        let spoken = layout.groups.map { SheetHandView.spoken($0) }
        #expect(spoken[0] == "mixed chow: 3 Dots, 4 Characters, 5 Bamboo")
        #expect(spoken[3] == "five different winds or dragons: East Wind, Red Dragon, Green Dragon. Still to come: any 2 of South Wind, West Wind, North Wind, White Dragon")
    }

    @Test func aPartWithNothingInHandSaysSo() throws {
        let tiles = TileFace.parse("468m 347p 5567s EE CF")
        let hand = try #require(AustralianScorer.hands.first { $0.name == "Running Cold" })
        let layout = try #require(AustralianScorer.layout(hand, counts: tiles.counts34, melds: []))
        #expect(SheetHandView.spoken(layout.groups[4]) == "pair: nothing yet. Still to come: White Dragon; White Dragon")
        // A tile that could be any of a great many is counted, not listed.
        #expect(SheetHandView.spoken(layout.groups[3]) == "mixed chow: 7 Bamboo. Still to come: 2 more tiles")
    }

    @Test func theDistanceIsWordedInTiles() {
        #expect(SheetHandView.distance(0) == "complete")
        #expect(SheetHandView.distance(1) == "1 tile away")
        #expect(SheetHandView.distance(4) == "4 tiles away")
    }
}
