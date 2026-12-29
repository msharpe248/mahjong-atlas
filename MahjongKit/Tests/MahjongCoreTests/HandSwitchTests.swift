import Foundation
import Testing
@testable import MahjongCore

/// A hand of a list switched off: it stays in the list, and is not in the game.
@Suite struct HandSwitchTests {
    static func off(_ names: Set<String>, in list: HandSet) -> HandSet {
        var copy = HandSet(name: "Mine", hands: list.hands)
        for i in copy.hands.indices where names.contains(copy.hands[i].name) { copy.hands[i].isOn = false }
        return copy
    }

    @Test func aHandSwitchedOffIsNotOnTheSheetAndComesBack() throws {
        var list = Self.off(["Up You Go"], in: .thompsonMaloney)
        #expect(list.hands.count == 84 && list.countOn == 83)
        #expect(list.count(for: .australian) == list.whole(for: .australian) - 1)
        func sheet(_ list: HandSet) -> [String] {
            HandChoice(sets: [list], ownHandsAfter: nil).played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic]).hands.map(\.name)
        }
        let without = sheet(list)
        #expect(!without.contains("Up You Go"))
        list.switchAll(on: true)
        #expect(list.countOn == 84 && sheet(list).contains("Up You Go") && sheet(list).count == without.count + 1)
    }

    @Test func theTilesOfAHandSwitchedOffDoNotGoOut() {
        let mine = TileFace.parse("ESWN 244666888p"), filler = HandSetGameTests.filler
        func game(_ list: HandSet) -> Game {
            Game(rules: .australian, hands: [mine, filler, filler, filler], wall: TileFace.parse("1m 1m 1m 8p"),
                 added: HandChoice(sets: [list], ownHandsAfter: nil), plainHandValue: 250)
        }
        #expect(game(.thompsonMaloney).handScore(for: 0)?.points == 2000)
        #expect(game(Self.off(["Up You Go"], in: .thompsonMaloney)).handScore(for: 0) == nil)
    }

    /// Only that list's hand is off: the same hand in a list below is then the one played.
    @Test func theSameHandInAnotherListIsStillPlayed() throws {
        let name = "Imperial Jade"
        let top = Self.off([name], in: .u3aSocial)
        #expect(top.countOn == top.hands.count - 1)
        let played = HandChoice(sets: [top, .thompsonMaloney], ownHandsAfter: nil)
            .played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(played.hands.first { $0.name == name }?.section == HandSet.thompsonMaloney.name)
        // The Basic Hand is always the game's own, even when a copy of the sheet has it off.
        let sheet = Self.off(["Basic Hand"], in: .australianSheet)
        let own = HandChoice(sets: [sheet], ownHandsAfter: nil)
            .played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(own.hands.contains { $0.id == AustralianScorer.basic.id })
    }

    @Test func aLineOfTheCardSwitchedOffIsNotOnTheCard() {
        let all = HandSet(name: "Mine", hands: HandSet.americanCard.hands)
        let less = Self.off([all.hands[0].name], in: .americanCard)
        let whole = HandChoice(sets: [all], ownHandsAfter: nil).playedCard(), card = HandChoice(sets: [less], ownHandsAfter: nil).playedCard()
        #expect(card.listed.count == whole.listed.count - 1)
    }

    @Test func theSwitchIsKeptOnDiskAndInTheText() throws {
        let list = Self.off(["Up You Go", "Dragon's Tail"], in: .thompsonMaloney)
        let saved = try JSONDecoder().decode(HandSet.self, from: JSONEncoder().encode(list))
        #expect(saved == list && saved.countOn == 82)
        let read = try HandSet(text: list.text)
        #expect(read.hands.map(\.isOn) == list.hands.map(\.isOn))
        // A list with every hand on says nothing of switches, as before there were any.
        #expect(!HandSet.thompsonMaloney.text.contains("Switch"))
        let json = String(decoding: try JSONEncoder().encode(HandSet.thompsonMaloney.hands[0]), as: UTF8.self)
        #expect(!json.contains("\"off\""))
        #expect(throws: HandSet.TextProblem.self) { try HandSet(text: "Hand: A\nTiles: 7 different pairs any\nSwitch: maybe") }
    }

    @Test func aCopyOfAHandSwitchedOffIsOn() {
        var list = Self.off(["Up You Go"], in: .thompsonMaloney)
        let hand = list.hands.first { !$0.isOn }!
        let made = list.duplicate(hand.id)
        #expect(list.hands.first { $0.id == made }?.isOn == true)
        #expect(list.hands.first { $0.id == hand.id }?.isOn == false)
    }
}
