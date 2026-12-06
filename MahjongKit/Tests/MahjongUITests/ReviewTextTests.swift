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

    // MARK: Room on the Mac and the iPad

    @Test func aTallWindowShowsThePlayersInOneColumnAndAWideOneInTwo() throws {
        // The Mac's window as it first opens, and the smallest it can be made: two side by side.
        for window in [CGSize(width: 1240, height: 792), CGSize(width: 900, height: 620)] {
            let most = try #require(SheetRoom.most(in: window))
            let width = SheetRoom.mac.width(most: most)
            #expect(ReviewView.columns(width: width, small: false) == 2, "a \(window) window should show two players side by side")
            #expect(width <= window.width - 40)
        }
        // Tall enough for all four, one above the other.
        let tall = try #require(SheetRoom.most(in: CGSize(width: 1240, height: 1000)))
        #expect(SheetRoom.mac.width(most: tall) == 560)
        #expect(ReviewView.columns(width: 560, small: false) == 1)

        // An iPad held upright has the height for one column; on its side, the width for two,
        // whichever size of tile the sheet turns out to show.
        let upright = try #require(SheetRoom.most(in: CGSize(width: 820, height: 1128)))
        #expect(SheetRoom.pad.width(most: upright) == 580)
        for side in [CGSize(width: 1180, height: 768), CGSize(width: 1133, height: 692)] {
            let most = try #require(SheetRoom.most(in: side))
            let width = SheetRoom.pad.width(most: most)
            #expect(ReviewView.columns(width: width, small: true) == 2)
            #expect(ReviewView.columns(width: width, small: false) == 2)
            #expect(width <= side.width - 40)
        }

        // An iPhone's sheet is not resized, and nothing is decided before the window is measured.
        #expect(SheetRoom.most(in: .zero) == nil)
        #expect(SheetRoom.pad.usual(in: .zero) == nil)
        // On its side an iPhone is wide enough for two columns of its smaller tiles; upright it is not.
        #expect(ReviewView.columns(width: 734, small: true) == 2)
        #expect(ReviewView.columns(width: 440, small: true) == 1)
        #expect(ReviewView.columns(width: 580, small: true) == 1, "the usual sheet on an iPad keeps one column")
    }

    @Test func theSheetTakesTheHeightThePageNeedsAsFarAsTheWindowAllows() throws {
        let room = SheetRoom.mac
        let most = try #require(SheetRoom.most(in: CGSize(width: 1240, height: 792)))
        // The page measured itself at the old width: the sheet widens first, at the usual height.
        #expect(room.size(for: SheetWish(width: 560, height: 811), most: most) == CGSize(width: 1080, height: 640))
        // Measured at the new width, it gets what it asks for,
        #expect(room.size(for: SheetWish(width: 1080, height: 566), most: most) == CGSize(width: 1080, height: 566))
        // but never more than fits inside the window, nor less than a sheet's usual least.
        #expect(room.size(for: SheetWish(width: 1080, height: 900), most: most) == CGSize(width: 1080, height: 752))
        #expect(room.size(for: SheetWish(width: 1080, height: 300), most: most) == CGSize(width: 1080, height: 520))

        // An iPad upright: the usual width, and the height for all four players.
        let upright = try #require(SheetRoom.most(in: CGSize(width: 820, height: 1128)))
        #expect(SheetRoom.pad.size(for: SheetWish(width: 580, height: 712), most: upright) == CGSize(width: 580, height: 712))
        // The usual size of a sheet is cut down to a window too small for it.
        #expect(SheetRoom.pad.usual(in: CGSize(width: 1133, height: 692)) == CGSize(width: 580, height: 640))
        #expect(SheetRoom.pad.usual(in: CGSize(width: 600, height: 600)) == CGSize(width: 560, height: 560))
    }

    @Test func theRoomAskedForIsTheTallestStepSeenInThatLayout() {
        var fit = ReviewView.Fit()
        fit.take(CGSize(width: 1080, height: 400), columns: 2)
        fit.take(CGSize(width: 1080, height: 430), columns: 2)
        fit.take(CGSize(width: 1080, height: 410), columns: 2)
        #expect(fit.tallest == 430, "a shorter step should not shrink the sheet again")
        // At another width the players are laid out afresh, so the count starts again.
        fit.take(CGSize(width: 560, height: 700), columns: 1)
        #expect(fit.tallest == 700)
        // As it does when the same width goes from one column to two: the sheet widens a
        // moment before the players are set side by side.
        fit.take(CGSize(width: 1080, height: 720), columns: 1)
        fit.take(CGSize(width: 1080, height: 405), columns: 2)
        #expect(fit.tallest == 405)
    }
}
