import Foundation

/// One hand of the list: its name, what it is worth concealed, what it is worth with a set
/// claimed (nil where it must be kept concealed), how it may be played, and its tiles.
private struct ListedHand {
    var name: String
    var value: Int
    var exposed: Int?
    var play: SetHand.Play
    var wall = false
    var note = ""
    var tiles: [String]
}

/// A hand that must be kept concealed.
private func g(_ name: String, _ value: Int, wall: Bool = false, note: String = "", _ tiles: String...) -> ListedHand {
    ListedHand(name: name, value: value, exposed: nil, play: .concealed, wall: wall, note: note, tiles: tiles)
}

/// A hand that may be played with sets claimed, for `exposed` where it is.
private func x(_ name: String, _ value: Int, _ exposed: Int, _ play: SetHand.Play, note: String = "", _ tiles: String...) -> ListedHand {
    ListedHand(name: name, value: value, exposed: exposed, play: play, note: note, tiles: tiles)
}

/// The same, where only pungs and kongs may be claimed.
private func x(_ name: String, _ value: Int, _ exposed: Int, note: String = "", _ tiles: String...) -> ListedHand {
    ListedHand(name: name, value: value, exposed: exposed, play: .pungs, note: note, tiles: tiles)
}

extension HandSet {
    /// The hands of an Australian scoring list as clubs and tournaments play it: a compilation
    /// of the special hands of the Western game, those of Thompson and Maloney's book among
    /// them, each worth 500, 1,000, 1,500 or 2,000, with two fifths of that for being left one
    /// tile away. Written in this game's own hand language from the list's table of hands.
    /// The help says which hands could not be written and how each open point was read.
    public static let scoringGames: HandSet = {
        let news = "E S W N", grw = "red green white"
        let green = "2 3 4 6 8 bamboo", red = "1 5 7 9 bamboo", blue = "2 3 4 5 8 9 dots"
        let four = "pair 4 characters 4 dots 4 bamboo"
        let five = "5 characters 5 dots 5 bamboo"
        /// One suit with winds and dragons.
        let suited = "A honour"

        var games: [ListedHand] = [
            // Chow in each suit
            g("Chicken Hand", 500, note: "Also called Dirty Bobby.", "chow A, chow B, chow C, chow any, pair number"),
            g("Little Robert", 500, "chow A, chow B, chow C, pung number, pair number"),
            g("Little Willy Wonka", 500, "chow A, chow B, chow C, knitted triple, pair number"),
            g("Willie's Dragons", 500, "chow A, chow B, chow C, pair number, \(grw)"),
            g("Fortune Cookie", 500, "chow A, chow B, chow C, \(grw), pair wind"),
            g("Brothers & Sisters", 500, "chow A, chow B, chow C, 3 different singles wind, pair dragon"),
            g("Three Philosophers", 500, note: "Also called Big Bob.", "chow A, chow B, chow C, mixed chow, pair number"),
            g("South Bank", 500, "chow A, chow B, chow C, mixed chow, S N"),
            g("Robin", 500, "chow A, 2 chows B, chow C, pair C"),
            g("Little Brother", 500, "2 chows A, chow B, chow C, pair own"),
            g("Little Joe", 500, "chow A, chow B, chow C, mixed chow, pair wind"),
            g("Little B", 500, "chow A, chow B, chow C, mixed chow, pair own"),
            g("Flying Duck", 500, note: "Also called Joyce Francee.", "chow A, chow B, chow C, mixed chow, pair dragon"),
            g("Windy Chow", 500, "chow A, chow B, chow C, \(news), single wind"),
            g("Hovering Angel", 1000, "chow A, chow B, chow C, pung own, pair dragon"),
            g("Chop Suey", 1000, "chow 123 A, chow 123 B, chow 123 C, \(news), single wind"),
            g("Chow Mein", 1000, "chow 789 A, chow 789 B, chow 789 C, \(news), single wind"),
            g("Bombshell", 1000, "chow A, chow B, chow C, pung honour, pair honour"),
            g("Dragon Chows", 1000, "chow A, chow B, chow C, pung dragon, pair dragon"),
            g("Chowdoodles", 1000, "x x x+1 x+2 A, x x+1 x+1 x+2 B, x x+1 x+2 x+2 C, pair honour"),
            g("Little Chows", 1000, "chow 123 A, chow 123 B, chow 123 C, 1 A 2 B 3 C, \(four)"),
            g("Sukiyaki", 1000, "chow 456 A, chow 456 B, chow 456 C, \(news), single wind"),
            g("3-Suited Terminal Chow", 1000, "chow 123 A, chow 789 A, chow 123 B, chow 789 B, pair 5 C"),
            g("Truffles", 1000, "x x+2 x+4 A, y y+2 y+4 B, z z+2 z+4 C, mixed chow, pair white",
              "x x+2 x+4 A, x x+2 x+4 B, y y+2 y+4 C, mixed chow, pair white",
              "x x+2 x+4 A, x x+2 x+4 B, x x+2 x+4 C, mixed chow, pair white"),

            // Chows in one suit
            g("Chow Chow", 500, wall: true, "4 chows A, pair A"),
            g("Buried Treasure", 1000, "4 chows A, pair honour"),
            g("Island Moon", 1000, "4 chows A, pair dots"),
            g("Moon at Bottom of Well", 1000, "4 chows dots, pair dots"),
            g("Mon Repos", 1000, "2 chows A, \(news), \(grw), single dragon"),

            // Chows in two suits
            g("Double Chows", 500, "chow A, chow B, 2 different pairs A, 2 different pairs B"),
            g("Marren's Chows", 500, "chow A, chow B, pair A, pair B, 2 different pairs dragon"),
            g("Karmar", 500, "chow A, chow B, pair A, pair B, 2 different pairs wind"),
            g("Sunt's Chows", 500, "chow A, chow B, pair A, pair B, pair dragon, pair wind"),

            // Chows in any suit
            g("Bundy Rum", 500, "3 chows any, \(grw), pair wind"),

            // Mixed chows
            g("Crazy Chows", 500, "4 mixed chows, knitted pair"),
            g("Crazy Beaches", 500, "4 mixed chows, pair wind"),
            g("Running Scottish", 500, "4 mixed chows, pair N"),
            g("Running Irish", 500, "4 mixed chows, pair green"),
            g("Running Hot", 500, "4 mixed chows, pair red"),
            g("Running Cold", 500, "4 mixed chows, pair white"),
            g("Running Scared", 500, "4 mixed chows, green white"),
            g("Mr Robert", 500, "4 mixed chows, white red"),
            g("Jean's Medley", 500, "4 mixed chows, red green"),
            g("Little Robert's Brother", 500, "3 mixed chows, pung number, pair number"),
            g("Mad Chows", 500, "3 mixed chows, chow A, pair A"),
            g("Teachers", 500, "3 mixed chows, 5 different singles honour"),
            g("The Professors", 1000, "3 mixed chows, \(grw), pair own"),
            g("Typhoon", 1000, "3 mixed chows, \(news), single wind"),
            g("A Little Bit of Lila", 1000, "3 mixed chows, knitted pair, \(grw)"),
            g("Apple Blossom", 1000, "3 mixed chows, pung white, pair green"),
            g("Cherry Blossom", 1000, "3 mixed chows, pung honour, pair honour"),
            g("Perth Wildflowers", 1000, "3 mixed chows, \(grw), pair W; bamboo 2 3 4 6 8"),
            g("Kosciuszko Snow Gums", 1000, "3 mixed chows, \(grw), pair S; bamboo 1 5 7 9, dots 2 3 4 5 8 9"),
            g("Great Barrier Reef", 1000, "3 mixed chows, \(grw), pair N; dots 2 3 4 5 8 9"),
            g("Rainbow Beach Sands", 1000, "3 mixed chows, \(grw), pair E; bamboo 2 3 4 6 8"),
            g("Opals of Lightning Ridge", 1000, "3 mixed chows, \(grw), pair dots"),
            g("United Nations", 1000, "2 mixed chows, \(news), \(grw), single honour"),
            g("North Seas", 1000, "2 mixed chows, 2 chows A, pair N"),
            g("South Seas", 1000, "2 mixed chows, 2 chows A, pair S"),
            g("Dragon Dumplings", 1000, "2 mixed chows, 2 chows A, pair dragon"),

            // Runs in one suit
            g("Foursome", 500, "run 4 A, run 4 A, run 4 A, pair honour"),
            g("Five Odd Honours", 500, "1-9 A, 5 different singles honour"),
            g("Wriggly Snake", 1000, "1-9 A, \(news), single A wind"),
            g("Run, Pung & a Pair", 1000, "1-9 A, pung A, pair A"),
            g("Run, Chow & a Pair", 1000, "1-9 A, chow A, pair A"),
            g("Flush", 1000, "1-9 A, chow A, pair \(suited)"),
            g("Run, Pung & Honour Pair", 1000, note: "The list this comes from has it under another name.", "1-9 A, pung A, pair honour"),
            g("Dragon's Run", 1000, "1-9 A, \(grw), pair wind"),
            g("Wriggly Dragon", 1000, "1-9 A, \(grw), pair dragon"),
            g("Grand Sequence", 1000, "1-9 A, 2 different singles A, pung honour"),
            x("Golden Star", 1000, 500, note: "Also called Dragon's Tail.", "1-9 A, pung dragon, pair wind"),
            x("Silver Star", 1000, 500, note: "Also called Dragon's Tail.", "1-9 A, pung wind, pair dragon"),
            g("Guardian Winds", 1000, "1-9 A, pung wind, pair wind"),
            g("Guardian Dragons", 1000, "1-9 A, pung dragon, pair dragon"),
            g("Piano Keys", 1000, "1-9 A, single A, 2 different pairs A"),
            g("Lily Ponds", 1000, "1-9 A, \(grw), pair own"),
            g("Twisting Snake", 1000, "1 1 2 3 4 5 6 7 8 9 A, \(news)"),
            g("Dragon Pairs", 1000, "1-8 A, pair red, pair green, pair white"),
            g("Sweet Jasmine", 1000, "1-8 A, pung wind, pung dragon"),
            g("Caterpillar 1", 1500, "1 1 1 2 3 4 5 5 6 7 8 9 9 9 A"),
            g("Caterpillar 2", 1500, "1 1 2 3 3 4 5 5 6 7 7 8 9 9 A"),
            g("Greta's Garden", 1000, "1-7 A, each honour"),
            g("Greta's Dragon", 1000, "1-7 A, \(news), pung dragon"),
            x("Red Lantern", 2000, 1000, "1-7 A, single 1-7 A, pung red, pung own"),
            x("Little Dragon Snake", 2000, 1000, "1-7 A, single 1-7 A, pung dragon, pung own"),
            g("Seventh Heaven", 1000, "2-7 A, \(news), \(grw), single dragon"),
            g("Hachi Ban", 1000, "run 8 A, 3 different pairs honour"),
            g("Gates of Heaven", 1000, "pung 1 A, pung 9 A, 2-8 A, single 2-8 A"),
            x("Dragon's Gates", 1000, 500, "2-8 A, single 2-8 A, pung 1 9 A, pung dragon of A"),
            x("Dragon's Teeth", 1000, 500, "pung red, pung white, 1-7 A, single 1-7 A; A characters dots",
              "pung red, pung white, 2-8 A, single 2-8 A; A characters dots"),
            g("Up You Go", 2000, "\(news), 2 4 4 6 6 6 8 8 8 8 A"),
            g("Down You Go", 2000, "\(news), 2 2 2 2 4 4 4 6 6 8 A"),

            // Runs in two suits
            g("Gertie's Garter", 1000, "1-7 A, 1-7 B"),
            g("Bloomers", 1000, "1-6 A, 1-6 B, pair white"),
            g("Vicki's Vice", 1000, "run 4 A, run 4 B, \(news), pair dragon"),
            g("Wobbly Wall", 1000, "run 5 A, run 5 B, pair wind, pair dragon"),
            g("Yin Yang", 1000, "1 1 2 3 4 5 5 A, 5 5 6 7 8 9 9 B"),
            g("Double Take", 1000, "1-7 characters, 1-7 bamboo"),
            g("Norfolk Dream", 1500, "1-5 bamboo, 5-9 characters, \(news)"),

            // Runs in three suits
            g("Running Ducks", 500, "1-9 A, chow any, pair number"),
            g("Big Robert", 500, "run 4 A, run 4 B, run 4 C, pair honour"),
            g("Long Lasting Life", 500, "1-9 A, pung any, pair any"),
            g("Escalera", 1000, "1-9 A, chow B, pair C"),
            g("Sue-Perb", 1000, "1-5 A, 6-9 B, chow C, pair honour"),
            g("Wyns Winner", 1000, "1 3 5 A, 1 3 5 7 B, 1 3 5 7 9 C, pair honour"),
            g("Triple Suit", 1000, "1-5 A, 5-9 B, 2 different pairs C"),
            g("Lily", 1000, note: "Also written Lill.", "1-3 A, 4-6 B, 7-9 C, \(news), single wind"),
            g("Six Orphans", 1000, note: "Also called Confused Gates.", "2-8 A, each terminal, single 2-8 A", "2-8 A, each terminal, single terminal"),
            g("Odds & Evens", 1500, "1 3 5 7 9 A, 1 3 5 7 9 B, 2 4 6 8 C"),
            g("Chicken Parma", 1000, "4-7 A, 4-7 B, 4-7 C, pair 4 7 characters 4 7 dots 4 7 bamboo"),

            // Mixed runs
            g("Silk Road", 500, "mixed run 1-9, pung A, pair A"),
            g("Feathers", 500, "mixed run 2-9, 2 mixed chows"),
            g("Scrambled Eggs", 500, "mixed run 1-7, mixed run 1-7"),
            g("Little Wind Snake", 1000, "mixed run 1-9, \(news), red"),
            g("Thankyou Mandy", 1000, "mixed run 1-9, \(grw), pair wind"),
            g("Christmas at Moorefield", 1000, "mixed run 1-9, knitted triple, pair number"),

            // Mixed pungs and mixed hands
            g("Triple Knitting", 500, "4 knitted triples, knitted pair"),
            g("Pot Pourri", 500, "knitted triple, pung number, chow any, mixed chow, knitted pair"),
            g("Students", 500, "3 knitted triples, 5 different singles honour"),
            g("Wise Eyed Boat", 500, "3 knitted triples, chow any, pair any"),
            g("Bob's Blunder", 500, "2 knitted triples, 2 mixed chows, knitted pair"),
            g("Idiots", 1000, "4 knitted triples, pair honour"),
            g("Four Sisters", 1000, "3 knitted triples, \(news), single wind"),
            g("Everything Edith", 1000, "knitted triple, mixed chow, \(news), \(grw), single honour"),
            g("Totally Tanasha", 1000, "chow A, pung A, chow B, pung C, pair honour"),
            g("Unique Wonder", 2000, "each terminal, each honour, single terminal honour"),

            // Pungs in one suit
            x("Ordinary Mahjong", 1000, 1000, .open, "4 pungs \(suited), pair \(suited)", "3 pungs \(suited), chow A, pair \(suited)"),
            x("All Honour Mah Jong", 1000, 1000, "4 pungs 1 9 \(suited), pair 1 9 \(suited)"),
            g("Concealed Mah Jong", 1000, wall: true, "4 pungs \(suited), pair \(suited)", "3 pungs \(suited), chow A, pair \(suited)",
              "2 pungs \(suited), 2 chows A, pair \(suited)", "pung \(suited), 3 chows A, pair \(suited)", "4 chows A, pair \(suited)"),
            x("Purity", 1000, 1000, .open, "4 pungs A, pair A", "3 pungs A, chow A, pair A"),
            g("Half Flush", 500, "4 pungs A, pair honour", "3 pungs A, chow A, pair honour", "2 pungs A, 2 chows A, pair honour",
              "pung A, 3 chows A, pair honour", "4 chows A, pair honour"),
            g("Full Flush", 500, "4 pungs A, pair A", "3 pungs A, chow A, pair A", "2 pungs A, 2 chows A, pair A",
              "pung A, 3 chows A, pair A", "4 chows A, pair A"),
            g("Lower Four", 500, "3 pungs A, chow A, pair A; A 1-4", "2 pungs A, 2 chows A, pair A; A 1-4",
              "pung A, 3 chows A, pair A; A 1-4", "4 chows A, pair A; A 1-4"),
            g("Upper Four", 500, "3 pungs A, chow A, pair A; A 6-9", "2 pungs A, 2 chows A, pair A; A 6-9",
              "pung A, 3 chows A, pair A; A 6-9", "4 chows A, pair A; A 6-9"),
            x("Chinese Odds", 1500, 1500, "4 pungs odd A, pair odd A"),
            x("Merry Mary", 1500, 1500, "3 pungs A, pair A, pung own"),
            x("Plum Blossom", 1000, 1000, "pung 5 dots, 2 pungs dots, pair dots, pung wind"),
            x("The Scarlet Pimpernel", 1000, 1000, "3 pungs dots, pair dots, pung red"),
            x("White Opal", 1000, 1000, "pung white, 3 pungs dots, pair dots"),
            x("Green Daisy", 1000, 1000, "3 pungs dots, pair dots, pung green"),
            x("Blue Mountains", 1000, 1000, "pung green, 3 pungs \(blue), pair \(blue)"),
            x("White Elephant", 1000, 1000, "pung white, 3 pungs even dots, pair even dots"),
            x("Lillypilly", 1000, 1000, "pung green, pair white, 3 pungs dots"),
            x("Traffic Lights", 1000, 1000, "pung odd dots, pung even dots, pair dots, pung red, pung green"),
            x("Red Coral", 1000, 1000, "pung red, 3 pungs characters, pair characters"),
            x("White Lily", 1000, 1000, "pung white, 3 pungs characters, pair characters"),
            x("Green Orchid", 1000, 1000, "pung green, 3 pungs characters, pair characters"),
            x("Virgin", 1000, 1000, "pung white, 3 pungs even characters, pair even characters"),
            x("Dragon's Scales", 1000, 1000, "pung red, 3 pungs even characters, pair even characters"),
            x("Driven Snow", 1000, 1000, "pung white, 3 pungs odd characters, pair odd characters"),
            x("Lily of the Valley", 2000, 2000, "pung green, pung white, 2 pungs \(green), pair \(green)"),
            x("Green Mountain", 1000, 1000, note: "Also called Green Jade.", "pung green, 3 pungs bamboo, pair bamboo"),
            x("Red Valley", 1000, 1000, "pung red, 3 pungs bamboo, pair bamboo"),
            x("White River", 1000, 1000, "pung white, 3 pungs bamboo, pair bamboo"),
            x("Imperial Jade", 2000, 2000, "pung green, 3 pungs \(green), pair \(green)"),
            x("Royal Ruby", 2000, 2000, "pung red, 3 pungs \(red), pair \(red)"),
            x("Red Lily", 2000, 2000, "pung red, pung white, 2 pungs \(red), pair \(red)"),
            x("Ruby Jade", 1000, 1000, "pung red, pung green, pung \(red), pung \(green), pair bamboo"),
            x("Joyce's Choice", 1000, 1000, "2 pungs A, \(news), \(grw), single honour"),
            x("Spring Rolls", 1000, 500, .open, "2 pungs bamboo, 2 chows bamboo, pair wind"),
            x("Dim Sims", 1000, 500, .open, "2 pungs characters, 2 chows characters, pair wind"),
            x("Dumplings", 1000, 500, .open, "2 pungs dots, 2 chows dots, pair wind"),
            x("Mossy Wall", 1000, 500, .open, "pung bamboo, 2 chows bamboo, pair bamboo, pung green"),
            x("Autumn Wall", 1000, 500, .open, "pung characters, 2 chows characters, pair characters, pung red"),
            x("Snowy Wall", 1000, 500, .open, "pung dots, 2 chows dots, pair dots, pung white"),
            x("Read All About It", 1000, 500, .open, "pung A, chow A, 2 different pairs A, \(news)"),
            x("Mary-Anne's Pets", 1000, 500, .open, "pung A, chow A, pair A, pair red, pair green, pair white"),

            // Pungs in two suits
            x("Southern Command", 1000, 1000, .open, "pung A, pung B, chow A, chow B, pair A"),
            x("Numbers Doubled", 1500, 1500, "pung x A, pung y A, pung x B, pung y B, pair honour; x 2-8, y 2-8"),
            x("Yours Truly", 1000, 1000, "2 pungs even A, single odd A, 2 pungs odd B, single even B"),
            x("All Shook Up", 1000, 1000, .open, "2 pungs A, 2 chows B, single wind, single dragon"),

            // Pungs in three suits
            x("Keppel Honours", 500, 500, "pung A, pung B, pung C, 5 different singles honour"),
            x("James Joy", 500, 500, .open, note: "Also called Big Arthur and Big Robert Snr.", "pung A, pung B, pung C, chow any, pair number"),
        ]
        // A pung of the same number in each suit with five odd honours, one hand for each number.
        for (n, name) in ["Ones", "Twos", "Threes", "Fours", "Fives", "Sixes", "Sevens", "Eights", "Nines"].enumerated() {
            games.append(x("Fab \(name)", 1000, 1000, "pung \(n + 1) A, pung \(n + 1) B, pung \(n + 1) C, 5 different singles honour"))
        }
        games += [
            x("Red Emperor", 1000, 500, "pung A, pung B, pung C, mixed chow, pair red"),
            x("Windvane", 1000, 500, note: "Also written Windvale.", "pung A, pung B, pung C, \(news), single wind"),
            x("Dragonfly", 1000, 500, "\(grw), pung A, pung B, pung C, pair number"),
            x("Three Wise Men", 1000, 500, "pung A, pung B, pung C, \(grw), pair honour"),
            x("Triple North", 1000, 500, "pung A, pung B, pung C, pung N, 2 different singles dragon"),
            x("Triple South", 1000, 500, "pung A, pung B, pung C, pung S, 2 different singles dragon"),
            x("Triple West", 1000, 500, "pung A, pung B, pung C, pung W, pair white"),
            x("Triple East", 1000, 500, "pung A, pung B, pung C, pung E, pair red"),
            x("Ming Bombshell", 1000, 500, note: "Also called Cracker Jack.", "pung A, pung B, pung C, pung dragon, pair wind",
              "pung A, pung B, pung C, pung wind, pair dragon"),
            x("Green Waratah", 1000, 1000, "pung green, pung \(green), pung dots, pung characters, pair red"),
            x("Red Waratah", 1000, 1000, "pung red, pung \(red), pung dots, pung characters, pair green"),
            x("White Waratah", 1000, 1000, "pung white, pung \(blue), pung bamboo, pung characters, pair green red"),
            x("Sunrise", 1000, 1000, "pung 2-8 A, pung 2-8 B, pung 2-8 C, pung E, pair white"),
            x("Sunset", 1000, 1000, "pung 2-8 A, pung 2-8 B, pung 2-8 C, pung W, pair red"),
            x("Numbers in Parallel", 1500, 1500, "pung x A, pung x B, pung x C, pung honour, pair honour; x 2-8"),
            x("Windy 1s", 1000, 500, "pung 1 A, pung 1 B, pung 1 C, \(news), single wind"),
            x("Windy 9s", 1000, 500, "pung 9 A, pung 9 B, pung 9 C, \(news), single wind"),
            x("Three Sisters", 1000, 500, "pung 3 A, pung 3 B, pung 3 C, \(news), single wind"),
            x("Seven Brothers", 1000, 500, "pung 7 A, pung 7 B, pung 7 C, \(news), single wind"),
            x("Pair of Pungs", 1000, 500, "2 pungs A, 2 pungs B, pair C"),

            // Pungs in any suit
            g("All Pungs", 1500, "4 pungs number, pair number"),
            g("All Evens", 1500, "4 pungs number, pair number; numbers 2 4 6 8"),
            g("Mixed Pungs", 1500, wall: true, "4 pungs any, pair number"),
            x("All Honour Hand", 1500, 1500, "4 pungs terminal honour, pair terminal honour"),
            x("All Fives", 1000, 500, .open, "4 chows any, pair \(five); numbers 3-7", "pung \(five), 3 chows any, pair \(five); numbers 3-7",
              "2 pungs \(five), 2 chows any, pair \(five); numbers 3-7"),
            x("No Terminals", 1000, 500, "4 pungs number, knitted pair; numbers 2-8"),
            x("Queenslander's Choice", 1000, 500, "4 pungs number, pair number; numbers 4 7"),
            x("Heads & Tails", 1000, 1000, note: "Also called 1s & 9s, and All Terminals.", "4 pungs terminal, pair terminal"),
            x("Terminews", 1000, 1000, "3 pungs terminal, \(news), single wind"),

            // Winds and dragons
            x("Windy Dragons", 1000, 1000, note: "Also called Tempest.", "E E S S W W N N, 2 pungs dragon"),
            x("All Winds & Dragons", 1000, 1000, "4 pungs honour, pair honour"),
            x("Rio de Janeiro", 1000, 1000, "pung 1 A, pung 9 A, \(news), \(grw), single honour"),
            x("Three Great Scholars", 1500, 1500, .open, "pung red, pung green, pung white, pung A, pair A wind",
              "pung red, pung green, pung white, chow A, pair A wind"),
            x("Christmas", 1500, 1500, "pung 2 bamboo, pung 5 bamboo, pung red, pung green, pair white"),
            x("Civil War", 1500, 1500, "pung N, pung S, 1 8 6 1 A, 1 8 6 5 B"),
            x("Old Singapore", 1500, 1500, "1 8 1 9 A, 1 9 5 9 B, pung wind, pung dragon"),
            x("Four Blessings", 1500, 1500, "pung E, pung S, pung W, pung N, pair any"),
            x("Mandarin", 2000, 2000, "pung E, pung S, pung W, E S W, pair N", "pung E, pung S, pung N, E S N, pair W",
              "pung E, pung W, pung N, E W N, pair S", "pung S, pung W, pung N, S W N, pair E"),
            x("Crazy Monkey", 2000, 2000, "pung red, pung green, pung white, \(grw), pair own"),
            x("Enemies", 2000, 2000, "pung 1 A, pung 9 A, pung N, pung S, E W", "pung 1 A, pung 9 A, pung E, pung W, S N"),

            // Pairs
            g("Seven Twins", 500, wall: true, "7 different pairs any"),
            g("All Pair", 500, "7 different pairs \(suited)"),
            g("Heavenly Twins", 500, "7 different pairs A"),
            g("Knitting", 500, "7 knitted pairs A B"),
            g("Wind Pairs", 1000, "pair A, pair B, pair C, E E S S W W N N"),
            g("Wriggly Wall", 1000, "pair A, pair B, pair C, pair red, pair green, pair white, 2 different singles wind"),
            g("Warm Up Hand", 1000, "pair A, pair B, pair C, mixed chow, \(grw), pair wind"),
            g("Duck's Folly", 1000, "pair A, pair B, pair C, pair number, \(grw), pung wind"),
            g("Eternal Triangle", 1000, "pair A, pair B, pair C, \(news), \(grw), single honour"),
            g("Double Down Don", 1000, "pair 1 A, pair 1 B, pair 7 C, \(news), \(grw), single honour"),
            g("Duck Pond", 1000, "6 different pairs A, pair dragon"),
            g("Bundy Pairs", 1000, "6 different pairs A, pair own"),
            g("Windfall", 1000, "\(news), 5 different pairs A"),
            g("Jim Jam", 1000, "4 different pairs A, 3 different pairs honour"),
            g("Dragonette", 1000, "\(news), \(grw), single honour, 3 different pairs 2-8 A"),
            g("Dragon's Breath", 1000, "\(grw), single dragon, 5 different pairs number"),
            g("Earthly Twins", 1000, "7 pairs terminal"),
            g("All Pair Honours", 1000, "7 pairs terminal honour"),
            g("All Pair Jade", 1000, "pair green, 6 pairs \(green)"),
            g("All Pair Ruby Jade", 1000, "3 3 5 5 7 7 8 8 9 9 bamboo, pair green, pair red"),
            x("Golden Gates", 1000, 500, "2 2 4 4 6 6 8 8 bamboo, pung 1 9 bamboo, pung green"),
            g("Sparrow's Sanctuary", 1500, "1 1 1 1 2 2 3 3 4 4 6 6 8 8 bamboo"),
            g("Rose of Winds", 1500, "E E S S W W N N, pair red, pair green, pair white"),
        ]

        let hands = games.enumerated().map { index, game -> SetHand in
            let worth = HandValue(value: game.value, fishing: game.value * 2 / 5, exposed: game.exposed,
                                  exposedFishing: game.exposed.map { $0 * 2 / 5 })
            var hand = SetHand(name: game.name, tiles: game.tiles, play: game.play, fromTheWall: game.wall,
                               scores: [RuleSet.australian.rawValue: worth], note: game.note)
            hand.id = HandSet.fixedID(4, index)
            return hand
        }
        return HandSet(id: "scoring-games", name: "Australian Scoring Games",
                       about: "A long list of the special hands of the Western game as Australian clubs and tournaments play them, the hands of Thompson and Maloney's book among them and many more besides. Each is worth 500, 1,000, 1,500 or 2,000, with two fifths of that for fishing; where a hand may be played with sets claimed, the smaller amount is what it is worth then. Play it by itself, with By value for the scoring. The help says which of the list's hands could not be written and how each open point was read.",
                       hands: hands)
    }()
}
