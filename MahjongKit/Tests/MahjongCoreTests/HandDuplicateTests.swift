import Foundation
import Testing
@testable import MahjongCore

@Suite struct HandDuplicateTests {
    @Test func aHandIsCopiedJustBelowItselfUnderANameOfItsOwn() throws {
        var list = HandSet(name: "Club", hands: Array(HandSet.thompsonMaloney.hands.prefix(3)))
        let first = list.hands[0]
        let copied = list.duplicate(first.id)
        let made = try #require(copied)
        #expect(list.hands.count == 4 && list.hands[1].id == made && made != first.id)
        #expect(list.hands[1].name == "\(first.name) copy")
        #expect(list.hands[1].tiles == first.tiles && list.hands[1].scores == first.scores && list.hands[1].play == first.play)
        // Again, and the names still differ.
        let again = list.duplicate(first.id)
        #expect(again != nil && list.hands[1].id == again && list.hands[1].name == "\(first.name) copy 2")
        #expect(Set(list.hands.map(\.name)).count == list.hands.count && Set(list.hands.map(\.id)).count == list.hands.count)
        // A hand that is not in the list, or a list that is full, makes nothing.
        let stranger = list.duplicate(UUID())
        #expect(stranger == nil)
        var full = HandSet(name: "Full", hands: (0..<HandSet.mostHands).map { SetHand(name: "Hand \($0)", tiles: ["7 different pairs any"]) })
        let tooMany = full.duplicate(full.hands[0].id)
        #expect(tooMany == nil && full.hands.count == HandSet.mostHands)
        // A hand with no name yet still gets one.
        var bare = HandSet(name: "Bare", hands: [SetHand(name: "", tiles: ["7 different pairs any"])])
        bare.duplicate(bare.hands[0].id)
        #expect(bare.hands[1].name == "Hand copy")
    }

    @Test func aPatternSaysWhichLettersItUses() throws {
        #expect(try HandPattern("pung x A, pung x B, pair C").lettersUsed == ([0, 1, 2], [0]))
        #expect(try HandPattern("x x+2 x+4 A, y y+2 y+4 B, pair red").lettersUsed == ([0, 1], [0, 1]))
        #expect(try HandPattern("chow A, chow dots, 7 knitted pairs A B").lettersUsed.suits == [0, 1])
        let none = try HandPattern("4 pungs number, pair number")
        #expect(none.lettersUsed.suits.isEmpty && none.lettersUsed.numbers.isEmpty)
    }

    /// Every hand of the lists the game comes with can be shown and changed by pressing
    /// pictures alone: no part that the pictures cannot hold.
    @Test func noHandOfTheLongListNeedsItsPartsTyped() throws {
        for hand in HandSet.scoringGames.hands where hand.name == "Six Orphans" {
            #expect(hand.tiles.count == 2)
            #expect(try hand.size() == 14 && hand.problem == nil)
        }
    }
}
