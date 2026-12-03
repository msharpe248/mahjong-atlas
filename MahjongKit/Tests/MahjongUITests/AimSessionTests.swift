import Foundation
import Testing
import MahjongCore
@testable import MahjongUI

/// Aiming for a hand at the table: the order of the tiles, what is faded, and what is said.
@Suite struct AimSessionTests {
    @MainActor private func settings(helper: Bool = true, autoSort: Bool = true) -> AppSettings {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        settings.showHelper = helper
        settings.autoSort = autoSort
        return settings
    }

    /// The human, as dealer, has drawn East onto 1 1 of Characters, 2 4 and 4 5 6 of Dots, and
    /// 4 5 6 and 7 8 9 of Bamboo.
    @MainActor private func drewEast(helper: Bool = true, autoSort: Bool = true) -> GameSession {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        let game = Game(rules: .chinese, hands: [TileFace.parse("11m 24p 456p 456s 789s"), filler, filler, filler],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p E"), dealer: 0)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        return GameSession(match: match, settings: settings(helper: helper, autoSort: autoSort), persists: false)
    }

    /// The human holds two pungs, a pair of 3 Bamboo and 4 5 6 of Bamboo, and the player before
    /// them throws a 3 of Bamboo.
    @MainActor private func threeBambooOffered(advanced: Bool = false) throws -> GameSession {
        let filler = TileFace.parse("147m 258p 369p ESWN")
        var hands = [TileFace.parse("111m 222p 33s 456s 79m"), filler, filler, filler]
        hands[3] = TileFace.parse("3s 147m 258p 39p ESWN")
        var game = Game(rules: .chinese, hands: hands, wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        let three = try #require(game.players[3].hand.first { $0.face == TileFace.parse("3s")[0] })
        try game.apply(.discard(three.id), by: 3)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        let s = GameSession(match: match, settings: settings(), persists: false)
        if advanced { s.advancedOverride = true }
        return s
    }

    @Test @MainActor func aimingPutsTheTilesInTheHandsOrderAndPicksOutTheSpareOnes() throws {
        let s = drewEast()
        let before = s.handTiles.map(\.id)
        let plan = try #require(s.plans.first)
        let east = try #require(s.handTiles.first { $0.face == TileFace.parse("E")[0] })
        #expect(s.aim == nil)
        #expect(!s.isSpare(east.id))

        s.aim(for: .named(plan.name))
        #expect(s.aim == .named(plan.name))
        #expect(s.match.aim == .named(plan.name), "the choice is kept with the match")
        let aimed = try #require(s.aimed)
        #expect(s.handTiles.map(\.id).sorted() == before.sorted(), "no tile is lost or added")
        #expect(s.isSpare(east.id), "East is no use to a hand of chows and a pair of ones")
        // The tile just drawn stays apart at the end, as it always does.
        #expect(s.drawnTileID == east.id)
        #expect(s.handTiles.last?.id == east.id)
        // The tiles the hand uses come before the ones it does not.
        let kept = s.handTiles.filter { !aimed.spare.contains($0.id) }.map(\.id)
        #expect(Array(s.handTiles.map(\.id).prefix(kept.count)) == kept)

        s.aim(for: nil)
        #expect(s.aim == nil)
        #expect(s.match.aim == nil)
        #expect(s.handTiles.map(\.id) == before, "the tiles go back to where they were")
        #expect(!s.isSpare(east.id))
    }

    @Test @MainActor func theTilesCannotBeMovedWhileAHandIsAimedFor() throws {
        let s = drewEast()
        s.aim(for: .named(try #require(s.plans.first).name))
        let order = s.handTiles.map(\.id)
        s.move(order[0], by: 4)
        #expect(s.handTiles.map(\.id) == order)
        s.sortHand()
        #expect(s.handTiles.map(\.id) == order)
    }

    @Test @MainActor func thePlayersOwnOrderComesBack() throws {
        let s = drewEast(autoSort: false)
        let first = s.handTiles[0].id
        s.move(first, by: 5)
        let mine = s.handTiles.map(\.id)
        s.aim(for: .named(try #require(s.plans.first).name))
        s.aim(for: nil)
        #expect(s.handTiles.map(\.id) == mine)
    }

    @Test @MainActor func onlyOneHandIsAimedForAtATime() throws {
        let s = drewEast()
        #expect(s.plans.count >= 2)
        s.aim(for: .named(s.plans[0].name))
        s.aim(for: .named(s.plans[1].name))
        #expect(s.aim == .named(s.plans[1].name))
        #expect(s.aimed?.layout.name == s.plans[1].name)
    }

    @Test @MainActor func theHintThrowsAFadedTile() throws {
        let s = drewEast()
        s.aim(for: .named(try #require(s.plans.first).name))
        s.requestHint()
        let raised = try #require(s.selection.first)
        #expect(s.isSpare(raised))
    }

    @Test @MainActor func aimingBelongsToTheHelper() throws {
        let s = drewEast(helper: false)
        s.aim(for: .named("Any complete hand"))
        #expect(s.aimed == nil, "with the strip switched off there is nothing to aim with")
        #expect(s.handTiles.allSatisfy { !s.isSpare($0.id) })
    }

    @Test @MainActor func aCallSaysWhatItWouldDoToTheHand() throws {
        let s = try threeBambooOffered()
        #expect(s.mode == .claim)
        #expect(s.aimNote == nil, "nothing to say when no hand is aimed for")
        s.aim(for: .named("All Pungs"))
        #expect(s.aimNote == "A pung fits All Pungs. A chow would rule it out.")
        // Advanced play leaves the player to see what can be called.
        let advanced = try threeBambooOffered(advanced: true)
        advanced.aim(for: .named("All Pungs"))
        #expect(advanced.aim != nil)
        #expect(advanced.aimNote == nil)
    }

    @Test @MainActor func aHandPutOutOfReachIsLetGo() throws {
        let s = try threeBambooOffered()
        s.aim(for: .named("All Pungs"))
        let chow = try #require(s.claimOptions.first { if case .chow = $0 { true } else { false } })
        s.claim(chow)
        #expect(s.game.players[0].melds.count == 1)
        #expect(s.aim == nil)
        #expect(s.match.aim == nil)
        #expect(s.banner == "All Pungs is out of reach now")
        #expect(s.handTiles.allSatisfy { !s.isSpare($0.id) })
        s.stop()
    }

    @Test @MainActor func aSavedAimIsTakenUpAgain() throws {
        let s = drewEast()
        let plan = try #require(s.plans.first)
        s.aim(for: .named(plan.name))
        let saved = try JSONEncoder().encode(s.match)
        let again = GameSession(match: try JSONDecoder().decode(Match.self, from: saved), settings: settings(), persists: false)
        #expect(again.aim == .named(plan.name))
        #expect(again.handTiles.map(\.id) == s.handTiles.map(\.id))
    }
}
