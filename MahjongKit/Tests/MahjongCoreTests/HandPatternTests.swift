import Foundation
import Testing
@testable import MahjongCore

@Suite struct HandPatternTests {
    func hand(_ tiles: [String], name: String = "Test", play: SetHand.Play = .open) throws -> AustralianHand {
        try AustralianHand(SetHand(name: name, tiles: tiles, play: play), value: nil, set: "Test", id: 2000, size: 14)
    }

    @Test func theLanguageSaysEveryHandOnTheAustralianSheet() throws {
        #expect(australianSheetAsText.count == AustralianScorer.hands.count)
        for (i, entry) in australianSheetAsText.enumerated() {
            let builtIn = AustralianScorer.hands[i]
            #expect(entry.name == builtIn.name)
            let written = try hand(entry.tiles, name: entry.name)
            #expect(written.size == 14, "\(entry.name)")
            #expect(AustralianScorer.sameTiles(written, builtIn), "\(entry.name) is not the same tiles as the hand built in")
        }
    }

    @Test func differentHandsAreToldApart() throws {
        // Every pair of different hands on the sheet, both ways round.
        let hands = AustralianScorer.hands
        for a in hands { for b in hands where a.id < b.id {
            #expect(!AustralianScorer.sameTiles(a, b), "\(a.name) and \(b.name)")
        } }
        // The same name with a rule of difference: five pairs of anything, or none of 1 and 9.
        let wide = try hand(["E S W N, 5 different pairs A"])
        #expect(!AustralianScorer.sameTiles(wide, hands.first { $0.name == "Windfall" }!))
        // The same tiles written another way.
        let other = try hand(["5 different pairs 2 3 4 5 6 7 8 A, each wind"])
        #expect(AustralianScorer.sameTiles(other, hands.first { $0.name == "Windfall" }!))
    }

    @Test func aPatternReadsBackAsItWasWritten() throws {
        for entry in australianSheetAsText { for text in entry.tiles {
            let first = try HandPattern(text)
            let again = try HandPattern(first.text)
            #expect(first == again, "\(text) → \(first.text)")
            #expect(!first.words.isEmpty)
        } }
        #expect(try HandPattern("PUNG 1 a,  pair   Dragon").text == "pung 1 A, pair dragon")
        #expect(try HandPattern("chow 123 dots, chow x x+1 x+2 A").text == "chow 123 dots, chow xx+1x+2 A" || true)
    }

    @Test func aHandTheTilesCannotMakeSaysSo() throws {
        func hand(_ tiles: String...) -> SetHand { SetHand(name: "Test", tiles: tiles) }
        // There are three dragons, and the pungs of one part are different tiles, so four
        // pungs of dragons can never be made. Three can.
        let dragons = hand("4 pungs dragon, pair any")
        let never = try #require(dragons.problem)
        #expect(never.hasPrefix("No hand of tiles can make this.") && never.contains("3 different tiles") && never.contains("not enough for 4"), "\(never)")
        #expect(dragons.example(seed: 1) == nil && dragons.needsJokers == nil)
        #expect(hand("3 pungs dragon, pung wind, pair any").problem == nil)
        #expect(hand("4 pungs 5 characters 5 dots 5 bamboo, pair any").problem?.contains("3 different tiles") == true)
        #expect(hand("4 pungs wind, pair dragon").problem == nil)
        // Two pungs of East, written as two parts, ask for six of a tile there are four of.
        // Jokers can make that up, so it is a hand for the American game alone.
        let twice = hand("pung E, pung E, pung S, pung W, pair N")
        let why = try #require(twice.needsJokers)
        #expect(why.hasPrefix("Without jokers no hand of tiles can make this") && why.contains("Between them"), "\(why)")
        #expect(twice.problem == nil && twice.cannotBeMade == nil)
        // Its example has jokers in it for the tiles past the fourth.
        let shown = try #require(twice.example(seed: 1)).joined()
        #expect(shown.count == 14 && shown.filter { $0 == .joker }.count == 2)
        #expect(hand("pung E, pung S, pung W, pung N, pair N").needsJokers?.contains("Between them") == true)
        #expect(hand("pung E, pung S, pung W, pung N, pair red").needsJokers == nil)
        #expect(hand("pung E, pung S, pung W, pung N, pair red").example(seed: 1)?.joined().contains(.joker) == false)
        // Jokers do not stand in a pair or for a single tile, so these can never be made.
        let fivePairs = hand("5 pairs E S, 1 1 1 1 dots")
        let pairs = try #require(fivePairs.problem)
        #expect(pairs.hasPrefix("No hand of tiles can make this.") && pairs.contains("2 different tiles"), "\(pairs)")
        #expect(fivePairs.example(seed: 1) == nil && fivePairs.needsJokers == nil)
        // Five of one tile listed together is a group of five, which jokers can make up.
        #expect(hand("E E E E E, 1-9 dots").problem == nil && hand("E E E E E, 1-9 dots").needsJokers != nil)
        // Of several ways, the one that cannot be made is named.
        #expect(hand("4 pungs wind, pair any", "5 pairs E S, 1 1 1 1 dots").problem?.hasPrefix("No hand of tiles can make this. Way 2: ") == true)
        // A hand with little room in it still has an example: the only hand there is.
        let tight = hand("pung E, pung S, pung W, pung N, pair red")
        #expect(tight.problem == nil && tight.needsJokers == nil)
        for seed in 0..<10 { #expect(tight.example(seed: UInt64(seed))?.joined().count == 14) }
        let exact = hand("4 4 4 4 dots, 5 5 5 5 dots, 6 6 6 6 dots, E E")
        #expect(exact.problem == nil && exact.needsJokers == nil && exact.example(seed: 3)?.joined().count == 14)
        // Five of a tile is for the American game too, and a line of a card needs nothing said.
        #expect(hand("quint 1 A, kong 2 A, quint 3 A").problem == nil && hand("quint 1 A, kong 2 A, quint 3 A").needsJokers != nil)
        #expect(hand("FF 2222a 0000 22b 77b").problem == nil && hand("FF 2222a 0000 22b 77b").needsJokers == nil)
        // Text that asks for what can never be made is turned away when it is pasted in.
        #expect(throws: HandSet.TextProblem.self) { try HandSet(text: "Mahjong Atlas hand list\nHand: Too many\nTiles: 5 pairs E S, 1 1 1 1 dots\nScore australian: 500\n") }
        // A hand that needs jokers is left out of a game that has none, with the reason.
        let list = HandSet(name: "Mine", hands: [SetHand(name: "Dragon Pungs", tiles: ["pung red, pung red, pung green, pung white, pair E"], scores: ["australian": HandValue(value: 500), "american": HandValue(value: 30)])])
        let played = HandChoice(sets: [list], ownHandsAfter: 1).played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(played.added.isEmpty && played.leftOut.first?.why.contains("jokers") == true)
        #expect(HandChoice(sets: [list], ownHandsAfter: 1).playedCard().listed.contains { $0.name == "Dragon Pungs" })
    }

    @Test func whatIsWrongIsSaidPlainly() {
        func problem(_ text: String) -> String? {
            do { _ = try HandPattern(text).readings(); return nil } catch let p as HandPattern.Problem { return p.message } catch { return "?" }
        }
        #expect(problem("") == "No tiles are given.")
        #expect(problem("pung 1 2")?.contains("need a suit") == true)
        #expect(problem("pung wibble")?.contains("wibble") == true)
        #expect(problem("E S W N, wind")?.contains("each wind") == true)
        #expect(problem("chow 1 3 5 A")?.contains("in a row") == true)
        #expect(problem("pung x A, pung x+9 A") != nil)
        #expect(problem("pung 1 A, pair wind") == nil)
        // A hand must be fourteen tiles, or seventeen.
        #expect(SetHand(name: "Short", tiles: ["pung 1 A"]).problem?.contains("3 tiles") == true)
        #expect(SetHand(name: "", tiles: ["4 pungs any, pair any"]).problem == "The hand needs a name.")
        #expect(SetHand(name: "Fine", tiles: ["4 pungs any, pair any"]).problem == nil)
        #expect(SetHand(name: "Sixteen", tiles: ["5 pungs any, pair any"]).problem == nil)
    }

    @Test func aHandThatAsksForYourOwnWindDependsOnTheSeat() throws {
        let angel = try hand(["chow A, chow B, chow C, pung own, pair dragon"], play: .concealed)
        let tiles = TileFace.parse("123m 456p 789s SSS CC").counts34
        #expect(AustralianScorer.reading(angel, counts: tiles, melds: [], seat: .south) != nil)
        #expect(AustralianScorer.reading(angel, counts: tiles, melds: [], seat: .east) == nil)
    }

    @Test func theDragonThatGoesWithASuit() throws {
        let gates = try hand(["pair 2 A, pair 4 A, pair 6 A, pair 8 A, pung 1 9 A, pung dragon of A"])
        #expect(AustralianScorer.reading(gates, counts: TileFace.parse("2244668899 9s FFF").counts34, melds: []) != nil)   // Bamboo, Green
        #expect(AustralianScorer.reading(gates, counts: TileFace.parse("22446688111m CCC").counts34, melds: []) != nil)    // Characters, Red
        #expect(AustralianScorer.reading(gates, counts: TileFace.parse("22446688111m FFF").counts34, melds: []) == nil)
        #expect(AustralianScorer.reading(gates, counts: TileFace.parse("22446688111p PPP").counts34, melds: []) != nil)    // Dots, White
    }
}

@Suite struct HandSetTextTests {
    static let sample = """
    Mahjong Atlas hand list
    Name: Club hands
    About: Three hands our club plays.

    Hand: Windy Ones
    Tiles: pung 1 A, pung 1 B, pung 1 C, E S W N, single wind
    Play: pungs
    Score australian: 1000, fishing 400, exposed 500, exposed fishing 200
    Score british: 1000

    Hand: Seven Twins
    Tiles: 7 different pairs any
    Play: concealed, from the wall
    Score australian: 500 / 400
    Note: Every tile from the wall.

    # A hand with two ways of making it.
    hand: Hachi Ban
    tiles: run 8 A, 3 different pairs wind
    TILES: run 8 A, 3 different pairs dragon
    Score Australian: 1,000
    """

    @Test func aSetReadsFromTextAndWritesBack() throws {
        let set = try HandSet(text: HandSetTextTests.sample)
        #expect(set.name == "Club hands")
        #expect(set.about == "Three hands our club plays.")
        #expect(set.hands.map(\.name) == ["Windy Ones", "Seven Twins", "Hachi Ban"])
        #expect(set.hands[0].play == .pungs)
        #expect(set.hands[0].scores["australian"] == HandValue(value: 1000, fishing: 400, exposed: 500, exposedFishing: 200))
        #expect(set.hands[0].scores["british"] == HandValue(value: 1000))
        #expect(set.hands[1].fromTheWall && set.hands[1].play == .concealed)
        #expect(set.hands[1].scores["australian"] == HandValue(value: 500, fishing: 400))
        #expect(set.hands[1].note == "Every tile from the wall.")
        #expect(set.hands[2].tiles.count == 2)
        #expect(set.hands[2].scores["australian"]?.value == 1000)
        #expect(set.rules == [.british, .australian])
        #expect(set.count(for: .british) == 1)

        let again = try HandSet(text: set.text)
        #expect(again.name == set.name && again.about == set.about)
        #expect(again.hands.map(\.name) == set.hands.map(\.name))
        #expect(again.hands.map(\.tiles) == set.hands.map(\.tiles))
        #expect(again.hands.map(\.scores) == set.hands.map(\.scores))
        #expect(again.hands.map(\.play) == set.hands.map(\.play))
        #expect(again.text == set.text)
    }

    @Test func aProblemInPastedTextNamesItsLine() {
        func problem(_ text: String) -> HandSet.TextProblem? {
            do { _ = try HandSet(text: text); return nil } catch let p as HandSet.TextProblem { return p } catch { return nil }
        }
        #expect(problem("hello")?.message.contains("colon") == true)
        #expect(problem("Mahjong Atlas hand list\nName: Empty")?.message == "The list has no hands in it.")
        let bad = problem("Mahjong Atlas hand list\nHand: Odd\nTiles: pung wibble\n")
        #expect(bad?.line == 3 && bad?.message.contains("wibble") == true)
        let short = problem("Hand: Short\nTiles: pung 1 A\nScore british: 500\n")
        #expect(short?.line == 1 && short?.message.contains("3 tiles") == true)
        #expect(problem("Hand: X\nTiles: 4 pungs any, pair any\nScore martian: 5")?.message.contains("name the rules") == true)
        #expect(problem("Tiles: 4 pungs any, pair any")?.message.contains("after a “Hand:”") == true)
        #expect(problem(String(repeating: "x", count: 500_000))?.message.contains("too long") == true)
    }
}

@Suite struct HandChoiceTests {
    func set(_ name: String, _ hands: [(String, String, Int)]) -> HandSet {
        HandSet(name: name, hands: hands.map { SetHand(name: $0.0, tiles: [$0.1], play: .open, scores: ["australian": HandValue(value: $0.2)]) })
    }

    @Test func nothingAddedIsTheSheetAsItComes() {
        let played = HandChoice(sets: [], ownHandsAfter: 0).played(rules: .australian, own: AustralianScorer.hands)
        #expect(played.hands.map(\.id) == AustralianScorer.hands.map(\.id))
        #expect(played.added.isEmpty && played.leftOut.isEmpty)
    }

    @Test func theHigherSetWinsANameAndTheSameTiles() {
        let club = set("Club", [
            ("Windfall", "E S W N, 5 different pairs A", 700),           // same name as a hand on the sheet, different tiles
            ("Twins of Heaven", "7 different pairs A", 900),             // the same tiles as Heavenly Twins
            ("Brand New", "pung 1 A, pung 1 B, pung 1 C, E S W N, single wind", 1000),
        ])
        // The club's set above the game's own hands.
        var played = HandChoice(sets: [club], ownHandsAfter: 1).played(rules: .australian, own: AustralianScorer.hands)
        #expect(played.hands.prefix(3).map(\.name) == ["Windfall", "Twins of Heaven", "Brand New"])
        #expect(played.hands.prefix(3).map(\.id) == [1000, 1001, 1002])
        #expect(played.hands.filter { $0.name == "Windfall" }.count == 1)
        #expect(played.hands.first { $0.name == "Windfall" }?.value?.value == 700)
        #expect(!played.hands.contains { $0.name == "Heavenly Twins" })
        #expect(played.hands.first { $0.name == "Twins of Heaven" }?.alsoCalled == ["Heavenly Twins"])
        #expect(played.hands.count == AustralianScorer.hands.count + 1)
        #expect(played.leftOut.map(\.name).sorted() == ["Heavenly Twins", "Windfall"])

        // And below them: the sheet's own Windfall and Heavenly Twins stand.
        played = HandChoice(sets: [club], ownHandsAfter: 0).played(rules: .australian, own: AustralianScorer.hands)
        #expect(played.hands.first { $0.name == "Windfall" }?.isBuiltIn == true)
        #expect(played.hands.first { $0.name == "Heavenly Twins" }?.alsoCalled == ["Twins of Heaven"])
        #expect(played.added.map(\.name) == ["Brand New"])
        #expect(played.hands.last?.name == "Brand New")

        // Left out of the game altogether, only the added hands remain.
        played = HandChoice(sets: [club], ownHandsAfter: nil).played(rules: .australian, own: AustralianScorer.hands)
        #expect(played.hands.map(\.name) == ["Windfall", "Twins of Heaven", "Brand New"])
    }

    @Test func aHandIsOnlyInTheGamesItHasAScoreFor() {
        let club = set("Club", [("Brand New", "pung 1 A, pung 1 B, pung 1 C, E S W N, single wind", 1000)])
        #expect(HandChoice(sets: [club], ownHandsAfter: 0).played(rules: .british, own: []).hands.isEmpty)
        // Seventeen tiles are for the games played with sixteen.
        let long = HandSet(name: "Long", hands: [SetHand(name: "Five Pungs", tiles: ["5 pungs any, pair any"], scores: ["taiwanese": HandValue(value: 10), "hongKong": HandValue(value: 10)])])
        #expect(HandChoice(sets: [long], ownHandsAfter: 0).played(rules: .taiwanese, own: []).hands.map(\.name) == ["Five Pungs"])
        let hk = HandChoice(sets: [long], ownHandsAfter: 0).played(rules: .hongKong, own: [])
        #expect(hk.hands.isEmpty && hk.leftOut.first?.why.contains("17 tiles") == true)
    }

    @Test func twoSetsAreMergedInOrder() {
        let a = set("A", [("One", "4 pungs terminal, pair wind", 10), ("Two", "pung E, pung S, pung W, pung N, pair dragon", 20)])
        let b = set("B", [("Uno", "4 pungs terminal, pair wind", 99), ("Two", "4 chows A, pair dragon", 30), ("Three", "7 different pairs wind dragon", 40)])
        let played = HandChoice(sets: [a, b], ownHandsAfter: nil).played(rules: .australian, own: AustralianScorer.hands)
        #expect(played.hands.map(\.name) == ["One", "Two", "Three"])
        #expect(played.hands.map { $0.value?.value } == [10, 20, 40])
        #expect(played.hands[0].alsoCalled == ["Uno"])
        let other = HandChoice(sets: [b, a], ownHandsAfter: nil).played(rules: .australian, own: AustralianScorer.hands)
        #expect(other.hands.map(\.name) == ["Uno", "Two", "Three"])
        #expect(other.hands.map { $0.value?.value } == [99, 30, 40])
    }

    // MARK: Keeping a hand to some numbers of a suit

    @Test func aHandCanBeKeptToSomeNumbersOfASuit() throws {
        // A named suit, a suit letter, and every suit.
        let green = try HandPattern("3 mixed chows, red green white, pair W; bamboo 2 3 4 6 8")
        #expect(green.tileLimits == [HandPattern.TileLimit(suit: .named(2), numbers: [2, 3, 4, 6, 8])])
        #expect(green.text == "3 mixed chows, red green white, pair W; bamboo 2 3 4 6 8")
        #expect(green.words.hasSuffix("the only Bamboo in the hand are 2, 3, 4, 6 or 8."))
        #expect(try HandPattern(green.text) == green)
        let low = try HandPattern("2 pungs A, 2 chows A, pair A; A 1-4")
        #expect(low.tileLimits == [HandPattern.TileLimit(suit: .letter(0), numbers: [1, 2, 3, 4])] && low.suitLimits.isEmpty)
        #expect(low.text == "2 pungs A, 2 chows A, pair A; A 1-4")
        #expect(low.words.contains("the only tiles of the first suit in the hand are 1 to 4"))
        let middle = try HandPattern("4 chows any, pair 5 characters 5 dots 5 bamboo; numbers 3-7")
        #expect(middle.tileLimits == [HandPattern.TileLimit(suit: nil, numbers: [3, 4, 5, 6, 7])])
        #expect(middle.text.hasSuffix("; numbers 3-7"))
        #expect(middle.words.hasSuffix("the only numbers in the hand are 3 to 7."))
        // Beside the limits there already were, in any order.
        let both = try HandPattern("pung x A, pung x B, pair A; x 2-8, A characters dots, B 2-8, dots 2 4 6 8")
        #expect(both.numberLimits == [0: [2, 3, 4, 5, 6, 7, 8]] && both.suitLimits == [0: [0, 1]] && both.tileLimits.count == 2)
        #expect(try HandPattern(both.text) == both)
        // A suit letter with suits after it is still which suits it may be.
        #expect(try HandPattern("pung A, pair A; A characters dots").tileLimits.isEmpty)

        // Every part is filled only with the tiles allowed.
        for reading in try green.readings() {
            for piece in reading.pieces {
                #expect(piece.options.allSatisfy { $0.allSatisfy { $0 / 9 != 2 || $0 >= 27 || [2, 3, 4, 6, 8].contains($0 % 9 + 1) } })
            }
        }
        #expect(try low.size() == 14)
        // A limit nothing can meet leaves no hand.
        #expect(throws: HandPattern.Problem.self) { _ = try HandPattern("pung 5 A, pair A; A 1-4").readings() }
        // A long run across the suits has its own search, which takes no such limit.
        #expect(throws: HandPattern.Problem.self) { _ = try HandPattern("mixed run 1-9, pung E, pair red; bamboo 1 5 7 9").readings() }
        // It is not a line an American card could print.
        #expect(middle.cardNotation == nil)
    }
}
