import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

/// The words on the breakdown and on Review the Play.
@MainActor @Suite struct ReviewTextTests {
    private let seats = Seats(names: ["Ann", "Mei", "Arthur", "Sofia"], seat: 0)

    @Test func theStepsOfAHandAreToldWithNamesAndCapitals() {
        #expect(seats.telling(["@0 discarded 1 Dots.", "@1 drew 2 Dots."]) == "You discarded 1 Dots. Mei drew 2 Dots.")
        #expect(seats.telling(["@2 went out on 4 Characters, discarded by @0."]) == "Arthur went out on 4 Characters, discarded by you.")
        #expect(seats.telling(["The wall ran out."]) == "The wall ran out.")
        #expect(seats.telling(["Everyone named the suit they give up: Dots for @0, Bamboo for @3."])
                == "Everyone named the suit they give up: Dots for you, Bamboo for Sofia.")
    }

    @Test func theHandsATileCountIsClosestToAreListedInASentence() {
        #expect(NearLine.sentence([NearHand(name: "Half Flush", away: 3)]) == "Closest to Half Flush (3 away).")
        #expect(NearLine.sentence([NearHand(name: "Half Flush", away: 3), NearHand(name: "All Pungs", away: 4), NearHand(name: "Seven Pairs", away: 0)])
                == "Closest to Half Flush (3 away), All Pungs (4 away) and Seven Pairs (complete).")
        // A plain complete hand is what the count of tiles already speaks of, so it is not named again.
        #expect(NearLine([NearHand(name: "Any complete hand", away: 2)], rules: .indian) == nil)
        #expect(NearLine([NearHand(name: "Any complete hand", away: 2), NearHand(name: "All Pungs", away: 3)], rules: .chinese)?.hands.map(\.name) == ["All Pungs"])
        #expect(NearLine([], rules: .chinese) == nil)
    }

    @Test func howFarAHandWasIsSaidInTheRulesOwnWords() {
        #expect(SheetCard.distance(1, rules: .chinese) == "One tile from a complete hand.")
        #expect(SheetCard.distance(3, rules: .riichi) == "3 tiles from a complete hand.")
        #expect(SheetCard.distance(4, rules: .american) == "4 tiles from a hand on the card.")
        #expect(SheetCard.distance(2, rules: .australian) == "2 tiles from a hand on the sheet.")
        #expect(ReviewView.standing(out: true, ready: true, away: 1) == "Went out")
        #expect(ReviewView.standing(out: false, ready: true, away: 1) == "Ready")
        #expect(ReviewView.standing(out: false, ready: false, away: 4) == "4 away")
        #expect(ReviewView.standing(out: false, ready: false, away: nil) == "No hand in reach")
        #expect(ReviewView.wall(1) == "1 tile left to draw" && ReviewView.wall(40) == "40 tiles left to draw")
    }

    @Test(arguments: RuleSet.allCases)
    func theNoteUnderABreakdownFitsTwoLinesOnTheMac(_ rules: RuleSet) {
        // A Mac list cuts a footer off after two lines, which hold about 180 characters.
        #expect(BreakdownView.method(rules).count <= 180, "\(rules): \(BreakdownView.method(rules).count) characters")
        if RuleSet.countsHeld.contains(rules) {
            #expect(BreakdownView.method(rules).contains("finished sets"))
            #expect(!BreakdownView.finishedParts(rules).isEmpty)
        }
        // Only the rules with tiles set aside that count at the end speak of them.
        #expect(BreakdownView.finishedParts(.riichi) == "finished sets")
        #expect(BreakdownView.finishedParts(.chinese) == "finished sets or flowers")
    }

    @Test func helpSaysWhatThePartialCountAndTheReviewDoAndDoNot() throws {
        let topic = try #require(HelpTopic.all.first { $0.id == "controls" })
        let after = try #require(topic.sections.first { $0.heading == "After a hand" })
        let text = after.bullets.joined(separator: " ")
        for rules in RuleSet.countsHeld {
            let name = rules == .chinese ? "Chinese Official" : rules == .hongKong ? "Hong Kong" : rules.rawValue.capitalized
            #expect(text.localizedCaseInsensitiveContains(name), "the help should say \(name) has a partial count")
        }
        #expect(text.contains("Review the Play"))
        #expect(text.contains("It does not judge a discard"))
        #expect(text.contains("A hand finished in an earlier version has no Review the Play."))
        #expect(text.contains("Ura dora are not counted"))
        #expect(!text.contains("not counted this way yet"))
    }
}
