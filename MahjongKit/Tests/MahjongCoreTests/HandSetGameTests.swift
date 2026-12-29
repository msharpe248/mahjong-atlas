import Foundation
import Testing
@testable import MahjongCore

@Suite struct BuiltInSetTests {
    @Test func everyHandOfTheSetCanBePlayed() throws {
        let set = HandSet.thompsonMaloney
        #expect(set.hands.count == 84)
        #expect(Set(set.hands.map(\.name)).count == set.hands.count)
        #expect(Set(set.hands.map(\.id)).count == set.hands.count)
        for hand in set.hands {
            #expect(hand.problem == nil, "\(hand.name): \(hand.problem ?? "")")
            #expect(try hand.size() == 14, "\(hand.name)")
            #expect(!hand.words.isEmpty)
            let a = try #require(hand.value(for: .australian))
            #expect([500, 1000, 1500, 2000].contains(a.value) && a.fishing == a.value * 2 / 5, "\(hand.name)")
            #expect(hand.value(for: .british)?.value == min(a.value, 1000), "\(hand.name)")
        }
        #expect(set.rules == [.british, .australian])
        #expect(set.isBuiltIn)
        // It survives being written out and read back.
        let again = try HandSet(text: set.text)
        #expect(again.hands.map(\.tiles) == set.hands.map(\.tiles))
        #expect(again.hands.map(\.scores) == set.hands.map(\.scores))
        #expect(again.hands.map(\.fromTheWall) == set.hands.map(\.fromTheWall))
    }

    @Test func theAustralianSheetIsAListOfItsOwnHands() throws {
        let list = HandSet.australianSheet
        let own = AustralianScorer.hands
        #expect(list.isBuiltIn && list.isGamesOwn && !HandSet.thompsonMaloney.isGamesOwn)
        #expect(list.hands.map(\.name) == own.map(\.name))
        #expect(Set(list.hands.map(\.id)).count == own.count)
        #expect(list.rules == [.australian])
        for (hand, builtIn) in zip(list.hands, own) {
            #expect(hand.problem == nil, "\(hand.name)")
            #expect(hand.note == builtIn.text)
            #expect((hand.play == .concealed) == (builtIn.exposure == .concealed), "\(hand.name)")
            #expect((hand.play == .pungs) == (builtIn.exposure == .pungs), "\(hand.name)")
            // The sheet gives no hand a value of its own.
            #expect(hand.value(for: .australian) == HandValue(value: 0))
        }
        // As text, a hand with no value of its own says so, and reads back the same.
        #expect(list.text.contains("Score australian: plain"))
        let again = try HandSet(text: list.text)
        #expect(again.hands.map(\.tiles) == list.hands.map(\.tiles))
        #expect(again.hands.map(\.scores) == list.hands.map(\.scores))
        #expect(again.hands.map(\.play) == list.hands.map(\.play))
    }

    @Test func aCopyOfTheSheetPlaysAsTheSheetDoes() throws {
        var copy = HandSet(name: "My sheet", hands: HandSet.australianSheet.hands)
        copy.hands.removeAll { $0.name == "Knitting" }
        // On its own: every hand but the one taken off, and the Basic Hand still the game's own.
        let alone = HandChoice(sets: [copy], ownHandsAfter: nil).played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(alone.hands.count == AustralianScorer.hands.count - 1)
        #expect(alone.hands.first?.id == AustralianScorer.basic.id && alone.hands.first?.exposure == .basic)
        #expect(!alone.hands.contains { $0.name == "Knitting" })
        #expect(alone.added.count == AustralianScorer.hands.count - 2)
        #expect(alone.added.allSatisfy { $0.value == nil })
        #expect(alone.leftOut.map(\.name) == ["Basic Hand"])
        // Above the sheet's own hands: the copy's hands stand, and the one taken off comes from the sheet.
        let both = HandChoice(sets: [copy], ownHandsAfter: 1).played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(both.hands.count == AustralianScorer.hands.count)
        #expect(both.hands.filter(\.isBuiltIn).map(\.name) == ["Basic Hand", "Knitting"])
        // A hand of the copy scores what every hand scores, or the plain amount.
        let tiles = TileFace.parse("123456789s ESWN N")
        let win = ChineseWin(concealed: tiles, melds: [], winningTile: tiles[0], selfDrawn: false)
        #expect(AustralianScorer.score(win, sheet: alone.hands)?.points == AustralianScorer.mahjong)
        let plain = try #require(AustralianScorer.score(win, sheet: alone.hands, plain: 250))
        #expect(plain.points == 250 && plain.lines.first?.name == "Wriggly Snake")
    }

    @Test func aClubsOwnValuesAreAListAboveTheOthers() throws {
        let house = HandSet.u3aSocial
        #expect(house.isBuiltIn && !house.isGamesOwn && HandSet.builtIn.map(\.id) == ["thompson-maloney", "u3a-social", "scoring-games"])
        #expect(house.hands.count == 10 && house.hands.allSatisfy { $0.problem == nil } && house.rules == [.australian])
        #expect(Set(house.hands.map(\.id)).count == 10 && Set(house.hands.map(\.id)).isDisjoint(with: Set(HandSet.thompsonMaloney.hands.map(\.id))))
        // Every worth is the guide's: fishing two fifths but for Buried Treasure, and half of each where a set was claimed.
        for hand in house.hands {
            let v = try #require(hand.value(for: .australian))
            #expect(v.fishing == (hand.name == "Buried Treasure" ? 1000 : v.value * 2 / 5), "\(hand.name)")
            if let exposed = v.exposed { #expect(exposed == v.value / 2 && v.exposedFishing == (v.fishing ?? 0) / 2, "\(hand.name)") }
        }
        // It survives being written out and read back.
        let again = try HandSet(text: house.text)
        #expect(again.hands.map(\.tiles) == house.hands.map(\.tiles) && again.hands.map(\.scores) == house.hands.map(\.scores))
        #expect(again.hands.map(\.fromTheWall) == house.hands.map(\.fromTheWall) && again.hands.map(\.play) == house.hands.map(\.play))
        let played = HandChoice(sets: [house, .thompsonMaloney], ownHandsAfter: nil)
            .played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        // The Basic Hand is still the game's own, and takes the worth the list gives an ordinary hand.
        let basic = try #require(played.hands.first { $0.id == AustralianScorer.basic.id })
        #expect(basic.exposure == .basic && basic.value == HandValue(value: 1000, fishing: 400, exposed: 500, exposedFishing: 200))
        #expect(basic.alsoCalled == ["Ordinary Mahjong"])
        #expect(!played.hands.contains { $0.name == "Ordinary Mahjong" })
        // The club's values stand over the list below it, by name or by tiles.
        #expect(played.hands.first { $0.name == "All Winds and Dragons" }?.value?.value == 2000)
        #expect(played.hands.first { $0.name == "Three Great Scholars, four pungs" }?.alsoCalled == ["Three Great Scholars"])
        #expect(played.hands.filter { $0.name.hasPrefix("Imperial Jade") }.count == 1)
        // An ordinary hand: 1,000 kept concealed, 500 with a set claimed.
        func score(_ concealed: String, _ melds: [ChineseMeld] = [], drawn: Bool = false) -> HandScore? {
            let tiles = TileFace.parse(concealed)
            return AustralianScorer.score(ChineseWin(concealed: tiles, melds: melds, winningTile: tiles[0], selfDrawn: drawn), sheet: played.hands, plain: 250)
        }
        #expect(score("111s 345s 777s EEE CC")?.points == 1000)
        #expect(score("345s 777s EEE CC", [ChineseMeld(.pung, TileFace.parse("1s")[0])])?.points == 500)
        // The same tiles with no winds or dragons are Purity, which is dearer; all chows drawn from the wall are Buried Treasure.
        #expect(score("111s 345s 777s 999s 22s")?.lines.first?.name == "Purity, with a chow")
        #expect(score("111s 333s 777s 999s 22s")?.points == 2000)
        #expect(score("123s 345s 567s 789s EE", drawn: true)?.lines.first?.name == "Buried Treasure")
        #expect(score("123s 345s 567s 789s EE") == nil)
    }

    @Test func theAmericanCardIsAListOfItsOwnLines() throws {
        let list = HandSet.americanCard
        let lines = CardDefinition.standard.hands
        #expect(list.isGamesOwn && list.hands.count == lines.count)
        #expect(Set(list.hands.map(\.name)).count == lines.count)
        #expect(list.rules == [.american])
        for (hand, line) in zip(list.hands, lines) {
            #expect(hand.problem == nil, "\(hand.name): \(hand.problem ?? "")")
            #expect(hand.value(for: .american)?.value == line.value)
            #expect((hand.play == .concealed) == line.concealed)
            let written = try hand.patterns().flatMap { try $0.cardVariants(handID: line.id) }
            #expect(AmericanHandSetTests.key(written) == AmericanHandSetTests.key(AmericanCard.expand(line)), "\(hand.name) \(line.pattern)")
        }
        let again = try HandSet(text: list.text)
        #expect(again.hands.map(\.tiles) == list.hands.map(\.tiles))
        // A copy played without the card's own lines is the same card.
        let copy = HandSet(name: "My card", hands: list.hands)
        let card = HandChoice(sets: [copy], ownHandsAfter: nil).playedCard()
        #expect(card.listed.count == lines.count)
        #expect(card.leftOut.isEmpty)
        #expect(AmericanHandSetTests.key(card.variants) == AmericanHandSetTests.key(AmericanCard.standard.variants))
        #expect(zip(card.listed, lines).allSatisfy { $0.pattern == $1.pattern && $0.shift == $1.shift && $0.value == $1.value && $0.concealed == $1.concealed })
        // Beside the card's own lines every one of them is the same tiles, and is played once.
        let both = HandChoice(sets: [copy], ownHandsAfter: 1).playedCard()
        #expect(both.listed.count == lines.count)
    }

    @Test func everyHandOfEveryListHasAnExampleInTiles() throws {
        let started = Date()
        var shown = 0
        for list in HandSet.builtIn + HandSet.gamesOwn {
            for hand in list.hands {
                for way in hand.tiles.indices {
                    let one = SetHand(name: hand.name, tiles: [hand.tiles[way]])
                    let groups = try #require(one.example(seed: 3), "\(list.name): \(hand.name)")
                    #expect(groups.reduce(0) { $0 + $1.count } == 14, "\(hand.name)")
                    shown += 1
                }
            }
        }
        print("PROBE \(shown) examples in \(Int(Date().timeIntervalSince(started) * 1000)) ms")
    }

    /// Example hands, each given as tiles, for the hand they should make and one they should not.
    @Test(arguments: [
        ("Yin Yang", "1123455s 5567899p", true),
        ("Yin Yang", "1123455s 5567899s", false),
        ("Up You Go", "ESWN 2446668888p", true),
        ("Down You Go", "ESWN 2222444668m", true),
        ("Civil War", "NNN SSS 1168s 1568p", true),
        ("Sparrow's Sanctuary", "11112233446688s", true),
        ("Wriggly Dragon", "123456789p C FFF P", true),
        ("Dragon's Run", "123456789m CFP EE", true),
        ("Hachi Ban", "12345678p EE SS WW", true),
        ("Hachi Ban", "23456789p CC FF PP", true),
        ("Hachi Ban", "12345679p EE SS WW", false),
        ("Golden Gates", "22446688s 999s FFF", true),
        ("Golden Gates", "22446688s 999s CCC", false),
        ("Dragon's Gates", "2345678s 5s 111s FFF", true),
        ("Blue Mountains", "FFF 222p 444p 888p 99p", true),
        ("Blue Mountains", "FFF 222p 444p 666p 99p", false),
        ("Red Waratah", "CCC 111s 444p 666m FF", true),
        ("Red Waratah", "CCC 222s 444p 666m FF", false),
        ("Lillypilly", "FFF PP 222p 444p 666p", true),
        ("Big Robert", "1234s 2345p 4567m EE", true),
        ("Big Robert, matching runs", "2345s 2345p 2345m CC", true),
        ("Big Robert, matching runs", "1234s 2345p 4567m EE", false),
        ("Moon at Bottom of Well", "123p 345p 456p 789p 55p", true),
        ("Moon at Bottom of Well", "123p 345p 456p 678p 55p", false),
        ("Dragonette", "ESWN CC F P 2244 66s", true),
        ("Dragonette", "ESWN N C F P 2244 66s", true),
        ("Dragonette", "ESWN CC F P 1144 66s", false),
        ("Grand Sequence", "123456789s 3s 7s EEE", true),
        ("Grand Sequence", "123456789s 33s CCC", false),
        ("Grand Sequence", "123456789s CCC EE", false),
        ("Sunset", "222s 555p 888m WWW CC", true),
        ("Sunset", "222s 555p 888m PPP CC", false),
        ("Sunrise", "222s 555p 888m EEE PP", true),
        ("Robin", "123s 234p 567p 789m 55m", true),
        ("Robin", "123s 234p 567p 789m EE", false),
        ("Robin", "123s 234p 567p 789m 55p", false),
        ("Three Great Scholars", "CCC FFF PPP 444s 99s", true),
        ("Three Great Scholars", "CCC FFF PPP 444s 99p", false),
        ("Three Great Scholars", "CCC FFF PPP EEE 99p", false),
        ("Three Great Scholars, with a chow", "CCC FFF PPP 456s 99s", true),
        ("Three Great Scholars, with a chow", "CCC FFF PPP 456s 99p", false),
        ("Numbers in Parallel", "444s 444p 444m EEE SS", true),
        ("Numbers in Parallel", "444s 444p 444m CCC FF", true),
        ("Numbers in Parallel", "444s 444p 444m EEE CC", false),
        ("Numbers in Parallel", "111s 111p 111m EEE SS", false),
        ("Chinese Odds", "111s 333s 555s 777s 99s", true),
        ("Odds & Evens", "13579s 13579p 2468m", true),
        ("Odds & Evens", "13579s 13579p 2468p", false),
        ("Mixed Pung", "CCC 111s 999p 111m 11p", true),
        ("Mixed Pung", "CCC 111s 999p 123m 11p", false),
        ("All Pair Jade", "FF FF 22 33 44 66 88s", true),
        ("All Pair Jade", "22 22 33 44 66 88 88s", false),
        ("Dragon's Teeth", "CCC PPP 1234567m 4m", true),
        ("Dragon's Teeth", "CCC PPP 1234567s 4s", false),
        ("Crazy Chows", "1m2p3s 2s3m4p 5p6s7m 7m8p9s 9s9p", true),
        ("All Pair Jade", "FF 22 33 44 66 88 88s", true),
        ("Numbers Doubled", "333s 555s 333p 555p EE", true),
        ("Numbers Doubled", "111s 555s 111p 555p EE", false),
        ("Imperial Jade", "FFF 234s 666s 888s 22s", true),
        ("Imperial Jade", "FFF 234s 234s 888s 66s", false),
        ("Three Philosophers", "123s 456p 789m 2s3m4p 55s", true),
        ("Windy Ones", "111s 111p 111m ESWN E", true),
    ])
    func theSetReadsExampleHands(name: String, tiles: String, made: Bool) throws {
        let set = HandSet.thompsonMaloney
        let hand = try #require(set.hands.first { $0.name == name })
        let playable = try AustralianHand(hand, value: hand.value(for: .australian), set: set.name, id: 1000, size: 14)
        let counts = TileFace.parse(tiles).counts34
        #expect(counts.reduce(0, +) == 14, "\(tiles)")
        #expect((AustralianScorer.reading(playable, counts: counts, melds: []) != nil) == made, "\(name): \(tiles)")
    }
}

@Suite struct HandSetGameTests {
    static let filler = TileFace.parse("147m 258p 369s ESWN")
    static var withSet: HandChoice { HandChoice(sets: [.thompsonMaloney], ownHandsAfter: 1) }

    @Test func anAddedHandGoesOutAndScoresItsOwnValue() throws {
        // Up You Go, one tile short, drawing the last 8.
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 8p"), added: Self.withSet, plainHandValue: 250)
        #expect(game.sheet.contains { $0.name == "Up You Go" })
        #expect(game.handScore(for: 0)?.points == 2000)
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        #expect(result.headline == "Up You Go")
        #expect(result.payments == [2000, 0, 0, 0])
        #expect((result.cardHandID ?? 0) >= AustralianHand.firstAddedID)
        #expect(game.sheetHand(result.cardHandID ?? 0)?.name == "Up You Go")
    }

    /// A hand written three ways, as a club's list might have it.
    static var threeWays: HandChoice {
        HandChoice(sets: [HandSet(name: "Club", hands: [
            SetHand(name: "Treasure", tiles: ["4 pungs A, pair A", "3 pungs A, chow A, pair A", "4 chows A, pair A"],
                    scores: [RuleSet.australian.rawValue: HandValue(value: 2000, fishing: 1000)]),
            SetHand(name: "One Way", tiles: ["pung E, pung S, pung W, pung N, pair any"], play: .pungs,
                    scores: [RuleSet.australian.rawValue: HandValue(value: 1500)]),
            SetHand(name: "In Its Own Words", tiles: ["7 pairs A", "7 pairs honour"],
                    scores: [RuleSet.australian.rawValue: HandValue(value: 1000)], note: "Seven pairs of one kind."),
        ])], ownHandsAfter: nil)
    }

    @Test(arguments: [("111222333m 4477m", "7m", 0), ("111222333m 4577m", "6m", 1), ("123123456789m 5m", "5m", 2)])
    func theResultSaysWhichWayOfAHandWasMade(held: String, last: String, way: Int) throws {
        var game = Game(rules: .australian, hands: [TileFace.parse(held), Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p \(last)"), added: Self.threeWays, plainHandValue: 250)
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        #expect(result.headline == "Treasure")
        #expect(result.cardWay == way)
        let hand = try #require(game.sheetHand(result.cardHandID ?? 0))
        // The whole text gives every way; the result's gives the one that was made.
        #expect(hand.ways.count == 3 && hand.text == hand.ways.joined(separator: " Or: "))
        #expect(hand.text(way: result.cardWay) == hand.ways[way])
        #expect(!hand.text(way: result.cardWay).contains(" Or: "))
    }

    @Test func aHandWrittenOneWayOrInItsOwnWordsIsSaidWhole() throws {
        let sheet = Game(rules: .australian, hands: [Self.filler, Self.filler, Self.filler, Self.filler],
                         wall: TileFace.parse("1p 1p 1p 1p"), added: Self.threeWays, plainHandValue: 250).sheet
        let one = try #require(sheet.first { $0.name == "One Way" })
        #expect(one.ways.isEmpty && one.text(way: 0) == one.text && one.text(way: nil) == one.text)
        let noted = try #require(sheet.first { $0.name == "In Its Own Words" })
        #expect(noted.ways.isEmpty && noted.text(way: 1) == "Seven pairs of one kind.")
        // A number that is no way of the hand's gives the whole text too.
        let treasure = try #require(sheet.first { $0.name == "Treasure" })
        #expect(treasure.text(way: 7) == treasure.text)
    }

    @Test func aResultSavedBeforeTheWayWasKeptStillReads() throws {
        var game = Game(rules: .australian, hands: [TileFace.parse("111222333m 4477m"), Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p 7m"), added: Self.threeWays, plainHandValue: 250)
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        var saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(result)) as? [String: Any])
        #expect(saved["cardWay"] as? Int == 0)
        saved["cardWay"] = nil
        let old = try JSONDecoder().decode(HandResult.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(old.cardWay == nil && old.headline == "Treasure")
    }

    @Test func withoutTheSetTheSameTilesAreNotAHand() {
        let mine = TileFace.parse("ESWN 244666888p")
        let game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("1m 1m 1m 8p"))
        #expect(game.handScore(for: 0) == nil)
        #expect(game.sheet.count == AustralianScorer.hands.count)
        #expect(game.playedHands == nil)
    }

    @Test func theFestivalCountGivesAnAddedHandTheSameAsAnyOther() throws {
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1m 1m 1m 8p"), added: Self.withSet)
        #expect(game.handScore(for: 0)?.points == AustralianScorer.mahjong + AustralianScorer.selfPicked)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.headline == "Up You Go")
    }

    @Test func aHandWithNoValueOfItsOwnScoresThePlainAmount() throws {
        // The Basic Hand, which no set gives a value to.
        let mine = TileFace.parse("111m 222m 333m 456m E")
        var game = Game(rules: .australian, hands: [mine, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 1p E"), added: Self.withSet, plainHandValue: 250)
        #expect(game.handScore(for: 0)?.points == 250)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.headline == "Basic Hand")
        #expect(game.result?.payments[0] == 250)
    }

    @Test func aHandThatMustComeFromTheWallCannotBeClaimed() throws {
        // Seven Twins, waiting for a second 9 of Bamboo.
        let mine = TileFace.parse("11m 44m 77m 22p 55p 88p 9s")
        let thrower = TileFace.parse("9s 147m 258p 369s ESW")
        var game = Game(rules: .australian, hands: [thrower, mine, Self.filler, Self.filler],
                        wall: TileFace.parse("1p 1p 9s 2p"), added: Self.withSet, plainHandValue: 250)
        let nine = try #require(game.players[0].hand.first { $0.face == TileFace.parse("9s")[0] })
        try game.apply(.discard(nine.id), by: 0)
        // Nobody is offered the discard to go out on.
        #expect(!game.claimOptions(for: 1).contains { if case .win = $0 { true } else { false } })
        while game.phase == .claims, let seat = game.seatsToAct.first { try game.apply(.claim(.pass), by: seat) }
        // Drawn from the wall, it is a hand.
        #expect(game.current == 1)
        #expect(game.handScore(for: 1)?.points == 500)
    }

    @Test func fishingScoresWhatTheNearestHandGivesForIt() throws {
        // East throws and then the wall is spent, leaving South one tile from Up You Go.
        let mine = TileFace.parse("ESWN 244666888p")
        var game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), mine, Self.filler, Self.filler],
                        wall: [], added: Self.withSet, plainHandValue: 250)
        let line = game.australianFishingLine(for: 1)
        #expect(line.points == 800 && line.detail.contains("Up You Go"))
        // In the festival count, fishing is the same whatever it is for.
        game = Game(rules: .australian, hands: [Self.filler + TileFace.parse("1m"), mine, Self.filler, Self.filler], wall: [], added: Self.withSet)
        #expect(game.australianFishingLine(for: 1).points == AustralianScorer.fishing)
    }

    @Test func aHandOnceMadeIsCrossedOffLikeAnyOther() throws {
        var match = Match(config: {
            var c = MatchConfig(rules: .australian, hands: 4)
            c.addedHands = Self.withSet
            c.plainHandValue = 250
            return c
        }(), seed: 5)
        #expect(match.game.handChoice != nil && match.game.plainHandValue == 250)
        #expect(match.game.sheet.count > AustralianScorer.hands.count)
        // Saving and loading keeps the hands the match began with.
        let data = try JSONEncoder().encode(match)
        match = try JSONDecoder().decode(Match.self, from: data)
        #expect(match.game.sheet.contains { $0.name == "Up You Go" })
        #expect(match.config.addedHands == Self.withSet)
    }

    /// Whole hands between computer players with the set added: nobody gets stuck, the scores
    /// are what the hands say, and no decision takes long.
    @Test(arguments: [nil, 250, -1] as [Int?])
    func computerPlayersPlayWithTheSetAdded(plain: Int?) throws {
        var slowest = 0.0, wins = 0, addedWins = 0
        var names: [String: Int] = [:]
        // -1 is the game as it comes, to compare how long a decision takes.
        let bare = plain == -1
        let plain = bare ? nil : plain
        let began = Date()
        for seed in 1...16 {
            var game = Game(rules: .australian, dealer: seed % 4, seed: UInt64(seed), added: bare ? nil : Self.withSet, plainHandValue: plain)
            var rng = SeededRNG(seed: UInt64(seed) &* 13)
            var steps = 0
            while game.phase != .finished {
                steps += 1
                guard steps < 3000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps), seed \(seed)"); break }
                let t0 = Date()
                let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(t0))
                try game.apply(action, by: seat)
            }
            let r = try #require(game.result)
            if let w = r.winner {
                wins += 1
                let hand = try #require(game.sheetHand(r.cardHandID ?? -1))
                names[hand.name, default: 0] += 1
                if !hand.isBuiltIn { addedWins += 1 }
                if let plain { #expect(r.payments[w] == (hand.value?.value ?? plain) || r.payments[w] == hand.value?.exposed) }
            }
        }
        print("PROBE \(bare ? "bare" : "set") \(Int(Date().timeIntervalSince(began))) s, plain \(plain.map(String.init) ?? "festival"): wins \(wins)/16, with added hands \(addedWins), slowest decision \(Int(slowest * 1000)) ms, hands \(names)")
        #expect(wins > 0)
        #expect(slowest < 2.0, "a decision took \(slowest) seconds")
    }
}

/// Hands added to the games that have no sheet of their own: each is a complete hand worth a
/// fixed amount, in whatever that game counts in.
@Suite struct AddedHandsElsewhereTests {
    static let filler = TileFace.parse("147m 258p 369s ESWN")
    static func choice(_ rules: [RuleSet], value: Int = 6, exposed: Int? = nil, play: SetHand.Play = .concealed) -> HandChoice {
        var scores: [String: HandValue] = [:]
        for r in rules { scores[r.rawValue] = HandValue(value: value, fishing: value * 2 / 5, exposed: exposed) }
        return HandChoice(sets: [HandSet(name: "Club", hands: [
            SetHand(name: "Knitting", tiles: ["7 knitted pairs A B"], play: play, scores: scores),
            SetHand(name: "Windy Ones", tiles: ["pung 1 A, pung 1 B, pung 1 C, E S W N, single wind"], play: .pungs, scores: scores),
            SetHand(name: "Five Pungs", tiles: ["pung 1 A, pung 1 B, pung 1 C, pung E, pung S, pair red"], play: .pungs, scores: scores),
        ])], ownHandsAfter: 0)
    }
    /// Knitting in Characters and Dots, short of the second 7.
    static let knitting = TileFace.parse("1m1p 2m2p 3m3p 4m4p 5m5p 6m6p 7m")
    /// A wall long enough that no game's held-back tiles end the hand, with `last` drawn first.
    static func wall(_ last: String) -> [TileFace] { [TileFace](repeating: TileFace.parse("9s")[0], count: 40) + TileFace.parse(last) }

    @Test(arguments: [RuleSet.chinese, .hongKong, .riichi, .sichuan, .singaporean, .indian, .vietnamese])
    func anAddedHandIsACompleteHandWorthItsAmount(rules: RuleSet) throws {
        // Sichuan has no winds, so its other players hold numbers only.
        let other = rules == .sichuan ? TileFace.parse("147m 258p 369s 1289s") : Self.filler
        var game = Game(rules: rules, hands: [Self.knitting, other, other, other],
                        wall: Self.wall("7p"), added: Self.choice([rules], value: 20))
        if rules == .sichuan { for s in 0..<4 { try game.apply(.voidSuit(.bamboo), by: s) } }
        if rules == .vietnamese { while game.phase == .opening, let s = game.seatsToAct.first { try game.apply(.setAside([]), by: s) } }
        #expect(game.addedHands.map(\.name) == ["Knitting", "Windy Ones"], "\(rules)")
        let score = try #require(game.handScore(for: 0), "\(rules)")
        #expect(score.points == 20 && score.lines.first?.name == "Knitting", "\(rules)")
        #expect(game.turnOptions(for: 0)?.canWin == true, "\(rules)")
        try game.apply(.declareWin, by: 0)
        // In Sichuan the hand goes on until three have won.
        guard rules != .sichuan else { #expect(game.hasWon(0)); return }
        let result = try #require(game.result)
        #expect(result.winner == 0 && result.payments[0] > 0, "\(rules): \(result.payments)")
        #expect(result.lines.contains { $0.name == "Knitting" }, "\(rules)")
    }

    @Test func inTheBritishGameTheLargerOfItsOwnHandAndTheAddedOneStands() throws {
        // Knitting is one of the British game's own special hands, at half the limit: an added
        // Knitting worth less changes nothing.
        var game = Game(rules: .british, hands: [Self.knitting, Self.filler, Self.filler, Self.filler],
                        wall: Self.wall("7p"), added: Self.choice([.british], value: 20))
        #expect(game.handScore(for: 0)?.points == 500)
        // Windy Ones is not, so it scores what its set says.
        let mine = TileFace.parse("111m 111p 111s ESWN")
        game = Game(rules: .british, hands: [mine, Self.filler, Self.filler, Self.filler],
                    wall: Self.wall("E"), added: Self.choice([.british], value: 700))
        #expect(game.handScore(for: 0)?.points == 700)
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.lines.first?.name == "Windy Ones")
        // East is paid double by everyone.
        #expect(game.result?.payments[0] == 700 * 2 * 3)
    }

    @Test func withoutTheHandAddedTheTilesAreNothing() {
        let game = Game(rules: .hongKong, hands: [Self.knitting, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("9s 9s 9s 7p"))
        #expect(game.handScore(for: 0) == nil)
        #expect(game.turnOptions(for: 0)?.canWin != true)
    }

    @Test func theLargerOfTheTwoAmountsStands() throws {
        // All honours and terminals in pungs is worth a great deal in Hong Kong already; an
        // added hand of the same tiles at 1 faan does not bring it down.
        let mine = TileFace.parse("111m 111p 111s EEE S")
        var scores: [String: HandValue] = [:]
        scores[RuleSet.hongKong.rawValue] = HandValue(value: 1)
        let cheap = HandChoice(sets: [HandSet(name: "Club", hands: [
            SetHand(name: "Cheap", tiles: ["pung 1 A, pung 1 B, pung 1 C, pung wind, pair wind"], play: .pungs, scores: scores)])], ownHandsAfter: 0)
        let game = Game(rules: .hongKong, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("9s 9s 9s S"), added: cheap)
        let plain = Game(rules: .hongKong, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("9s 9s 9s S"))
        #expect(game.handScore(for: 0)?.points == plain.handScore(for: 0)?.points)
        #expect((plain.handScore(for: 0)?.points ?? 0) > 1)
        // Worth more than the game's own count, the added hand is what is paid.
        scores[RuleSet.hongKong.rawValue] = HandValue(value: 99)
        let dear = HandChoice(sets: [HandSet(name: "Club", hands: [
            SetHand(name: "Dear", tiles: ["pung 1 A, pung 1 B, pung 1 C, pung wind, pair wind"], play: .pungs, scores: scores)])], ownHandsAfter: 0)
        let other = Game(rules: .hongKong, hands: [mine, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("9s 9s 9s S"), added: dear)
        #expect(other.handScore(for: 0)?.points == 99)
        #expect(other.handScore(for: 0)?.lines.first?.name == "Dear")
    }

    @Test func aRiichiHandOfThirteenHanIsAYakuman() throws {
        var game = Game(rules: .riichi, hands: [Self.knitting, Self.filler, Self.filler, Self.filler],
                        wall: TileFace.parse("9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 9s 7p"), added: Self.choice([.riichi], value: 13))
        let score = try #require(game.handScore(for: 0))
        #expect(score.yakuman == 1 && score.fu == 30)
        try game.apply(.declareWin, by: 0)
        // A dealer's yakuman drawn from the wall: 16,000 from each.
        #expect(game.result?.payments == [48000, -16000, -16000, -16000])
    }

    @Test func aSeventeenTileHandIsForTheSixteenTileGames() throws {
        let mine = TileFace.parse("111m 111p 111s EEE SSS C")
        let other = TileFace.parse("147m 258p 369s ESWN 258m")
        var game = Game(rules: .taiwanese, hands: [mine, other, other, other],
                        wall: Self.wall("C"), added: Self.choice([.taiwanese, .hongKong], value: 40))
        #expect(game.addedHands.map(\.name) == ["Five Pungs"])
        #expect(game.playedHands?.leftOut.count == 2)
        let usual = Game(rules: .taiwanese, hands: [mine, other, other, other], wall: Self.wall("C")).handScore(for: 0)?.points ?? 0
        #expect(game.handScore(for: 0)?.points == max(40, usual))
        try game.apply(.declareWin, by: 0)
        #expect(game.result?.winner == 0)
        // And the fourteen-tile hands of the same set are for the others.
        #expect(Game(rules: .hongKong, hands: [Self.knitting, Self.filler, Self.filler, Self.filler], wall: TileFace.parse("9s 9s 9s 7p"),
                     added: Self.choice([.taiwanese, .hongKong], value: 40)).addedHands.map(\.name) == ["Knitting", "Windy Ones"])
    }

    @Test func aConcealedAddedHandCannotBeFinishedWithClaimedSets() throws {
        // Windy Ones may have its pungs claimed; at half, where the set says so.
        let mine = TileFace.parse("11m 111p 111s ESWN E")
        let thrower = TileFace.parse("1m 47m 258p 369s ESWN")
        var game = Game(rules: .hongKong, hands: [thrower, mine, Self.filler, Self.filler],
                        wall: TileFace.parse("9s 9s 9s 9s 2p"), added: Self.choice([.hongKong], value: 20, exposed: 10))
        let one = try #require(game.players[0].hand.first { $0.face == TileFace.parse("1m")[0] })
        try game.apply(.discard(one.id), by: 0)
        // The discard completes the hand as it stands: all concealed, the full amount.
        let win = try #require(game.claimOptions(for: 1).first { if case .win = $0 { true } else { false } })
        #expect(game.handScore(for: 1, claimed: one)?.points == 20)
        try game.apply(.claim(win), by: 1)
        while game.phase == .claims, let s = game.seatsToAct.first { try game.apply(.claim(.pass), by: s) }
        #expect(game.result?.winner == 1)
        #expect(game.result?.lines.first?.name == "Windy Ones")
    }

    @Test func aBritishLoserOneTileFromAnAddedHandScoresForFishing() throws {
        // East goes out with a plain hand; South is one tile from Knitting.
        let east = TileFace.parse("111m 222m 333m 456m E")
        var game = Game(rules: .british, hands: [east, Self.knitting, Self.filler, Self.filler],
                        wall: Self.wall("E"), added: Self.choice([.british], value: 500))
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        let south = try #require(result.sheets?.first { $0.seat == 1 })
        #expect(south.lines.contains { $0.name == "Fishing for Knitting" && $0.points == 200 }, "\(south.lines)")
    }

    /// Whole hands between computer players with hands added: nobody gets stuck.
    @Test(arguments: [RuleSet.hongKong, .chinese, .british, .riichi, .taiwanese, .sichuan, .singaporean, .filipino, .indian, .vietnamese])
    func computerPlayersPlayOnWithHandsAdded(rules: RuleSet) throws {
        var set = HandSet.thompsonMaloney
        for i in set.hands.indices { set.hands[i].scores[rules.rawValue] = HandValue(value: 30, fishing: 12) }
        set.hands.append(SetHand(name: "Five Pungs", tiles: ["5 pungs any, pair any"], play: .pungs, scores: [rules.rawValue: HandValue(value: 30)]))
        let choice = HandChoice(sets: [set], ownHandsAfter: 0)
        var wins = 0, added = 0, slowest = 0.0
        for seed in 1...6 {
            var game = Game(rules: rules, dealer: seed % 4, seed: UInt64(seed), added: choice)
            #expect(!game.addedHands.isEmpty)
            var rng = SeededRNG(seed: UInt64(seed) &* 13)
            var steps = 0
            while game.phase != .finished {
                steps += 1
                guard steps < 4000, let seat = game.seatsToAct.first else { Issue.record("\(rules) stuck at step \(steps), seed \(seed)"); break }
                let t0 = Date()
                let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                slowest = max(slowest, Date().timeIntervalSince(t0))
                try game.apply(action, by: seat)
            }
            if let r = game.result, r.winner != nil {
                wins += 1
                if r.lines.contains(where: { $0.detail.hasPrefix("an added hand") }) { added += 1 }
            }
        }
        print("PROBE \(rules) with \(choice.sets[0].hands.count) hands added: wins \(wins)/6, by an added hand \(added), slowest decision \(Int(slowest * 1000)) ms")
        #expect(slowest < 3.0, "\(rules): a decision took \(slowest) seconds")
    }
}

@Suite struct AmericanHandSetTests {
    static func key(_ list: [CardVariant]) -> Set<[CardGroup]> {
        Set(list.map { $0.groups.sorted { ($0.face, $0.count) < ($1.face, $1.count) } })
    }

    /// Every line of the card the game comes with, read as an added hand would be, allows
    /// exactly the tiles the card's own reading of it does, and prints back as it was written.
    @Test func aLineOfTheCardReadsTheSameAsAnAddedHand() throws {
        for line in AmericanCard.standard.hands {
            let text = line.pattern + (line.shift ? " run" : "")
            let pattern = try HandPattern(text)
            let mine = try pattern.cardVariants(handID: line.id)
            #expect(Self.key(mine) == Self.key(AmericanCard.expand(line)), "\(line.pattern)")
            // Lines with a suit of the reader's choosing have no one printed form.
            if !line.pattern.contains("x") {
                let printed = try #require(pattern.cardNotation, "\(line.pattern)")
                #expect(printed.pattern == line.pattern && printed.slides == line.shift, "\(line.pattern) → \(printed.pattern)")
            }
            // And it survives being written in this game's own words and read again.
            let again = try HandPattern(pattern.text)
            #expect(Self.key(try again.cardVariants(handID: line.id)) == Self.key(mine), "\(line.pattern) → \(pattern.text)")
        }
    }

    static func club(_ hands: [(String, String, Int)]) -> HandSet {
        HandSet(name: "Club card", hands: hands.map { SetHand(name: $0.0, tiles: [$0.1], play: .open, scores: ["american": HandValue(value: $0.2)]) })
    }

    @Test func addedHandsAreLinesOfTheCard() throws {
        let own = AmericanCard.standard
        let set = Self.club([
            ("Lucky Sevens", "FF 7777a 7777b 7777c", 60),
            ("Like the card", "NNNN EEEE WWWW SS", 99),                        // the same tiles as a line of the card
            ("In words", "kong flower, 2 A, 4 A, 6 A, 8 A, pung 2 B, pung 8 B", 40),   // and another, written in words
            ("Too long", "FF 7777a 7777b 7777c 11a", 10),
        ])
        // Below the card: the card's own lines stand.
        var card = HandChoice(sets: [set], ownHandsAfter: 0).playedCard()
        #expect(card.listed.count == own.hands.count + 1)
        #expect(card.listed.last?.name == "Lucky Sevens" && card.listed.last?.pattern == "FF 7777a 7777b 7777c")
        #expect(card.leftOut.map(\.name) == ["Like the card", "In words", "Too long"])
        #expect(card.leftOut[2].why.contains("16 tiles"))
        // Above it: the added hands stand, and the card's two lines are out.
        card = HandChoice(sets: [set], ownHandsAfter: 1).playedCard()
        #expect(card.off.count == 2)
        #expect(card.listed.count == own.hands.count + 1)
        #expect(card.listed.contains { $0.name == "Like the card" && $0.value == 99 })
        #expect(!card.listed.contains { $0.pattern == "NNNN EEEE WWWW SS" && $0.name == nil })
        // The card left out: only the added hands.
        card = HandChoice(sets: [set], ownHandsAfter: nil).playedCard()
        #expect(card.listed.map(\.name) == ["Lucky Sevens", "Like the card", "In words"])
        #expect(Set(card.variants.map(\.handID)) == Set(card.listed.map(\.id)))
    }

    @Test func anAddedHandGoesOutWithJokersInItsKongs() throws {
        let set = Self.club([("Lucky Sevens", "FF 7777a 7777b 7777c", 60)])
        let mine = TileFace.parse("12h 777m 7777p 7777s") + [.joker]
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .american, hands: [mine, filler, filler, filler], wall: TileFace.parse("1m 1m 1m 7s"),
                        added: HandChoice(sets: [set], ownHandsAfter: 0))
        #expect(game.card.listed.count == AmericanCard.standard.hands.count + 1)
        let match = try #require(game.americanMatch(for: 0))
        #expect(match.hand.name == "Lucky Sevens")
        try game.apply(.declareWin, by: 0)
        let result = try #require(game.result)
        #expect(result.winner == 0 && result.points == 60)
        #expect(result.lines.first?.name == "Lucky Sevens")
        #expect(game.card.hand(result.cardHandID ?? 0).name == "Lucky Sevens")
        // Without the set, the same tiles are the card's own line of like numbers, worth less:
        // where tiles make two lines, the dearer one is counted.
        let bare = Game(rules: .american, hands: [mine, filler, filler, filler], wall: TileFace.parse("1m 1m 1m 7s"))
        #expect(bare.americanMatch(for: 0)?.hand.name == nil)
        #expect(bare.americanMatch(for: 0)?.hand.value == 25)
    }

    @Test func computerPlayersPlayFromACardWithHandsAdded() throws {
        let set = Self.club([
            ("Lucky Sevens", "FF 7777a 7777b 7777c", 60),
            ("Pungs all round", "pung 1 A, pung 1 B, pung 1 C, pung wind, pair dragon", 30),
            ("Any run of pairs", "11a 22a 33a 44a 55a 66a 77a run", 50),
        ])
        for own in [0, nil] as [Int?] {
            let choice = HandChoice(sets: [set], ownHandsAfter: own)
            var slowest = 0.0, wins = 0
            for seed in 1...6 {
                var game = Game(rules: .american, dealer: seed % 4, seed: UInt64(seed), added: choice)
                var rng = SeededRNG(seed: UInt64(seed) &* 13)
                var steps = 0
                while game.phase != .finished {
                    steps += 1
                    guard steps < 4000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps), seed \(seed)"); break }
                    let t0 = Date()
                    let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                    slowest = max(slowest, Date().timeIntervalSince(t0))
                    try game.apply(action, by: seat)
                }
                if let r = game.result, r.winner != nil {
                    wins += 1
                    if own == nil { #expect(game.card.hand(r.cardHandID ?? 0).name != nil) }
                }
            }
            print("PROBE american, own card \(own == nil ? "out" : "in"): wins \(wins)/6, slowest decision \(Int(slowest * 1000)) ms, readings \(choice.playedCard().variants.count)")
        }
    }
}
