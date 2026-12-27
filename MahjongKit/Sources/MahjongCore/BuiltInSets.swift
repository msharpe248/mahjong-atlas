import Foundation

private typealias Row = (name: String, tiles: [String], play: SetHand.Play, value: Int, halved: Bool, wall: Bool)
private func row(_ name: String, _ value: Int, _ play: SetHand.Play, halved: Bool = false, wall: Bool = false, _ tiles: String...) -> Row {
    (name, tiles, play, value, halved, wall)
}
private func row(_ name: String, _ value: Int, wall: Bool = false, _ tiles: String...) -> Row {
    (name, tiles, .concealed, value, false, wall)
}

/// The hand sets the game comes with. They can be added to a game like any other, and copied,
/// but not changed.
extension HandSet {
    public static let builtIn: [HandSet] = [thompsonMaloney]

    public var isBuiltIn: Bool { HandSet.builtIn.contains { $0.id == id } }

    /// The special hands of the Western game as Thompson and Maloney list them, written in
    /// this game's own hand language from a public summary of that list. Each is given the
    /// value the list gives it: 500, 1,000, 1,500 or 2,000, with two fifths of that for being
    /// left one tile away, and half where the list halves it for sets that were claimed.
    ///
    /// In the British game the same hands are worth the limit of 1,000 at most.
    public static let thompsonMaloney: HandSet = {
        let green = "2 3 4 6 8 bamboo", red = "1 5 7 9 bamboo"
        let rows: [Row] = [
            // Winds and dragons
            row("Unique Wonder", 2000, "each terminal, each honour, single terminal honour"),
            row("Four Blessings", 1500, .pungs, "pung E, pung S, pung W, pung N, pair any"),
            row("Three Great Scholars", 1500, .pungs, "pung red, pung green, pung white, pung number wind, pair any"),
            row("All Winds and Dragons", 1000, .pungs, "4 pungs honour, pair honour"),
            row("Windy Dragons", 1000, .pungs, "E E S S W W N N, 2 pungs dragon"),
            row("Heads and Tails", 1000, .pungs, "4 pungs terminal, pair terminal"),

            // Runs in one suit
            row("Wriggly Snake", 1000, "1-9 A E S W N, single A wind"),
            row("Wriggly Dragon", 1000, "1-9 A, red green white, pair dragon"),
            row("Dragon's Run", 1500, "1-9 A, red green white, pair wind"),
            row("Five Odd Honours", 500, "1-9 A, 5 different singles honour"),
            row("Run, Pung & Pair", 1000, "1-9 A, pung A, pair A"),
            row("Grand Sequence", 1000, "1-9 A, pung honour, pair any"),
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
            row("All Pair Jade", 1000, "7 pairs \(green) green"),
            row("All Pair Ruby Jade", 1000, "pair green, pair red, 5 different pairs bamboo"),
            row("Sparrow's Sanctuary", 1500, "1 1 1 1 2 2 3 3 4 4 6 6 8 8 bamboo"),
            row("Windfall", 1000, "E S W N, 5 different pairs A"),
            row("Dragon's Breath", 1000, "red green white, single dragon, 5 different pairs A"),
            row("Dragonette", 1000, "E S W N, red green white, single dragon, 3 different pairs 2-8 A"),
            row("Knitting", 500, "7 knitted pairs A B"),
            row("Triple Knitting", 500, "4 knitted triples, knitted pair"),

            // Chows
            row("Windy Chow", 500, "chow A, chow B, chow C, E S W N, single wind"),
            row("Chop Suey", 1000, "chow 123 A, chow 123 B, chow 123 C, E S W N, single wind"),
            row("Chow Mein", 1000, "chow 789 A, chow 789 B, chow 789 C, E S W N, single wind"),
            row("Hovering Angel", 1000, "chow A, chow B, chow C, pung own, pair dragon"),
            row("Little Robert", 500, "chow A, chow B, chow C, pung number, pair number"),
            row("Robin", 500, "2 chows A, chow B, chow C, pair any"),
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
            row("Sunset", 1000, .pungs, halved: true, "pung 2-8 A, pung 2-8 B, pung 2-8 C, pung white, pair red"),
            row("Numbers in Parallel", 1500, .pungs, "pung x A, pung x B, pung x C, pung honour, pair any; x 2-8"),
            row("Numbers Doubled", 1500, .pungs, "pung x A, pung y A, pung x B, pung y B, pair honour; x 2-8, y 2-8"),
            row("Chinese Odds", 500, .pungs, "4 pungs odd A, pair odd A"),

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
            // The same hand always has the same identity, so that a list of them does not jump about.
            hand.id = UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", index + 1))!
            return hand
        }
        return HandSet(id: "thompson-maloney", name: "Thompson & Maloney",
                       about: "The special hands of the Western game as Patricia Thompson and Betty Maloney list them, with the values they give: 500, 1,000, 1,500 and 2,000. Written for this game from a public summary of the list; the help says how each open point was read.",
                       hands: hands)
    }()
}
