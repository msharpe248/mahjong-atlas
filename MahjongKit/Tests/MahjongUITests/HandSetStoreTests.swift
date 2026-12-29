import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

@MainActor
@Suite struct HandSetStoreTests {
    func settings() -> AppSettings {
        let name = "handsets.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return AppSettings(defaults: defaults)
    }

    @Test func theLibraryHoldsThePlayersSetsBesideTheGames() throws {
        let library = HandSetLibrary(saves: false)
        #expect(library.mine.isEmpty)
        #expect(library.all.map(\.id) == ["thompson-maloney", "u3a-social", "scoring-games"])
        // A new set, and a copy of the game's, each with a name of its own.
        let made = library.new()
        #expect(made.name == "My hands" && library.new().name == "My hands 2")
        let copy = library.copy(.thompsonMaloney)
        #expect(copy.name == "Thompson & Maloney copy" && copy.hands.count == 84 && !copy.isBuiltIn)
        #expect(Set(copy.hands.map(\.id)).isDisjoint(with: Set(HandSet.thompsonMaloney.hands.map(\.id))))
        // The game's own set cannot be changed or removed by saving over it.
        var changed = HandSet.thompsonMaloney
        changed.hands = []
        library.save(changed)
        #expect(library.set("thompson-maloney")?.hands.count == 84)
        // Pasted text joins the library; text that cannot be read does not.
        let pasted = try library.add(text: "Mahjong Atlas hand list\nName: My hands\nHand: Knitting\nTiles: 7 knitted pairs A B\nScore hongkong: 6\n")
        #expect(pasted.name == "My hands 3" && library.mine.count == 4)
        #expect(throws: HandSet.TextProblem.self) { try library.add(text: "Hand: Odd\nTiles: pung wibble\n") }
        #expect(library.mine.count == 4)
        library.remove(pasted.id)
        #expect(library.set(pasted.id) == nil)
    }

    @Test func theGamesOwnHandsAreListsToCopyButNotToAdd() {
        let library = HandSetLibrary(saves: false)
        // They can be opened by name, and are not among the lists New Game offers.
        #expect(library.set("australian-sheet")?.hands.count == AustralianScorer.hands.count)
        #expect(library.set("american-card")?.hands.count == CardDefinition.standard.hands.count)
        #expect(!library.all.contains { $0.isGamesOwn })
        // Saving over one changes nothing.
        var changed = HandSet.australianSheet
        changed.hands = []
        library.save(changed)
        #expect(library.mine.isEmpty && library.set("australian-sheet")?.hands.isEmpty == false)
        // A copy is the player's own, with a name of its own, and New Game offers it for its game.
        let copy = library.copy(.australianSheet)
        #expect(copy.name == "Australian Sheet copy" && !copy.isBuiltIn && !copy.isGamesOwn)
        #expect(library.all.contains { $0.id == copy.id })
        #expect(copy.count(for: .australian) == AustralianScorer.hands.count && copy.count(for: .british) == 0)
        var pick = HandPick()
        pick.order = [copy.id, HandPick.own]
        pick.ownOn = false
        let choice = pick.choice(from: library.all, rules: .australian)
        #expect(choice?.sets.map(\.id) == [copy.id] && choice?.ownHandsAfter == nil)
        // A list of the same name as one of the games' own gets another.
        #expect(library.freeName("American Card") == "American Card 2")
    }

    @Test func aChoiceOfSetsIsRememberedForEachSetOfRules() {
        let s = settings()
        #expect(s.handPick(for: .australian).isUsual)
        var pick = HandPick()
        pick.order = ["thompson-maloney", HandPick.own]
        s.setHandPick(pick, for: .australian)
        #expect(s.handPick(for: .australian) == pick)
        #expect(s.handPick(for: .british).isUsual)
        // Back to the usual choice stores nothing.
        s.setHandPick(HandPick(), for: .australian)
        #expect(s.handPick(for: .australian).isUsual)
    }

    @Test func aPickBecomesTheChoiceAGameIsDealtWith() {
        let library = HandSet.builtIn + [DemoScenes.sampleSet]
        var pick = HandPick()
        // Nothing switched on: the game as it comes.
        #expect(pick.choice(from: library, rules: .australian) == nil)
        // A set above the sheet's own hands.
        pick.order = ["thompson-maloney", HandPick.own]
        var choice = pick.choice(from: library, rules: .australian)
        #expect(choice?.sets.map(\.id) == ["thompson-maloney"] && choice?.ownHandsAfter == 1)
        // Below them, with a second set on top.
        pick.order = ["sample-set", HandPick.own, "thompson-maloney"]
        choice = pick.choice(from: library, rules: .australian)
        #expect(choice?.sets.map(\.id) == ["sample-set", "thompson-maloney"] && choice?.ownHandsAfter == 1)
        // The sheet's own hands left out.
        pick.ownOn = false
        #expect(pick.choice(from: library, rules: .australian)?.ownHandsAfter == nil)
        // Only a game played from a sheet or a card can leave its own hands out.
        #expect(pick.choice(from: library, rules: .british)?.ownHandsAfter != nil)
        // A set with no hands for the rules is not part of the choice, and one that is gone is skipped.
        pick.order = ["thompson-maloney", "deleted", HandPick.own]
        pick.ownOn = true
        #expect(pick.choice(from: library, rules: .hongKong) == nil)
        #expect(pick.choice(from: library, rules: .american) == nil)
        pick.order = ["sample-set", HandPick.own]
        #expect(pick.choice(from: library, rules: .american)?.sets.map(\.id) == ["sample-set"])
        #expect(pick.choice(from: library, rules: .hongKong)?.sets.map(\.id) == ["sample-set"])
    }

    @Test func aPartGoesThroughTheFormAndComesBackTheSame() throws {
        let texts = [
            "1-9 A E S W N", "single wind", "pung 1 A", "4 pungs honour", "7 different pairs terminal honour", "pair 2 3 4 6 8 bamboo green",
            "chow A", "2 chows bamboo", "chow 123 dots", "chow any", "run 8 A", "run 4 any", "3 mixed chows", "7 knitted pairs A B",
            "knitted pair", "4 knitted triples", "mixed run 1-7", "pung dragon of A", "pung own", "kong flower", "quint x A",
        ]
        for text in texts {
            let item = try #require(try HandPattern(text).items.first, "\(text)")
            let draft = PartDraft(item)
            guard case .success(let back) = draft.item else { Issue.record("\(text) did not come back from the form"); continue }
            #expect(HandPattern(items: [back]).text == HandPattern(items: [item]).text, "\(text)")
        }
        // Where numbers are typed, nothing means every number, and so do the words for it.
        let every = (1...9).map(HandPattern.Rank.number)
        for typed in ["", "  ", "all", "All", "any", "every number", "1-9"] {
            #expect(HandPattern.ranks(from: typed) == every, "“\(typed)”")
        }
        #expect(HandPattern.ranks(from: "all 12") == nil && HandPattern.ranks(from: "wibble") == nil)
        var anyChow = PartDraft()
        anyChow.shape = .chow
        anyChow.chowNumbers = "any"
        guard case .success(let chow) = anyChow.item else { Issue.record("a chow of any numbers is a part"); return }
        anyChow.chowNumbers = ""
        guard case .success(let plain) = anyChow.item else { Issue.record("a chow with no numbers given is a part"); return }
        #expect(HandPattern(items: [chow]).text == HandPattern(items: [plain]).text)
        // An empty form says what is missing; so does a chow of numbers not in a row.
        var draft = PartDraft()
        if case .success = draft.item { Issue.record("a pung of nothing is not a part") }
        draft.shape = .chow
        draft.chowNumbers = "1 3 5"
        #expect(throws: Never.self) { _ = draft.item }
        draft.chowNumbers = "12"
        if case .success = draft.item { Issue.record("a chow of two numbers is not a part") }
    }

    @Test func theUsualChoicesOfTileAreSaidInTheLanguagesOwnWords() {
        #expect(TileChoice.anyTile.terms == [.any])
        #expect(TileChoice.anyNumbered.terms == [.numbers])
        #expect(TileChoice(numbers: [1, 9]).terms == [.terminals])
        #expect(TileChoice(winds: TileChoice.everyWind).terms == [.winds])
        #expect(TileChoice(dragons: TileChoice.everyDragon).terms == [.dragons])
        #expect(TileChoice(winds: TileChoice.everyWind, dragons: TileChoice.everyDragon).terms == [.honours])
        #expect(TileChoice(suit: .a, numbers: TileChoice.everyNumber).terms == [.suited((1...9).map(HandPattern.Rank.number), .letter(0))])
        #expect(TileChoice(suit: .bamboo, numbers: [2, 3, 4, 6, 8], dragons: [1]).terms == [.suited([2, 3, 4, 6, 8].map(HandPattern.Rank.number), .named(2)), .dragon(1)])
        // Some numbers in any suit are those numbers in each of the three.
        #expect(TileChoice(numbers: [2, 5, 8]).terms.count == 3)
        // Each comes back from its words as it went in.
        let choices = [TileChoice.anyTile, .anyNumbered, TileChoice(numbers: [1, 9]), TileChoice(numbers: [2, 5, 8]), TileChoice(winds: [0, 2]),
                       TileChoice(suit: .c, numbers: [1, 9], winds: TileChoice.everyWind), TileChoice(suit: .dots, numbers: [5])]
        for choice in choices { #expect(TileChoice(terms: choice.terms) == choice, "\(choice.terms)") }
        var linked = TileChoice(suit: .b)
        linked.linked = 0
        linked.plus = 2
        #expect(linked.terms == [.suited([.letter(0, plus: 2)], .letter(1))] && TileChoice(terms: linked.terms) == linked)
        var withDragon = TileChoice(suit: .a, numbers: TileChoice.everyNumber)
        withDragon.suitDragon = true
        #expect(withDragon.terms.last == .dragonOf(.letter(0)) && TileChoice(terms: withDragon.terms) == withDragon)
        // What the pictures cannot say is left alone.
        #expect(TileChoice(terms: [.suited([.number(1)], .letter(0)), .suited([.number(9)], .letter(1))]) == nil)
        #expect(TileChoice(terms: [.suited([.number(1), .letter(0, plus: 0)], .letter(0))]) == nil)
    }

    @Test func everyChoiceInTheGamesOwnListsGoesThroughThePicturesUnchanged() throws {
        var seen = 0
        var unshown: [String] = []
        for list in HandSet.builtIn + [HandSet.australianSheet] {
            for hand in list.hands {
                for text in hand.tiles {
                    let pattern = try HandPattern(text)
                    var rebuilt = pattern
                    for (index, item) in pattern.items.enumerated() {
                        guard case .choice(let count, let different, let kind, let terms) = item else { continue }
                        seen += 1
                        guard let choice = TileChoice(terms: terms) else { unshown.append("\(hand.name): \(HandPattern(items: [item]).text)"); continue }
                        rebuilt.items[index] = .choice(count: count, different: different, kind: kind, of: choice.terms)
                    }
                    guard rebuilt != pattern else { continue }
                    let before = try AustralianHand(SetHand(name: hand.name, tiles: [pattern.text]), value: nil, set: "", id: 2000, size: 14)
                    let after = try AustralianHand(SetHand(name: hand.name, tiles: [rebuilt.text]), value: nil, set: "", id: 2001, size: 14)
                    #expect(AustralianScorer.sameTiles(before, after), "\(hand.name): \(pattern.text) became \(rebuilt.text)")
                }
            }
        }
        print("PROBE \(seen) choices, \(unshown.count) the pictures cannot show: \(unshown)")
        #expect(seen > 200 && unshown.count <= 2)
    }

    @Test func partsAreDrawnAsTheirTiles() throws {
        func block(_ text: String) throws -> (tiles: [TileGlyph], copies: Int, different: Bool) {
            PatternGlyphs.block(try #require(try HandPattern(text).items.first))
        }
        let east = TileGlyph.face(TileFace(index: 27))
        #expect(try block("pung E").tiles == [east, east, east])
        #expect(try block("pung wind").tiles == [TileGlyph](repeating: .wild(top: "?", bottom: "wind", tint: .none), count: 3))
        #expect(try block("pair any").tiles == [TileGlyph](repeating: .wild(top: "?", bottom: "any", tint: .none), count: 2))
        #expect(try block("kong 2-8 A").tiles.first == .wild(top: "2–8", bottom: "A", tint: .a))
        #expect(try block("pung 1 5 7 9 bamboo").tiles.first == .wild(top: "…", bottom: "Bam", tint: .bamboo))
        #expect(try block("pung x B").tiles.first == .wild(top: "x", bottom: "B", tint: .b))
        // A given number in a named suit is that tile and no other: the 5 of Bamboo.
        let five = TileGlyph.face(TileFace(index: 22))
        #expect(TileFace(index: 22).name().contains("5") && TileFace(index: 22).name().lowercased().contains("bamboo"))
        #expect(try block("pung 5 bamboo").tiles == [five, five, five])
        #expect(TileChoice(suit: .bamboo, numbers: [5]).onlyFace == TileFace(index: 22))
        #expect(SetHand(name: "Fives", tiles: ["pung 5 bamboo, 1-9 A, pair wind"]).example(seed: 1)?.joined().filter { $0 == TileFace(index: 22) }.count ?? 0 >= 3)
        let pungs = try block("4 pungs honour")
        #expect(pungs.copies == 4 && pungs.tiles.count == 3)
        #expect(try block("7 different pairs A").different)
        #expect(try block("chow 123 dots").tiles == [9, 10, 11].map { .face(TileFace(index: $0)) })
        #expect(try block("chow A").tiles.map(\.spoken) == ["n A", "n+1 A", "n+2 A"])
        #expect(try block("1-9 A").tiles.count == 9 && (try block("1-9 A").tiles.last) == .wild(top: "9", bottom: "A", tint: .a))
        #expect(try block("E S W N").tiles == (27...30).map { .face(TileFace(index: $0)) })
        #expect(try block("each terminal").tiles.count == 6)
        #expect(try block("run 4 A").tiles.count == 4 && (try block("mixed run 1-7").tiles.count) == 7)
        #expect(try block("knitted triple").tiles.count == 3 && (try block("knitted pair A B").tiles.count) == 2)
        // Every button under a hand starts a part that can be added as it is, but the one whose tiles are still to be picked.
        for start in PartStart.usual + PartStart.more {
            if case .failure = start.draft.item { #expect(start.id == "listed", "\(start.id)") }
            #expect(!PatternGlyphs.block(start.sample).tiles.isEmpty)
        }
    }

    @Test func everyHandThePicturesCanMakeHasAnExampleAndSaysSoIfItNeedsJokers() {
        // Four pungs and a pair, each chosen every way the pictures offer.
        var choices: [TileChoice] = []
        let numberSets: [Set<Int>] = [TileChoice.everyNumber, [1, 9], [5], []]
        let honourSets: [(Set<Int>, Set<Int>)] = [([], []), (TileChoice.everyWind, []), ([], TileChoice.everyDragon), ([0], [])]
        for suit in [TileChoice.Suit.any, .bamboo, .a, .b] { for numbers in numberSets { for (w, d) in honourSets {
            let c = TileChoice(suit: suit, numbers: numbers, winds: w, dragons: d)
            if !c.isEmpty { choices.append(c) }
        } } }
        var plain = 0, jokers = 0, never = 0
        for pung in choices { for pair in choices {
            let text = HandPattern(items: [.choice(count: 4, different: false, kind: .pung, of: pung.terms),
                                           .choice(count: 1, different: false, kind: .pair, of: pair.terms)]).text
            let hand = SetHand(name: "T", tiles: [text])
            let shown = hand.example(seed: 1)?.joined()
            if hand.problem != nil {
                never += 1
                #expect(shown == nil, "\(text)")
            } else if hand.needsJokers != nil {
                // The example is a hand of the American game, with jokers where the tiles run out.
                jokers += 1
                #expect(shown?.count == 14 && shown?.contains(.joker) == true, "\(text) should be shown with jokers")
            } else {
                plain += 1
                #expect(shown?.count == 14 && shown?.contains(.joker) == false, "\(text) should have an example")
            }
        } }
        print("PROBE four pungs and a pair: \(plain) from the tiles, \(jokers) only with jokers, \(never) never")
        #expect(plain > 1000 && jokers > 20 && never > 100)
    }

    @Test func theSampleSetAndItsExamplesAreSound() {
        let set = DemoScenes.sampleSet
        for hand in set.hands {
            #expect(hand.problem == nil, "\(hand.name)")
            for seed in 0..<6 {
                let example = hand.example(seed: UInt64(seed))
                #expect(example?.reduce(0) { $0 + $1.count } == 14, "\(hand.name), example \(seed)")
            }
        }
        // Every hand of the game's own set can be shown too.
        for hand in HandSet.thompsonMaloney.hands {
            #expect(hand.example(seed: 3)?.reduce(0) { $0 + $1.count } == 14, "\(hand.name)")
        }
        // The parts of a hand are said so that they read together.
        let said = try? HandPattern("pung 1 A, pung 1 B, pung 1 C, E S W N, single wind").partWords
        #expect(said?.prefix(3) == ["a pung or kong of 1 in one suit", "a pung or kong of 1 in a second suit", "a pung or kong of 1 in the third suit"])
    }

    @Test func gamesWithHandSetsAreCountedApart() {
        let s = settings()
        s.updateStats(for: .australian) { $0.handsPlayed += 3 }
        s.updateStats(for: .australian, withSets: true) { $0.handsPlayed += 1 }
        #expect(s.stats(for: .australian).handsPlayed == 3)
        #expect(s.stats(for: .australian, withSets: true).handsPlayed == 1)
        s.resetStats()
        #expect(s.stats(for: .australian, withSets: true).handsPlayed == 0)
    }
}
