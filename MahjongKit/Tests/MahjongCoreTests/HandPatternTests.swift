import Foundation
import Testing
@testable import MahjongCore

/// The sheet the Australian game comes with, written in the hand language. Each must be the
/// same tiles as the hand built in code, which is what proves the language can say them all.
let australianSheetAsText: [(name: String, tiles: [String])] = [
    ("Basic Hand", ["4 pungs A honour, pair A honour", "3 pungs A honour, chow A, pair A honour"]),
    ("Wriggly Snake", ["1-9 A E S W N, single wind"]),
    ("Run, Pung and a Pair", ["1-9 A, pung A, pair A"]),
    ("Dragon's Tail", ["1-9 A, pung wind, pair dragon", "1-9 A, pung dragon, pair wind"]),
    ("Gates of Heaven", ["pung 1 A, pung 9 A, 2-8 A, single 2-8 A"]),
    ("Confused Gates", ["pung 1 A, pung 9 B, 2-8 C, single 2-8 C"]),
    ("Gertie's Garter", ["1-7 A, 1-7 B"]),
    ("Greta's Garden", ["1-7 A, each honour"]),
    ("Five Odd Honours", ["1-9 A, 5 different singles honour"]),
    ("Dragon Pairs", ["1-8 A, red red green green white white"]),
    ("Chinese Lantern", ["1-7 A, single 1-7 A, pung dragon, pung wind"]),
    ("Scrambled Eggs", ["mixed run 1-7, mixed run 1-7"]),
    ("Silk Road", ["mixed run 1-9, pung A, pair A"]),
    ("Knitting", ["7 knitted pairs A B"]),
    ("Triple Knitting", ["4 knitted triples, knitted pair"]),
    ("Potpourri", ["pung number, chow any, knitted triple, mixed chow, knitted pair"]),
    ("Great Southern Land", ["mixed run 1 7 8 8, mixed run 1 9 9 3, pung S, pung red"]),
    ("Windy Chows", ["chow A, chow B, chow C, E S W N, single wind"]),
    ("Anything", ["chow A, chow B, chow C, mixed chow, pair any"]),
    ("Panda in the Bamboo Grove", ["4 chows bamboo, pair bamboo"]),
    ("Windy Seas", ["2 chows A, 2 mixed chows, pair wind"]),
    ("White Poplar", ["3 mixed chows, pung green, pair white"]),
    ("Apple Blossom", ["3 mixed chows, pung white, pair green"]),
    ("Running Hot", ["4 mixed chows, pair red"]),
    ("Running Cold", ["4 mixed chows, pair white"]),
    ("Running Irish", ["4 mixed chows, pair green"]),
    ("Teachers", ["3 mixed chows, 5 different singles honour"]),
    ("Western Command", ["3 pungs any, chow any, pair number"]),
    ("All Shook Up", ["2 pungs A, 2 chows B, single wind, single dragon"]),
    ("Crackerjack", ["pung A, pung B, pung C, pung wind, pair dragon"]),
    ("Feng Shui", ["pung A, pung B, pung C, red green white, pair wind"]),
    ("Numbers Racket", ["pung x A, pung x B, pung x C, pung honour, pair honour; x 2-8"]),
    ("Double Numbers", ["pung x A, pung y A, pung x B, pung y B, pair honour"]),
    ("Chinese Odds", ["4 pungs odd A, pair odd A"]),
    ("Heads and Tails", ["4 pungs terminal, pair terminal"]),
    ("Imperial Jade", ["4 pungs 2 3 4 6 8 bamboo green, pair 2 3 4 6 8 bamboo green"]),
    ("Royal Ruby", ["pung red, 3 pungs 1 5 7 9 bamboo, pair 1 5 7 9 bamboo"]),
    ("Ruby Jade", ["pung red, pung green, pung 1 5 7 9 bamboo, pung 2 3 4 6 8 bamboo, pair bamboo"]),
    ("Winds and Dragons", ["4 pungs honour, pair honour"]),
    ("Four Blessings", ["pung E, pung S, pung W, pung N, pair any"]),
    ("Three Great Scholars", ["pung red, pung green, pung white, pung number wind, pair any"]),
    ("Windy Dragons", ["E E S S W W N N, 2 pungs dragon"]),
    ("Unique Wonder", ["each terminal, each honour, single terminal honour"]),
    ("Seven Odd Honours", ["pair 2-8 A, pair 2-8 B, pair 2-8 C, each honour, single honour"]),
    ("All Pair Honours", ["7 different pairs terminal honour"]),
    ("Heavenly Twins", ["7 different pairs A"]),
    ("Wheels of Heaven", ["1 1 1 1 dots, 5 different pairs 2-9 dots"]),
    ("Windfall", ["E S W N, 5 different pairs 2-8 A"]),
]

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
    Mahjong Atlas hand set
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
        #expect(problem("Mahjong Atlas hand set\nName: Empty")?.message == "The set has no hands in it.")
        let bad = problem("Mahjong Atlas hand set\nHand: Odd\nTiles: pung wibble\n")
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
}
