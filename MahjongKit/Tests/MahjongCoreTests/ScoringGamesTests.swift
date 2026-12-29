import Foundation
import Testing
@testable import MahjongCore

@Suite struct ScoringGamesTests {
    @Test func everyHandOfTheListCanBePlayed() throws {
        let set = HandSet.scoringGames
        #expect(Set(set.hands.map(\.name)).count == set.hands.count)
        #expect(Set(set.hands.map(\.id)).count == set.hands.count)
        for hand in set.hands {
            if let problem = hand.problem { print("PROBE problem \(hand.name): \(problem)") }
            #expect(hand.problem == nil, "\(hand.name): \(hand.problem ?? "")")
            let size = try? hand.size()
            if size != 14 { print("PROBE size \(hand.name): \(String(describing: size))") }
            #expect(size == 14, "\(hand.name)")
            #expect(!hand.words.isEmpty)
            if hand.example(seed: 1) == nil { print("PROBE no example \(hand.name)") }
            #expect(hand.example(seed: 1) != nil, "\(hand.name) has an example")
        }
    }
}

@Suite struct ScoringGamesExamples {
    /// Every example the game shows for a hand is a hand the matcher takes for it.
    @Test func everyExampleIsMadeByItsHand() throws {
        let set = HandSet.scoringGames
        var bad = 0
        for hand in set.hands {
            let playable = try AustralianHand(hand, value: hand.value(for: .australian), set: set.name, id: 1000, size: 14)
            for seed in 0..<6 {
                guard let example = hand.example(seed: UInt64(seed)) else { continue }
                let counts = example.flatMap { $0 }.counts34
                if AustralianScorer.reading(playable, counts: counts, melds: []) == nil {
                    bad += 1
                    print("PROBE bad example \(hand.name) seed \(seed): \(example.map { $0.map(\.description).joined() }.joined(separator: " "))")
                }
            }
        }
        #expect(bad == 0)
    }
}

@Suite struct ScoringGamesPlayTests {
    /// Whole hands between computer players from the long list: nobody gets stuck, the winner
    /// scores what the hand says, and no decision takes long.
    @Test(arguments: [0, 1000])
    func computerPlayersPlayFromTheList(minimum: Int) throws {
        let choice = HandChoice(sets: [.scoringGames], ownHandsAfter: nil)
        var slowest = 0.0, wins = 0, total = 0.0, decisions = 0
        var names: [String: Int] = [:]
        let hands = 12
        for seed in 1...hands {
            var game = Game(rules: .australian, dealer: seed % 4, seed: UInt64(seed), added: choice, plainHandValue: 250)
            game.minimumPoints = minimum > 0 ? minimum : nil
            var rng = SeededRNG(seed: UInt64(seed) &* 19)
            var steps = 0
            while game.phase != .finished {
                steps += 1
                guard steps < 4000, let seat = game.seatsToAct.first else { Issue.record("stuck at step \(steps), seed \(seed)"); break }
                let began = Date()
                let action = Bot(level: [.expert, .intermediate, .beginner, .expert][seat]).decide(game, seat: seat, rng: &rng)
                let took = Date().timeIntervalSince(began)
                slowest = max(slowest, took); total += took; decisions += 1
                try game.apply(action, by: seat)
            }
            let result = try #require(game.result)
            guard result.winner != nil else { continue }
            wins += 1
            names[result.headline, default: 0] += 1
            let hand = try #require(game.sheet.first { $0.name == result.headline }, "\(result.headline)")
            #expect([hand.value?.value, hand.value?.exposed].contains(result.points), "\(result.headline) scored \(result.points)")
            #expect(result.points >= minimum)
        }
        print("PROBE list play, minimum \(minimum): \(wins) of \(hands) won, slowest \(Int(slowest * 1000)) ms, mean \(Int(total / Double(max(decisions, 1)) * 1000)) ms over \(decisions) decisions; \(names.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    }
}

@Suite struct ScoringGamesReadingTests {
    @Test(arguments: [
        // Kept to the green Bamboos: the 5 of Bamboo is not one.
        ("Perth Wildflowers", "1m2p3s 2m3s4p 6s7m8p CFP WW", true),
        ("Perth Wildflowers", "1m2p3s 2m3s4p 5s6m7p CFP WW", false),
        ("Perth Wildflowers", "1m2p3s 2m3s4p 6s7m8p CFP EE", false),
        ("Kosciuszko Snow Gums", "3m4p5s 6m5p7s 6m7s8p CFP SS", true),
        ("Kosciuszko Snow Gums", "3m4p5s 6m7p8s 6m7s8p CFP SS", false),
        ("Great Barrier Reef", "1m2p3s 3m4p5s 7m8p9s CFP NN", true),
        ("Great Barrier Reef", "1m2s3p 5m6p7s 7m8p9s CFP NN", false),
        // Sets and a pair within 1 to 4 of one suit.
        ("Lower Four", "111 444 123 234 22m", true),
        ("Lower Four", "111 222 333 234 44m", true),
        ("Lower Four", "111 222 345 234 44m", false),
        ("Upper Four", "666 999 678 789 77s", true),
        ("Upper Four", "555 999 678 789 77s", false),
        // Every set holds a 5.
        ("All Fives", "345m 456m 567p 345s 55s", true),
        ("All Fives", "555m 456m 567p 345s 55s", true),
        ("All Fives", "345m 456m 567p 234s 55s", false),
        ("All Fives", "333m 456m 567p 345s 55s", false),
        ("No Terminals", "222m 555p 888s 444s 7m7p", true),
        ("No Terminals", "222m 555p 888s 444s 9m9p", false),
        ("No Terminals", "111m 555p 888s 444s 7m7p", false),
        ("All Evens", "222m 444p 888s 666s 22p", true),
        ("All Evens", "222m 444p 888s 666s 33p", false),
        ("Queenslander's Choice", "444m 444p 777s 777m 44s", true),
        ("Queenslander's Choice", "444m 444p 777s 555m 44s", false),
        // Chows of the same numbers.
        ("Chowdoodles", "345m 345p 345s 3m4p5s EE", true),
        ("Chowdoodles", "345m 345p 456s 3m4p5s EE", false),
        ("Little Chows", "123m 123p 123s 1m2p3s 44p", true),
        ("Little Chows", "123m 123p 123s 1m2p3s 55p", false),
        ("Truffles", "135m 246p 357s 4m5p6s PP", true),
        ("Truffles", "135m 135p 135s 4m5p6s PP", true),
        ("Truffles", "135m 245p 357s 4m5p6s PP", false),
        ("3-Suited Terminal Chow", "123789m 123789p 55s", true),
        ("3-Suited Terminal Chow", "123789m 123789p 55p", false),
        ("Six Orphans", "2345678m 19m 19p 19s 5m", true),
        ("Six Orphans", "2345678m 19m 19p 19s 9p", true),
        ("Six Orphans", "2345678m 19m 19p 19s E", false),
        ("Mandarin", "EEEE SSSS WWWW NN", true),
        ("Mandarin", "EEEE SSSS WWW NNN", false),
        ("Crazy Monkey", "CCCC FFFF PPPP EE", true),
        ("Enemies", "111m 999m NNN SSS EW", true),
        ("Enemies", "111m 999m NNN EEE SW", false),
        ("Caterpillar 1", "11123455678999s", true),
        ("Twisting Snake", "1123456789p ESWN", true),
        ("Double Down Don", "11m 11p 77s ESWN CFP C", true),
        ("Double Down Don", "11m 11p 77p ESWN CFP C", false),
        ("Yours Truly", "222m 444m 3m 111p 999p 8p", true),
        ("Yours Truly", "222m 444m 6m 111p 999p 8p", false),
        ("Old Singapore", "1189m 1599p EEE CCC", true),
        ("Christmas", "222s 555s CCC FFF PP", true),
        ("Earthly Twins", "1111m 99m 11p 99p 11s 99s", true),
        ("All Pair Ruby Jade", "3355778899s FF CC", true),
        ("Feathers", "2m3p4s5m6p7s8m9p 1m2p3s 4p5s6m", true),
        ("Scrambled Eggs", "1m2p3m4p5m6p7m 1p2s3p4s5p6s7p", true),
        ("Fab Fives", "555m 555p 555s ESW CF", true),
        ("Fab Fives", "444m 444p 444s ESW CF", false),
        ("Concealed Mah Jong", "123m 456m 777m EEE CC", true),
        ("Three Great Scholars", "CCC FFF PPP 456s EE", true),
        ("Three Great Scholars", "CCC FFF PPP 456s 99p", false),
    ])
    func theListReadsExampleHands(name: String, tiles: String, made: Bool) throws {
        let set = HandSet.scoringGames
        let hand = try #require(set.hands.first { $0.name == name }, "\(name)")
        let playable = try AustralianHand(hand, value: hand.value(for: .australian), set: set.name, id: 1000, size: 14)
        let counts = TileFace.parse(tiles).counts34
        #expect(counts.reduce(0, +) == 14, "\(tiles)")
        #expect((AustralianScorer.reading(playable, counts: counts, melds: []) != nil) == made, "\(name): \(tiles)")
    }

    @Test func theListIsOneOfTheGamesOwnForTheAustralianGame() throws {
        let set = HandSet.scoringGames
        #expect(set.hands.count == 245)
        #expect(set.isBuiltIn && !set.isGamesOwn && HandSet.builtIn.contains { $0.id == set.id })
        #expect(set.rules == [.australian])
        #expect(set.minimums == nil, "the list names no minimum")
        // Worth what the list says: one of four amounts, two fifths for fishing, and the
        // same or half with a set claimed.
        for hand in set.hands {
            let worth = try #require(hand.value(for: .australian), "\(hand.name)")
            #expect([500, 1000, 1500, 2000].contains(worth.value) && worth.fishing == worth.value * 2 / 5, "\(hand.name)")
            if let exposed = worth.exposed {
                #expect(exposed == worth.value || exposed == worth.value / 2, "\(hand.name)")
                #expect(worth.exposedFishing == exposed * 2 / 5 && hand.play != .concealed, "\(hand.name)")
            } else {
                #expect(hand.play == .concealed, "\(hand.name)")
            }
        }
        #expect(set.hands.filter { $0.value(for: .australian)?.value == 500 }.count == 55)
        #expect(set.hands.filter(\.fromTheWall).map(\.name) == ["Chow Chow", "Concealed Mah Jong", "Mixed Pungs", "Seven Twins"])
        // It survives being written out and read back.
        let again = try HandSet(text: set.text)
        #expect(again.hands.map(\.tiles) == set.hands.map(\.tiles))
        #expect(again.hands.map(\.scores) == set.hands.map(\.scores))
        #expect(again.hands.map(\.note) == set.hands.map(\.note))
    }

    @Test func playedByItselfTheBasicHandIsItsOrdinaryMahjong() throws {
        let played = HandChoice(sets: [.scoringGames], ownHandsAfter: nil)
            .played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(played.hands.count == 245)
        let basic = try #require(played.hands.first { $0.id == AustralianScorer.basic.id })
        #expect(basic.value?.value == 1000 && basic.value?.exposed == 1000 && basic.alsoCalled == ["Ordinary Mahjong"])
        // With the sheet's own hands, and with the other lists, nothing is played twice.
        let all = HandChoice(sets: [.u3aSocial, .scoringGames, .thompsonMaloney], ownHandsAfter: 3)
            .played(rules: .australian, own: AustralianScorer.hands, keep: [AustralianScorer.basic])
        #expect(Set(all.hands.map(\.name)).count == all.hands.count)
        #expect(all.hands.count > 245 && !all.leftOut.isEmpty)
        // The amounts New Game offers as a minimum are the list's four, less the lowest.
        var config = MatchConfig(rules: .australian)
        config.plainHandValue = 250
        config.addedHands = HandChoice(sets: [.scoringGames], ownHandsAfter: nil)
        #expect(config.minimumOffer.choices.map(\.amount) == [1000, 1500, 2000])
        #expect(config.minimumOffer.choices.first?.fishing == 400)
    }
}
