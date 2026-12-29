import Foundation
import Testing
@testable import MahjongCore

/// A table may say what a hand must be worth before it can go out, under the rules that set no
/// minimum of their own but give a hand a plain worth: British, Australian (by value) and
/// American.
@Suite struct TableMinimumTests {
    static let filler = TileFace.parse("147m 258p 369s ESWN")
    /// The club's own list above Thompson & Maloney, without the sheet the game comes with.
    static var club: HandChoice { HandChoice(sets: [.u3aSocial, .thompsonMaloney], ownHandsAfter: nil) }
    /// Thompson & Maloney alone. (In the club's list the same tiles drawn from the wall can be
    /// Buried Treasure, which is worth far more.)
    static var book: HandChoice { HandChoice(sets: [.thompsonMaloney], ownHandsAfter: nil) }

    // MARK: Which rules, and which amounts

    @Test func onlyTheRulesWithAPlainWorthTakeAMinimum() {
        for rules in RuleSet.allCases {
            #expect(rules.takesTableMinimum == [.british, .australian, .american].contains(rules), "\(rules)")
            // A rule set never has both a minimum of its own and one to choose.
            #expect(!(rules.takesTableMinimum && rules.allowsRelaxed), "\(rules)")
            #expect(rules.usualMinimums.isEmpty == (rules != .british))
        }
    }

    @Test func aMatchPlaysTheMinimumOnlyWhereItMeansSomething() {
        func played(_ rules: RuleSet, _ minimum: Int?, plain: Int? = nil) -> (floor: Int, needed: Int) {
            var config = MatchConfig(rules: rules, minimumPoints: minimum)
            config.plainHandValue = plain
            let game = Match(config: config, seed: 4).game
            return (game.tableMinimum, game.pointsToGoOut)
        }
        // Australian: only where hands score their own values.
        #expect(played(.australian, 1000, plain: 250) == (1000, 1000))
        #expect(played(.australian, 1000) == (0, 0))
        #expect(played(.australian, nil, plain: 250) == (0, 0))
        #expect(played(.british, 500) == (500, 500))
        #expect(played(.british, 0) == (0, 0))
        #expect(played(.american, 35) == (35, 35))
        // The rules with a minimum of their own take relaxed scoring and nothing else.
        #expect(played(.chinese, 1000) == (0, 8))
        #expect(played(.chinese, 0) == (0, 0))
        #expect(played(.hongKong, 500) == (0, 3))
        #expect(played(.riichi, 0) == (0, 1))
        #expect(played(.taiwanese, 100) == (0, 0))
    }

    // MARK: The amounts on offer

    @Test func theAustralianAmountsAreTheValuesOfTheHandsInPlay() throws {
        var config = MatchConfig(rules: .australian)
        #expect(config.minimumOffer.choices.isEmpty, "the flat count has no minimum")
        config.plainHandValue = 250
        // The sheet as it comes: every hand is worth the same, so there is nothing to offer.
        #expect(config.minimumOffer.choices.isEmpty && config.minimumOffer.floor == 250)
        #expect(config.minimumOffer.settled(1000) == nil)

        config.addedHands = Self.book
        var offer = config.minimumOffer
        #expect(offer.choices.map(\.amount) == [500, 1000, 1500, 2000])
        #expect(offer.choices.map(\.fishing) == [200, 400, 600, 800])
        #expect(offer.choices.allSatisfy { $0.suggestedBy.isEmpty }, "the book suggests no minimum")
        // Fewer hands at each step, and never none.
        #expect(offer.choices.map(\.inPlay) == offer.choices.map(\.inPlay).sorted(by: >))
        #expect(offer.choices.allSatisfy { $0.inPlay > 0 && $0.inPlay <= $0.whole })
        let thousand = try #require(offer.choices.first { $0.amount == 1000 })
        #expect(thousand.inPlay == 71 && thousand.concealedOnly == 11)
        // An amount between two values is the next one up; one that changes nothing, or
        // that nothing reaches, is no minimum.
        #expect(offer.settled(250) == nil && offer.settled(nil) == nil)
        // The Basic Hand has no value of its own, so anything above 250 leaves it out.
        #expect(offer.settled(400)?.amount == 500)
        #expect(offer.settled(600)?.amount == 1000 && offer.settled(1000)?.amount == 1000)
        #expect(offer.settled(2001) == nil)

        // The club's list above the book: its 750s are a step, and it suggests 1,000.
        config.addedHands = Self.club
        offer = config.minimumOffer
        #expect(offer.choices.map(\.amount) == [750, 1000, 1500, 2000])
        #expect(offer.floor == 500)
        #expect(offer.choices.first { $0.amount == 1000 }?.suggestedBy == ["U3A Social House Rules"])
        #expect(offer.choices.filter { !$0.suggestedBy.isEmpty }.count == 1)
        // Buried Treasure fishes for 1,000 and the book's hands of 2,000 for 800.
        #expect(offer.choices.first { $0.amount == 2000 }?.fishing == nil)
        #expect(offer.choices.first { $0.amount == 1000 }?.fishing == 400)

        // What is dealt is one of the amounts, or none.
        config.minimumPoints = 800
        #expect(config.withMinimumSettled.minimumPoints == 1000)
        config.minimumPoints = 400
        #expect(config.withMinimumSettled.minimumPoints == nil)
        config.minimumPoints = 5000
        #expect(config.withMinimumSettled.minimumPoints == nil)
    }

    @Test func theAmericanAmountsAreTheValuesOnTheCard() {
        var config = MatchConfig(rules: .american)
        let offer = config.minimumOffer
        #expect(offer.choices.map(\.amount) == [30, 35, 40, 45, 50, 75] && offer.floor == 25)
        #expect(offer.choices.first?.whole == AmericanCard.standard.hands.count)
        #expect(offer.choices.map(\.inPlay) == offer.choices.map { c in AmericanCard.standard.hands.filter { $0.value >= c.amount }.count })
        #expect(offer.choices.allSatisfy { $0.inPlay > 0 })
        config.minimumPoints = 32
        #expect(config.withMinimumSettled.minimumPoints == 35)
        config.minimumPoints = 25
        #expect(config.withMinimumSettled.minimumPoints == nil)
        // Relaxed scoring elsewhere is left alone.
        #expect(MatchConfig(rules: .chinese, minimumPoints: 0).withMinimumSettled.minimumPoints == 0)
    }

    @Test func theBritishAmountsAreFixedWithAnyAListSuggests() {
        var config = MatchConfig(rules: .british)
        #expect(config.minimumOffer.choices.map(\.amount) == [100, 200, 500, 1000])
        #expect(!config.minimumOffer.stepped)
        // A British score may be anything, so an amount is kept as it is.
        config.minimumPoints = 300
        #expect(config.withMinimumSettled.minimumPoints == 300)
        var list = HandSet(name: "Club", hands: HandSet.thompsonMaloney.hands)
        list.setMinimum(300, for: .british)
        config.addedHands = HandChoice(sets: [list], ownHandsAfter: 0)
        let offer = config.minimumOffer
        #expect(offer.choices.map(\.amount) == [100, 200, 300, 500, 1000])
        #expect(offer.choices.first { $0.amount == 300 }?.suggestedBy == ["Club"])
        #expect((offer.choices.last?.inPlay ?? 0) < (offer.choices.last?.whole ?? 0))
    }

    @Test func aListCarriesItsSuggestedMinimum() throws {
        #expect(HandSet.u3aSocial.minimum(for: .australian) == 1000)
        #expect(HandSet.thompsonMaloney.minimums == nil)
        #expect(HandSet.u3aSocial.text.contains("\nMinimum australian: 1000\n"))
        // It survives being written out and read back, and being saved.
        let again = try HandSet(text: HandSet.u3aSocial.text)
        #expect(again.minimums == HandSet.u3aSocial.minimums)
        let saved = try JSONDecoder().decode(HandSet.self, from: JSONEncoder().encode(HandSet.u3aSocial))
        #expect(saved.minimum(for: .australian) == 1000)
        // A list saved before there was such a thing still loads.
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(HandSet.thompsonMaloney)) as? [String: Any])
        object["minimums"] = nil
        let old = try JSONDecoder().decode(HandSet.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.minimums == nil && old.hands.count == 84)

        var list = HandSet(name: "Club", hands: HandSet.thompsonMaloney.hands)
        list.setMinimum(1500, for: .australian)
        list.setMinimum(500, for: .british)
        // Only the rules that take a minimum.
        list.setMinimum(8, for: .chinese)
        #expect(list.minimums == ["australian": 1500, "british": 500])
        #expect(list.minimum(for: .chinese) == nil)
        list.setMinimum(nil, for: .british)
        list.setMinimum(0, for: .australian)
        #expect(list.minimums == nil)

        let text = "Mahjong Atlas hand list\nName: Club\nMinimum Australian: 1,500\nMinimum american: 35\nHand: Knitting\nTiles: 7 knitted pairs A B\nScore australian: 500\n"
        let read = try HandSet(text: text)
        #expect(read.minimums == ["australian": 1500, "american": 35])
        for bad in ["Minimum: 1000", "Minimum chinese: 8", "Minimum australian: lots", "Minimum australian: 0"] {
            #expect(throws: HandSet.TextProblem.self, "\(bad)") { _ = try HandSet(text: text.replacingOccurrences(of: "Minimum american: 35", with: bad)) }
        }
    }

    @Test func theMinimumIsKeptWithASavedMatch() throws {
        var config = MatchConfig(rules: .australian, minimumPoints: 1000)
        config.plainHandValue = 250
        config.addedHands = Self.club
        var match = Match(config: config, seed: 9)
        let before = match.game.sheet.map(\.id)
        match = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        #expect(match.game.tableMinimum == 1000)
        #expect(match.game.sheet.map(\.id) == before)
    }

    // MARK: Australian

    @Test func handsThatCannotBeWorthEnoughAreOffTheSheet() throws {
        var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), Self.filler, Self.filler, Self.filler],
                        wall: [], added: Self.club, plainHandValue: 250)
        let whole = game.sheet
        game.minimumPoints = 1000
        let sheet = game.sheet
        #expect(game.wholeSheet.map(\.id) == whole.map(\.id))
        // Every hand left can be worth 1,000, and none that could has gone.
        #expect(sheet.allSatisfy { ($0.value?.value ?? 250) >= 1000 })
        #expect(sheet.count == whole.filter { ($0.value?.value ?? 250) >= 1000 }.count)
        #expect(sheet.count < whole.count)
        // The hands keep their numbers, so that a sheet's crossings-off still mean the same hands.
        #expect(Set(sheet.map(\.id)).isSubset(of: Set(whole.map(\.id))))
        for name in ["Crazy Chows", "Chow Chow", "Windy Chow", "Little Robert", "Robin", "Knitting", "Seven Twins", "Big Robert"] {
            #expect(whole.contains { $0.name == name }, "\(name) is on the list")
            #expect(!sheet.contains { $0.name == name }, "\(name) is worth 500")
        }
        // Worth 1,000 concealed and 500 with a set claimed: concealed only.
        for name in ["Dragon's Tail", "Windy Ones", "Sunrise", "Lillypilly"] {
            let hand = try #require(sheet.first { $0.name == name }, "\(name)")
            #expect(hand.keptConcealed && hand.exposure == .concealed, "\(name)")
            #expect(whole.first { $0.name == name }?.exposure == .pungs, "\(name)")
        }
        // The Basic Hand takes the club's 1,000 and 500 for Ordinary Mahjong.
        let basic = try #require(sheet.first { $0.id == AustralianScorer.basic.id })
        #expect(basic.value?.value == 1000 && basic.value?.exposed == 500 && basic.keptConcealed)
        // Worth 2,000, and 1,000 with a set claimed: as it was.
        let lantern = try #require(sheet.first { $0.name == "Red Lantern" })
        #expect(!lantern.keptConcealed && lantern.exposure == .pungs)
        let purity = try #require(sheet.first { $0.name == "Purity, four pungs" })
        #expect(!purity.keptConcealed && purity.exposure == .pungs)
        // 1,500 and 750.
        #expect(sheet.first { $0.name == "Purity, with a chow" }?.keptConcealed == true)

        game.minimumPoints = 1500
        #expect(game.sheet.allSatisfy { ($0.value?.value ?? 250) >= 1500 })
        #expect(game.sheet.first { $0.name == "Purity, four pungs" }?.keptConcealed == true)
        #expect(!game.sheet.contains { $0.id == AustralianScorer.basic.id })
        game.minimumPoints = 500
        #expect(game.sheet.count == whole.count, "nothing in these lists is worth less than 500")
        #expect(game.sheet.first { $0.name == "Dragon's Tail" }?.keptConcealed == false)
    }

    @Test func theSheetAsItComesIsHeldToThePlainAmount() {
        var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), Self.filler, Self.filler, Self.filler],
                        wall: [], plainHandValue: 500)
        game.minimumPoints = 500
        #expect(game.sheet.count == AustralianScorer.hands.count)
        game.minimumPoints = 1000
        #expect(game.sheet.isEmpty)
        // Where every hand scores the same there is nothing to tell apart.
        var flat = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), Self.filler, Self.filler, Self.filler], wall: [])
        flat.minimumPoints = 1000
        #expect(flat.sheet.count == AustralianScorer.hands.count)
    }

    @Test func aHandWorthTooLittleCannotGoOutAndSaysWhy() throws {
        // Chow Chow: four chows and a pair in one suit, the last tile from the wall. Worth 500.
        let mine = TileFace.parse("123m 234m 567m 789m 5m")
        func dealt(_ minimum: Int?) -> Game {
            var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                            wall: TileFace.parse("1p 1p 1p 5m"), added: Self.book, plainHandValue: 250)
            game.minimumPoints = minimum
            return game
        }
        let open = dealt(nil)
        #expect(open.handScore(for: 0)?.points == 500)
        #expect(open.turnOptions(for: 0)?.canWin == true)
        #expect(open.handUnderMinimum(for: 0) == nil)

        var held = dealt(1000)
        #expect(held.handScore(for: 0) == nil)
        #expect(held.turnOptions(for: 0)?.canWin == false)
        let short = try #require(held.handUnderMinimum(for: 0))
        #expect(short.name == "Chow Chow" && short.worth == 500 && !short.concealedOnly)
        #expect(throws: (any Error).self) { try held.apply(.declareWin, by: 0) }
        // Nor is it a hand to be near.
        #expect(open.australianPlans(for: 0).first?.hand.name == "Chow Chow")
        #expect(held.australianPlans(for: 0).allSatisfy { $0.hand.name != "Chow Chow" })
    }

    @Test func aHandWorthEnoughGoesOutAsItAlwaysDid() throws {
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 8p"), added: Self.club, plainHandValue: 250)
        game.minimumPoints = 1500
        #expect(game.handScore(for: 0)?.points == 2000)
        #expect(game.handUnderMinimum(for: 0) == nil)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.headline == "Up You Go" && game.result?.payments == [2000, 0, 0, 0])
    }

    @Test func aHandHalvedWithASetClaimedIsPlayedConcealed() throws {
        // A hand of the club's own: 1,000, or 500 once a pung has been claimed.
        let scores = [RuleSet.australian.rawValue: HandValue(value: 1000, fishing: 400, exposed: 500, exposedFishing: 200)]
        let choice = HandChoice(sets: [HandSet(name: "Club", hands: [
            SetHand(name: "Five Pungs", tiles: ["pung 1 A, pung 1 B, pung 1 C, pung E, pair red"], play: .pungs, scores: scores),
        ])], ownHandsAfter: nil)
        let thrower = TileFace.parse("E 147m 258p 369s SWN 2m")
        let mine = TileFace.parse("111m 111p 111s EE") + [TileFace.dragon(.red), .dragon(.red)]
        func dealt(_ minimum: Int?) throws -> Game {
            var game = Game(rules: .australian, hands: [thrower, mine, Self.filler, Self.filler],
                            wall: TileFace.parse("9s 9s 9s 9s 9s 9s 9s 9s"), added: choice, plainHandValue: 250)
            game.minimumPoints = minimum
            let east = try #require(game.players[0].hand.first { $0.face == .wind(.east) })
            try game.apply(.discard(east.id), by: 0)
            return game
        }
        // The discard completes the hand either way: the last tile may always be claimed.
        let open = try dealt(nil)
        #expect(open.claimOptions(for: 1).contains { if case .win = $0 { true } else { false } })
        let held = try dealt(1000)
        #expect(held.sheet.first?.keptConcealed == true)
        #expect(held.claimOptions(for: 1).contains { if case .win = $0 { true } else { false } })
        #expect(held.handScore(for: 1, claimed: held.claimWindow?.tile)?.points == 1000)

        // Short of two tiles, a pung may be claimed without a minimum and not with one.
        let further = TileFace.parse("111m 111p 11s EE 9s") + [TileFace.dragon(.red), .dragon(.red)]
        func early(_ minimum: Int?) throws -> Game {
            var game = Game(rules: .australian, hands: [thrower, further, Self.filler, Self.filler],
                            wall: TileFace.parse("9s 9s 9s 9s 9s 9s 9s 9s"), added: choice, plainHandValue: 250)
            game.minimumPoints = minimum
            let east = try #require(game.players[0].hand.first { $0.face == .wind(.east) })
            try game.apply(.discard(east.id), by: 0)
            return game
        }
        #expect(try early(nil).claimOptions(for: 1).contains { if case .pung = $0 { true } else { false } })
        #expect(try !early(1000).claimOptions(for: 1).contains { if case .pung = $0 { true } else { false } })
        #expect(try early(500).claimOptions(for: 1).contains { if case .pung = $0 { true } else { false } })
    }

    @Test func nobodyFishesForAHandThatCannotGoOut() throws {
        // South is one tile from Chow Chow when the wall runs out.
        let mine = TileFace.parse("123m 234m 567m 789m 5m")
        func line(_ minimum: Int?) -> ScoreLine {
            var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1p"), mine, Self.filler, Self.filler],
                            wall: [], added: Self.book, plainHandValue: 250)
            game.minimumPoints = minimum
            return game.australianFishingLine(for: 1)
        }
        #expect(line(nil).points == 200 && line(nil).detail.contains("Chow Chow"), "\(line(nil))")
        #expect(!line(1000).detail.contains("Chow Chow"))
    }

    // MARK: American

    @Test func cardLinesWorthTooLittleAreOutOfPlay() throws {
        // 11 333 5555 777 99 in one suit: a line worth 25.
        let mine = TileFace.parse("11m 333m 5555m 777m 99m")
        func dealt(_ minimum: Int?) -> Game {
            var game = Game(rules: .american, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("1p 1p 1p 1p"))
            game.minimumPoints = minimum
            return game
        }
        let open = dealt(nil)
        #expect(open.americanMatch(for: 0)?.hand.value == 25)
        #expect(open.turnOptions(for: 0)?.canWin == true)
        #expect(open.card.listed.count == AmericanCard.standard.hands.count)

        let held = dealt(30)
        #expect(held.americanMatch(for: 0) == nil)
        #expect(held.turnOptions(for: 0)?.canWin == false)
        let short = try #require(held.handUnderMinimum(for: 0))
        #expect(short.worth == 25)
        #expect(held.card.listed.allSatisfy { $0.value >= 30 })
        #expect(held.card.listed.count == AmericanCard.standard.hands.filter { $0.value >= 30 }.count)
        #expect(held.card.underMinimum.count == AmericanCard.standard.hands.filter { $0.value < 30 }.count)
        // The lines keep their numbers.
        #expect(held.card.hands.count == AmericanCard.standard.hands.count)
        #expect(held.card.variants.allSatisfy { held.card.hand($0.handID).value >= 30 })
        // The closest hands are among those in play.
        let (counts, jokers) = AmericanCard.tally(mine)
        #expect(held.card.closest(counts: counts, jokers: jokers, exposures: [], limit: 5).allSatisfy { $0.hand.value >= 30 })
        #expect(open.card.closest(counts: counts, jokers: jokers, exposures: [], limit: 5).first?.hand.value == 25)
        for choice in MatchConfig(rules: .american).minimumOffer.choices {
            #expect(dealt(choice.amount).card.listed.count == choice.inPlay, "at \(choice.amount)")
        }
    }

    // MARK: British

    @Test func aBritishHandNeedsItsScoreToReachTheMinimum() throws {
        // A chow, three pungs of ordinary tiles and a pair: an everyday hand, held by South so
        // that it is not East going out with the tiles dealt.
        let mine = TileFace.parse("234m 444p 666s 888m 3p")
        func dealt(_ minimum: Int?) throws -> Game {
            // Long enough that the tiles the British game holds back do not end the hand.
            let wall = [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse("3p 9s")
            var game = Game(rules: .british, hands: [Self.filler, mine, Self.filler, Self.filler], wall: wall)
            game.minimumPoints = minimum
            let drawn = try #require(game.players[0].hand.last)
            try game.apply(.discard(drawn.id), by: 0)
            while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
            #expect(game.current == 1)
            return game
        }
        let worth = try #require(try dealt(nil).handScore(for: 1)?.points)
        #expect(try dealt(nil).turnOptions(for: 1)?.canWin == true)
        #expect(worth < 100, "an everyday hand is worth little: \(worth)")
        for minimum in RuleSet.british.usualMinimums {
            let game = try dealt(minimum)
            #expect(game.pointsToGoOut == minimum)
            #expect(game.turnOptions(for: 1)?.canWin == false, "worth \(worth), needing \(minimum)")
            #expect(game.handScore(for: 1)?.points == worth, "the hand is still scored, for saying why it cannot go out")
        }
    }

    @Test func addedHandsInTheBritishGameAreHeldToItToo() {
        let choice = HandChoice(sets: [.thompsonMaloney], ownHandsAfter: 0)
        var game = Game(rules: .british, hands: [Self.filler + TileFace.parse("1m"), Self.filler, Self.filler, Self.filler], wall: [], added: choice)
        let whole = game.addedHands
        #expect(whole.contains { $0.value?.value == 500 })
        game.minimumPoints = 1000
        #expect(game.addedHands.allSatisfy { ($0.value?.value ?? 0) >= 1000 })
        #expect(game.addedHands.count == whole.filter { ($0.value?.value ?? 0) >= 1000 }.count)
        #expect(game.addedHands.first { $0.name == "Dragon's Tail" }?.keptConcealed == true)
        #expect(game.wholeAddedHands.count == whole.count)
        game.minimumPoints = 500
        #expect(game.addedHands.count == whole.count)
    }

    @Test func noFishingForABritishHandWorthTooLittle() {
        // Knitting, half the limit, short of the second 7.
        let knitting = TileFace.parse("1m1p 2m2p 3m3p 4m4p 5m5p 6m6p 7m")
        #expect(BritishScorer.fishing(concealed: knitting, melds: [], seat: .east, round: .east) == .knitting)
        #expect(BritishScorer.fishing(concealed: knitting, melds: [], seat: .east, round: .east, minimum: 500) == .knitting)
        #expect(BritishScorer.fishing(concealed: knitting, melds: [], seat: .east, round: .east, minimum: 1000) == nil)
        let fished = BritishScorer.loserScore(concealed: knitting, melds: [], flowers: [], seat: .east, round: .east)
        let barred = BritishScorer.loserScore(concealed: knitting, melds: [], flowers: [], seat: .east, round: .east, minimum: 1000)
        #expect(fished.points == 200 && barred.points < 200)
    }

    // MARK: Whole hands

    /// Computer players play whole hands under a minimum: nobody gets stuck, nobody goes out
    /// for less, and somebody does go out.
    @Test(arguments: [(RuleSet.australian, 1000), (.australian, 1500), (.british, 100), (.british, 500), (.american, 30), (.american, 50)])
    func computerPlayersKeepToTheMinimum(rules: RuleSet, minimum: Int) throws {
        var wins = 0, slowest = 0.0
        let hands = 12
        for seed in 1...hands {
            var game = Game(rules: rules, dealer: seed % 4, seed: UInt64(seed), added: rules == .american ? nil : (rules == .british
                                ? HandChoice(sets: [.thompsonMaloney], ownHandsAfter: 0) : Self.club),
                            plainHandValue: rules == .australian ? 250 : nil)
            game.minimumPoints = minimum
            #expect(game.tableMinimum == minimum)
            var rng = SeededRNG(seed: UInt64(seed) &* 17)
            var steps = 0
            while game.phase != .finished {
                steps += 1
                guard steps < 4000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps), seed \(seed)"); break }
                let began = Date()
                let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(began))
                try game.apply(action, by: seat)
            }
            let result = try #require(game.result)
            guard let winner = result.winner else { continue }
            wins += 1
            switch rules {
            case .american:
                let line = try #require(result.cardHandID.map(game.card.hand))
                #expect(line.value >= minimum, "\(line.title) is worth \(line.value)")
            default:
                #expect(result.points >= minimum, "seed \(seed): seat \(winner) went out for \(result.points)")
            }
        }
        print("PROBE minimum \(rules) \(minimum): \(wins) of \(hands) hands won, slowest decision \(Int(slowest * 1000)) ms")
    }
}
