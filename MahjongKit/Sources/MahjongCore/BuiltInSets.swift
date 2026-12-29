import Foundation

private typealias Row = (name: String, tiles: [String], play: SetHand.Play, value: Int, halved: Bool, wall: Bool)
private func row(_ name: String, _ value: Int, _ play: SetHand.Play, halved: Bool = false, wall: Bool = false, _ tiles: String...) -> Row {
    (name, tiles, play, value, halved, wall)
}
private func row(_ name: String, _ value: Int, wall: Bool = false, _ tiles: String...) -> Row {
    (name, tiles, .concealed, value, false, wall)
}

/// The hand lists the game comes with. They can be copied, but not changed.
extension HandSet {
    /// The lists that can be added to a game like any of the player's own.
    public static let builtIn: [HandSet] = [thompsonMaloney, u3aSocial, scoringGames]

    /// The hands two of the games are played from, as lists: the Australian sheet and the
    /// American card. They are there to be read and copied. A game already has its own, so
    /// these are not offered to be added to one; a copy is.
    public static let gamesOwn: [HandSet] = [australianSheet, americanCard]

    public var isBuiltIn: Bool { (HandSet.builtIn + HandSet.gamesOwn).contains { $0.id == id } }
    public var isGamesOwn: Bool { HandSet.gamesOwn.contains { $0.id == id } }

    /// The same hand always has the same identity, so that a list of them does not jump about.
    static func fixedID(_ list: Int, _ index: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-80%02d-%012d", list, index + 1))!
    }

    /// The special hands of the Western game as Thompson and Maloney list them, written in
    /// this game's own hand language from the synopsis of special hands in their book. Each is
    /// given the value the book gives it: 500, 1,000, 1,500 or 2,000, with two fifths of that
    /// for being left one tile away, and half where the book halves it for sets that were
    /// claimed. The hands the book scores by counting are not in it.
    ///
    /// In the British game the same hands are worth the limit of 1,000 at most.
    public static let thompsonMaloney: HandSet = {
        let green = "2 3 4 6 8 bamboo", red = "1 5 7 9 bamboo"
        let rows: [Row] = [
            // Winds and dragons
            row("Unique Wonder", 2000, "each terminal, each honour, single terminal honour"),
            row("Four Blessings", 1500, .pungs, "pung E, pung S, pung W, pung N, pair any"),
            row("Three Great Scholars", 1500, .pungs, "pung red, pung green, pung white, pung A, pair A"),
            row("Three Great Scholars, with a chow", 1500, .open, "pung red, pung green, pung white, chow A, pair A"),
            row("Mixed Pung", 1000, "4 pungs any, pair any"),
            row("All Winds and Dragons", 1000, .pungs, "4 pungs honour, pair honour"),
            row("Windy Dragons", 1000, .pungs, "E E S S W W N N, 2 pungs dragon"),
            row("Heads and Tails", 1000, .pungs, "4 pungs terminal, pair terminal"),

            // Runs in one suit
            row("Wriggly Snake", 1000, "1-9 A E S W N, single A wind"),
            row("Wriggly Dragon", 1000, "1-9 A, red green white, pair dragon"),
            row("Dragon's Run", 1500, "1-9 A, red green white, pair wind"),
            row("Five Odd Honours", 500, "1-9 A, 5 different singles honour"),
            row("Run, Pung & Pair", 1000, "1-9 A, pung A, pair A"),
            row("Grand Sequence", 1000, "1-9 A, 2 different singles A, pung honour"),
            row("Guardian Winds", 1000, "1-9 A, pung wind, pair wind"),
            row("Guardian Dragons", 1000, "1-9 A, pung dragon, pair dragon"),
            row("Dragon's Tail", 1000, .pungs, halved: true, "1-9 A, pung wind, pair dragon", "1-9 A, pung dragon, pair wind"),
            row("Hachi Ban", 1000, "run 8 A, 3 different pairs wind", "run 8 A, red red green green white white"),
            row("Greta's Garden", 1000, "1-7 A, each honour"),
            row("Greta's Dragon", 1000, "1-7 A, E S W N, pung dragon"),
            row("Gertie's Garter", 1000, "1-7 A, 1-7 B"),
            row("Red Lantern", 2000, .pungs, halved: true, "1-7 A, single 1-7 A, pung red, pung own"),
            row("Dragon's Teeth", 1000, .pungs, "pung red, pung white, 1-7 A, single 1-7 A; A characters dots",
                "pung red, pung white, 2-8 A, single 2-8 A; A characters dots"),
            row("Big Robert", 500, "run 4 A, run 4 B, run 4 C, pair honour"),
            row("Big Robert, matching runs", 1000, "x x+1 x+2 x+3 A, x x+1 x+2 x+3 B, x x+1 x+2 x+3 C, pair honour"),
            row("Yin Yang", 1000, "1 1 2 3 4 5 5 A, 5 5 6 7 8 9 9 B"),
            row("Civil War", 1500, .pungs, "pung N, pung S, 1 8 6 1 A, 1 8 6 5 B"),
            row("Up You Go", 2000, "E S W N, 2 4 4 6 6 6 8 8 8 8 A"),
            row("Down You Go", 2000, "E S W N, 2 2 2 2 4 4 4 6 6 8 A"),

            // Gates
            row("Gates of Heaven", 1000, "pung 1 A, pung 9 A, 2-8 A, single 2-8 A"),
            row("Confused Gates", 1000, "pung 1 A, pung 9 B, 2-8 C, single 2-8 C"),
            row("Golden Gates", 1000, .pungs, halved: true, "pair 2 A, pair 4 A, pair 6 A, pair 8 A, pung 1 9 A, pung dragon of A"),
            row("Dragon's Gates", 1000, .pungs, halved: true, "2-8 A, single 2-8 A, pung 1 9 A, pung dragon of A"),

            // Pairs
            row("All Pair Honours", 1000, "7 pairs terminal honour"),
            row("Heavenly Twins", 1000, "7 different pairs A"),
            row("All Pair", 500, "7 different pairs A honour"),
            row("Seven Twins", 500, wall: true, "7 different pairs any"),
            row("All Pair Jade", 1000, "pair green, 6 pairs \(green) green"),
            row("All Pair Ruby Jade", 1000, "pair green, pair red, 5 different pairs bamboo"),
            row("Sparrow's Sanctuary", 1500, "1 1 1 1 2 2 3 3 4 4 6 6 8 8 bamboo"),
            row("Windfall", 1000, "E S W N, 5 different pairs A"),
            row("Dragon's Breath", 1000, "red green white, single dragon, 5 different pairs A"),
            row("Dragonette", 1000, "E S W N, red green white, single honour, 3 different pairs 2-8 A"),
            row("Knitting", 500, "7 knitted pairs A B"),
            row("Triple Knitting", 500, "4 knitted triples, knitted pair"),

            // Chows
            row("Windy Chow", 500, "chow A, chow B, chow C, E S W N, single wind"),
            row("Chop Suey", 1000, "chow 123 A, chow 123 B, chow 123 C, E S W N, single wind"),
            row("Chow Mein", 1000, "chow 789 A, chow 789 B, chow 789 C, E S W N, single wind"),
            row("Hovering Angel", 1000, "chow A, chow B, chow C, pung own, pair dragon"),
            row("Little Robert", 500, "chow A, chow B, chow C, pung number, pair number"),
            row("Robin", 500, "chow A, 2 chows B, chow C, pair C"),
            row("Little Brother", 500, "2 chows A, chow B, chow C, pair own"),
            row("Moon at Bottom of Well", 1000, "chow 123 dots, chow 456 dots, chow 789 dots, chow dots, pair dots"),
            row("Chow Chow", 500, wall: true, "4 chows A, pair A"),
            row("Three Philosophers", 1000, "chow A, chow B, chow C, mixed chow, pair number"),
            row("Crazy Chows", 500, "4 mixed chows, knitted pair"),
            row("Apple Blossom", 1000, "3 mixed chows, pung white, pair green"),
            row("The Professors", 500, "3 mixed chows, red green white, pair own"),

            // Pungs across the suits
            row("Windy Ones", 1000, .pungs, halved: true, "pung 1 A, pung 1 B, pung 1 C, E S W N, single wind"),
            row("Windy Nines", 1000, .pungs, halved: true, "pung 9 A, pung 9 B, pung 9 C, E S W N, single wind"),
            row("Three Sisters", 1000, .pungs, halved: true, "pung 3 A, pung 3 B, pung 3 C, E S W N, single wind"),
            row("Seven Brothers", 1000, .pungs, halved: true, "pung 7 A, pung 7 B, pung 7 C, E S W N, single wind"),
            row("Windvane", 1000, "pung A, pung B, pung C, E S W N, single wind"),
            row("Dragonfly", 1000, .pungs, halved: true, "red green white, pung A, pung B, pung C, pair number"),
            row("Sunrise", 1000, .pungs, halved: true, "pung 2-8 A, pung 2-8 B, pung 2-8 C, pung E, pair white"),
            row("Sunset", 1000, .pungs, halved: true, "pung 2-8 A, pung 2-8 B, pung 2-8 C, pung W, pair red"),
            row("Numbers in Parallel", 1500, .pungs, "pung x A, pung x B, pung x C, pung wind, pair wind; x 2-8",
                "pung x A, pung x B, pung x C, pung dragon, pair dragon; x 2-8"),
            row("Numbers Doubled", 1500, .pungs, "pung x A, pung y A, pung x B, pung y B, pair honour; x 2-8, y 2-8"),
            row("Chinese Odds", 1500, .pungs, "4 pungs odd A, pair odd A"),
            row("Odds & Evens", 1500, "1 3 5 7 9 A, 1 3 5 7 9 B, 2 4 6 8 C"),

            // A dragon and its suit
            row("Imperial Jade", 2000, .open, "pung green, 3 pungs \(green), pair \(green)", "pung green, chow 234 bamboo, 2 pungs \(green), pair \(green)"),
            row("Green Jade", 1000, .pungs, "pung green, 3 pungs bamboo, pair bamboo"),
            row("Red Coral", 1000, .pungs, "pung red, 3 pungs characters, pair characters"),
            row("White Opal", 1000, .pungs, "pung white, 3 pungs dots, pair dots"),
            row("Blue Mountains", 1000, .pungs, "pung green, 3 pungs 2 3 4 5 8 9 dots, pair 2 3 4 5 8 9 dots"),
            row("White Elephant", 1000, .pungs, "pung white, 3 pungs even dots, pair even dots"),
            row("Driven Snow", 1000, .pungs, "pung white, 3 pungs odd characters, pair odd characters"),
            row("Dragon's Scales", 1000, .pungs, "pung red, 3 pungs even characters, pair even characters"),
            row("Lily of the Valley", 2000, .pungs, "pung green, pung white, 2 pungs \(green), pair \(green)"),
            row("Red Waratah", 1000, .pungs, "pung red, pung \(red), pung dots, pung characters, pair green"),
            row("Royal Ruby", 2000, .pungs, "pung red, 3 pungs \(red), pair \(red)"),
            row("Red Lily", 2000, .pungs, "pung red, pung white, 2 pungs \(red), pair \(red)"),
            row("Ruby Jade", 1000, .pungs, "pung red, pung green, 2 pungs bamboo, pair bamboo"),
            row("Lillypilly", 1000, .pungs, halved: true, "pung green, pair white, 3 pungs dots"),
        ]
        let hands = rows.enumerated().map { index, r -> SetHand in
            let limit = min(r.value, 1000)
            var hand = SetHand(name: r.name, tiles: r.tiles, play: r.play, fromTheWall: r.wall, scores: [
                RuleSet.australian.rawValue: HandValue(value: r.value, fishing: r.value * 2 / 5, exposed: r.halved ? r.value / 2 : nil,
                                                       exposedFishing: r.halved ? r.value / 5 : nil),
                RuleSet.british.rawValue: HandValue(value: limit, fishing: limit * 2 / 5, exposed: r.halved ? limit / 2 : nil,
                                                    exposedFishing: r.halved ? limit / 5 : nil),
            ])
            hand.id = HandSet.fixedID(0, index)
            return hand
        }
        return HandSet(id: "thompson-maloney", name: "Thompson & Maloney",
                       about: "The special hands of the Western game as Patricia Thompson and Betty Maloney list them in The Mah Jong Player's Companion, with the values they give: 500, 1,000, 1,500 and 2,000. Written for this game from the book's synopsis of special hands; the help says how each open point was read.",
                       hands: hands)
    }()

    /// The house values of a U3A social group for the Western game: the hands its scoring
    /// guide gives values of its own, with no payments between players. It is meant to sit
    /// above the Thompson & Maloney list, whose other hands the group plays as they are, and
    /// it gives an ordinary hand (the Basic Hand of the Australian game) a worth.
    public static let u3aSocial: HandSet = {
        let green = "2 3 4 6 8 bamboo green"
        let suited = "A honour"
        /// What going out and fishing are worth, concealed and with a set claimed.
        func worth(_ value: Int, fishing: Int? = nil, halved: Bool = false) -> HandValue {
            let fished = fishing ?? value * 2 / 5
            return HandValue(value: value, fishing: fished, exposed: halved ? value / 2 : nil, exposedFishing: halved ? fished / 2 : nil)
        }
        let rows: [(name: String, tiles: [String], play: SetHand.Play, wall: Bool, worth: HandValue)] = [
            ("Ordinary Mahjong", ["4 pungs \(suited), pair \(suited)", "3 pungs \(suited), chow A, pair \(suited)"], .open, false, worth(1000, halved: true)),
            ("Purity, four pungs", ["4 pungs A, pair A"], .pungs, false, worth(2000, halved: true)),
            ("Purity, with a chow", ["3 pungs A, chow A, pair A"], .open, false, worth(1500, halved: true)),
            ("Buried Treasure", ["4 pungs \(suited), pair \(suited)", "3 pungs \(suited), chow A, pair \(suited)",
                                 "2 pungs \(suited), 2 chows A, pair \(suited)", "pung \(suited), 3 chows A, pair \(suited)",
                                 "4 chows A, pair \(suited)"], .concealed, true, worth(2000, fishing: 1000)),
            ("All Winds and Dragons", ["4 pungs honour, pair honour"], .pungs, false, worth(2000)),
            ("All Honour Hand", ["4 pungs terminal honour, pair terminal honour"], .pungs, false, worth(1500, halved: true)),
            ("Imperial Jade", ["pung green, 3 pungs \(green), pair \(green)", "pung green, chow 234 bamboo, 2 pungs \(green), pair \(green)"], .open, false, worth(2000)),
            ("Three Great Scholars, four pungs", ["pung red, pung green, pung white, pung A, pair A"], .pungs, false, worth(2000)),
            ("Three Great Scholars, with a chow", ["pung red, pung green, pung white, chow A, pair A"], .open, false, worth(1500)),
            ("Four Blessings", ["pung E, pung S, pung W, pung N, pair any"], .pungs, false, worth(1500)),
        ]
        let hands = rows.enumerated().map { index, r -> SetHand in
            var hand = SetHand(name: r.name, tiles: r.tiles, play: r.play, fromTheWall: r.wall, scores: [RuleSet.australian.rawValue: r.worth])
            hand.id = HandSet.fixedID(3, index)
            return hand
        }
        return HandSet(id: "u3a-social", name: "U3A Social House Rules",
                       about: "The house values of a U3A social group for the Western game, after Thompson and Maloney: the winner scores the hand and anyone fishing scores for that, with no payments. Put it above the Thompson & Maloney list and choose By value for the scoring. The group holds its experienced players to hands worth 1,000, which New Game offers as the least a hand needs. The help says how each open point was read.",
                       hands: hands, minimums: [RuleSet.australian.rawValue: 1000])
    }()

    // MARK: The games' own hands

    /// The sheet the Australian game is played from, hand for hand and in its order. The
    /// sheet gives no hand a value of its own, so each is marked as having none: it scores
    /// what every hand scores, or the plain amount where hands score their own values.
    public static let australianSheet: HandSet = {
        let own = AustralianScorer.hands
        let hands = australianSheetAsText.enumerated().map { index, entry -> SetHand in
            let builtIn = own.indices.contains(index) && own[index].name == entry.name ? own[index] : own.first { $0.name == entry.name }
            let play: SetHand.Play = switch builtIn?.exposure {
            case .pungs: .pungs
            case .basic, .open: .open
            default: .concealed
            }
            var hand = SetHand(name: entry.name, tiles: entry.tiles, play: play,
                               scores: [RuleSet.australian.rawValue: HandValue(value: 0)], note: builtIn?.text ?? "")
            hand.id = HandSet.fixedID(1, index)
            return hand
        }
        return HandSet(id: "australian-sheet", name: "Australian Sheet",
                       about: "The hands the Australian game is played from, as it comes. Copy the list to change a hand, take one off or add your own; then in New Game switch on your copy and switch off the sheet's own hands.",
                       hands: hands)
    }()

    /// The card the American game is played from, line for line. The lines of a card have no
    /// names, so each is called by its part of the card and its place in it.
    public static let americanCard: HandSet = {
        var counts: [String: Int] = [:]
        let lines = CardDefinition.standard.hands
        let hands = lines.enumerated().map { index, line -> SetHand in
            counts[line.category, default: 0] += 1
            var hand = SetHand(name: "\(line.category) \(counts[line.category]!)", tiles: [line.pattern + (line.shift ? " run" : "")],
                               play: line.concealed ? .concealed : .open,
                               scores: [RuleSet.american.rawValue: HandValue(value: line.value)], note: line.note)
            hand.id = HandSet.fixedID(2, index)
            return hand
        }
        return HandSet(id: "american-card", name: "American Card",
                       about: "The card the American game is played from, as it comes: \(CardDefinition.standard.name). Copy the list to change a line, take one off or add your own; then in New Game switch on your copy and switch off the card's own lines.",
                       hands: hands)
    }()
}

/// The sheet the Australian game comes with, written in the hand language. Each is the same
/// tiles as the hand built in code, which the tests check.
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
