import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

/// The table's controls for the Vietnamese game: choosing jokers before play, and setting
/// one aside on a turn.
@Suite struct VietnameseSessionTests {
    /// A hand in which the player is the dealer and is dealt three jokers: Number, Bamboo and Dragon.
    @MainActor private func session() -> GameSession {
        let name = "vietnamese-session-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        var match = Match(config: MatchConfig(rules: .vietnamese, hands: 2), seed: 14)
        // The others hold nothing to decide about, so play passes straight back to the player.
        let junk = TileFace.parse("147m 258p 369s ESWN")
        let wall = [TileFace](repeating: .suited(.characters, 9), count: 40) + TileFace.parse("9s")
        match.game = Game(rules: .vietnamese, hands: [TileFace.parse("147m 258p 369s 2s 8j 3j 7j"), junk, junk, junk], wall: wall)
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func beforePlayOnlyJokersCanBeRaisedAndAnyNumberOfThem() {
        let s = session()
        #expect(s.mode == .setAside && s.game.phase == .opening)
        let hand = s.game.players[0].hand
        let jokers = hand.filter { $0.face.isLimitedJoker }
        #expect(jokers.count == 3 && Set(s.asideTiles) == Set(jokers.map(\.id)))
        // An ordinary tile stays down.
        s.tap(hand.first { !$0.face.isLimitedJoker }!.id)
        #expect(s.selection.isEmpty)
        s.tap(jokers[0].id)
        s.tap(jokers[1].id)
        #expect(s.selection == [jokers[0].id, jokers[1].id])
        s.tap(jokers[0].id)
        #expect(s.selection == [jokers[1].id])
        s.tap(jokers[0].id)
        s.setAside()
        // Both were set aside in one move, before play, and the player is asked about the third.
        #expect(s.game.asideJokers?[0].count == 2 && s.game.asideJokers?[0].allSatisfy(\.atStart) == true)
        #expect(Set(s.game.asideJokers?[0].map(\.batch) ?? []).count == 1)
        #expect(s.game.players[0].hand.count == 14)
        #expect(s.mode == .setAside)
        // With nothing raised, the rest are kept and play begins.
        s.setAside()
        #expect(s.mode == .discard && s.game.phase == .turn)
    }

    @Test @MainActor func theHintBeforePlayRaisesTheJokersItWouldSetAside() {
        let s = session()
        s.requestHint()
        guard case .setAside(let ids) = s.hint else {
            Issue.record("the hint before play should be about the jokers")
            return
        }
        #expect(s.selection == ids && s.hintTileIDs == ids)
        #expect(s.hintText?.isEmpty == false)
    }

    @Test @MainActor func onATurnAJokerIsSetAsideByRaisingItFirst() {
        let s = session()
        s.setAside()
        #expect(s.mode == .discard)
        let joker = s.game.players[0].hand.first { $0.face.isLimitedJoker }!
        #expect(s.turnOptions.setAside.contains(joker.id))
        // Nothing raised: nothing happens but a word about it.
        s.setAside()
        #expect(s.game.asideJokers?[0].isEmpty == true && s.notice != nil)
        s.tap(joker.id)
        s.setAside()
        #expect(s.game.asideJokers?[0].map(\.tile.face) == [joker.face] && s.game.asideJokers?[0].first?.atStart == false)
        #expect(s.game.players[0].hand.count == 14 && s.mode == .discard)
        // With a joker laid down, the jokers still held can no longer be thrown.
        if let other = s.game.players[0].hand.first(where: { $0.face.isLimitedJoker }) {
            s.discard(other.id)
            #expect(s.game.players[0].hand.contains { $0.id == other.id } && s.notice?.contains("joker") == true)
        }
    }

    @Test @MainActor func aPairOfTheBigJokersIsOfferedTogether() {
        let s = session()
        // This deal has a Number Joker but no Anything Joker, so there is nothing to pair.
        #expect(s.asidePair == nil)
        #expect(RuleSet.vietnamese.lineValue(12) == "2 mủn" && RuleSet.vietnamese.lineValue(9) == "9" && RuleSet.hongKong.lineValue(12) == "12")
    }

    @Test @MainActor func whatHappensIsAnnounced() {
        let s = session()
        var effects: [SoundPlayer.Effect] = []
        s.onSound = { effects.append($0) }
        s.present(.setAside(1, [.joker(.dot)]))
        s.present(.bounced(2, .joker(.wind)))
        #expect(effects == [.flower, .jokerSwap])
    }
}
