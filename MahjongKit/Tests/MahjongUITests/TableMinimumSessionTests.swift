import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

/// What the player is told and shown where the table said what a hand must be worth to go out.
@Suite struct TableMinimumSessionTests {
    static let filler = TileFace.parse("147m 258p 369s ESWN")

    @MainActor private func session(_ config: MatchConfig, game: Game) -> GameSession {
        var match = Match(config: config, seed: 3)
        var game = game
        game.minimumPoints = config.playedMinimum
        match.game = game
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.sound = false
        return GameSession(match: match, settings: settings, persists: false)
    }

    @Test @MainActor func aHandLeftOutForItsWorthIsExplained() {
        var config = MatchConfig(rules: .australian, minimumPoints: 1000)
        config.plainHandValue = 250
        config.addedHands = HandChoice(sets: [.thompsonMaloney], ownHandsAfter: nil)
        // Chow Chow, worth 500, completed from the wall.
        let game = Game(rules: .australian, hands: [TileFace.parse("123m 234m 567m 789m 5m"), Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p 5m"), added: config.addedHands, plainHandValue: 250)
        let s = session(config, game: game)
        #expect(s.game.tableMinimum == 1000)
        #expect(!s.turnOptions.canWin)
        let said = s.shortfall ?? ""
        #expect(said.contains("Chow Chow") && said.contains("500") && said.contains("1,000"), "\(said)")
        s.stop()

        // Without the minimum the same tiles go out, and there is nothing to explain.
        config.minimumPoints = nil
        let open = session(config, game: game)
        #expect(open.turnOptions.canWin && open.shortfall == nil)
        open.stop()
    }

    @Test @MainActor func aCardLineLeftOffForItsWorthIsExplained() {
        let config = MatchConfig(rules: .american, charleston: false, minimumPoints: 30)
        let game = Game(rules: .american, hands: [TileFace.parse("11m 333m 5555m 777m 99m"), Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p 1p"))
        let s = session(config, game: game)
        #expect(s.game.tableMinimum == 30)
        #expect(!s.turnOptions.canWin)
        let said = s.shortfall ?? ""
        #expect(said.contains("25") && said.contains("30"), "\(said)")
        s.stop()
    }

    @Test func winningHandsSaysWhatAHandNeeds() {
        var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), Self.filler, Self.filler, Self.filler], wall: [],
                        added: HandChoice(sets: [.u3aSocial, .thompsonMaloney], ownHandsAfter: nil), plainHandValue: 250)
        game.minimumPoints = 1000
        let left = game.wholeSheet.count - game.sheet.count
        let rows = ScoringRow.australian(crossed: [], sheet: game.sheet, plain: 250, minimum: game.tableMinimum, leftOut: left)
        let first = rows[0]
        #expect(first.name == "To go out" && first.valueText == "1,000")
        #expect(first.summary.contains("\(left) hands worth less"))
        #expect(!rows.contains { $0.name == "Crazy Chows" })
        // A hand played concealed shows the one amount, and says why.
        let tail = rows.first { $0.name == "Dragon's Tail" }
        #expect(tail?.valueText == "1000" && tail?.summary.contains("played concealed") == true)
        let lantern = rows.first { $0.name == "Red Lantern" }
        #expect(lantern?.valueText == "2000 / 1000" && lantern?.summary.contains("played concealed") == false)
        // With no minimum the screen is as it was.
        let usual = ScoringRow.australian(crossed: [], sheet: game.wholeSheet, plain: 250)
        #expect(usual[0].name == "Mahjong" && usual.contains { $0.name == "Crazy Chows" })
    }

    @Test func theHelpSaysHowTheMinimumIsRead() throws {
        for id in ["british", "australian", "american-scoring"] {
            let topic = try #require(HelpTopic.all.first { $0.id == id })
            let section = try #require(topic.sections.first { $0.heading == "A minimum to go out" }, "\(id)")
            #expect(section.body.joined().contains("A hand needs at least"))
            #expect((section.body + section.bullets).joined().contains("list"), "\(id) says a list may suggest an amount")
        }
        // The amounts the help names are the ones New Game offers.
        let british = try #require(HelpTopic.all.first { $0.id == "british" }?.sections.first { $0.heading == "A minimum to go out" })
        for amount in RuleSet.british.usualMinimums { #expect(british.body.joined().contains(amount.formatted())) }
        let card = try #require(HelpTopic.all.first { $0.id == "american-scoring" }?.sections.first { $0.heading == "A minimum to go out" })
        for choice in MatchConfig(rules: .american).minimumOffer.choices { #expect(card.body.joined().contains("\(choice.amount)"), "\(choice.amount)") }
        var book = MatchConfig(rules: .australian)
        book.plainHandValue = 250
        book.addedHands = HandChoice(sets: [.thompsonMaloney], ownHandsAfter: nil)
        let sheet = try #require(HelpTopic.all.first { $0.id == "australian" }?.sections.first { $0.heading == "A minimum to go out" })
        #expect(sheet.body.joined().contains(book.minimumOffer.choices.map { $0.amount.formatted() }.dropLast().joined(separator: ", ")))
        // The list's own line of text is described where lists are passed on.
        let lists = try #require(HelpTopic.all.first { $0.id == "hand-lists" })
        #expect(lists.sections.contains { $0.bullets.contains { $0.contains("Minimum australian: 1000") } })
    }
}
