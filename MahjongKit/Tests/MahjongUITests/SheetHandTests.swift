import Foundation
import Testing
@testable import MahjongCore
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

    // MARK: A call that lost to another player's

    @Test func aBeatenCallIsExplainedAtTheTable() {
        #expect(GameSession.outranked(by: "Arthur", with: .pung, wanted: .chow([1, 2])) == "Arthur's pung beats your chow")
        #expect(GameSession.outranked(by: "Mei", with: .win, wanted: .pung) == "Mei's Mahjong beats your pung")
        #expect(GameSession.outranked(by: "Mei", with: .win, wanted: .win) == "Mei's Mahjong comes before yours")
        // American: sets are exposed by naming the tiles from the hand, and the size says what they make.
        #expect(GameSession.outranked(by: "Sofia", with: .expose([1, 2, 3]), wanted: .expose([4, 5])) == "Sofia's kong comes before yours")
    }

    @Test func theResultSaysWhoseMahjongCameFirst() {
        let names = ["You", "Mei", "Arthur", "Sofia"]
        var result = HandResult(winner: 2, loser: 1, selfDrawn: false, winningTile: nil, headline: "All Pungs", lines: [], points: 8, payments: [0, -8, 8, 0])
        #expect(ResultView.beaten(result, seat: 0) { names[$0] } == nil)
        result.beaten = [BeatenClaim(seat: 0, claim: .win)]
        #expect(ResultView.beaten(result, seat: 0) { names[$0] } == "You called Mahjong on the same tile. Arthur is nearer in turn after Mei, so the hand is Arthur's.")
        result.beaten = [BeatenClaim(seat: 0, claim: .pung)]
        #expect(ResultView.beaten(result, seat: 0) { names[$0] } == "You called a pung on that tile. Mahjong comes first.")
        // Someone else's beaten call is not the player's business.
        result.beaten = [BeatenClaim(seat: 3, claim: .win)]
        #expect(ResultView.beaten(result, seat: 0) { names[$0] } == nil)
    }
}
