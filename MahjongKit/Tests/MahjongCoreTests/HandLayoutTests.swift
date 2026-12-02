import Testing
@testable import MahjongCore

/// The hands in the closest-hands strip, laid out with the player's tiles: every rule set.
@Suite struct HandLayoutTests {
    /// Plays a hand with the computer players, calling `look` at every turn.
    func play(_ rules: RuleSet, seed: UInt64, options: [HouseRule]? = nil, goulash: Bool = false, look: (Game) -> Void) {
        var match = Match(config: MatchConfig(rules: rules, hands: 2, houseRules: options), seed: seed)
        if goulash { match.game = Game(rules: rules, dealer: match.game.dealer, seed: seed, goulash: true) }
        var rng = SeededRNG(seed: seed)
        var game = match.game
        var steps = 0
        while game.phase != .finished && steps < 1500 {
            steps += 1
            guard let seat = game.seatsToAct.first else { break }
            if game.phase == .turn && steps % 3 == 0 { look(game) }
            let action = Bot(level: .expert).decide(game, seat: seat, rng: &rng)
            _ = try? game.apply(action, by: seat)
        }
    }

    func held(_ groups: [HandLayout.Group]) -> [TileFace] {
        groups.flatMap { $0.slots.compactMap { if case .held(let f) = $0 { f } else { nil } } }
    }

    /// What is wrong with a layout, if anything: the count of tiles away, the gaps, and every
    /// tile of the hand in a part or among the spare ones, no tile twice.
    func faults(_ layout: HandLayout, away: Int, game: Game, seat: Seat) -> [String] {
        var out: [String] = []
        let p = game.players[seat]
        if layout.away != away { out.append("\(layout.away) away, the strip says \(away)") }
        let gaps = layout.groups.reduce(0) { $0 + $1.short }
        if gaps != layout.away { out.append("\(gaps) gaps for \(layout.away) away") }
        let inHand = (held(layout.groups.filter { !$0.onTable }) + layout.spare).map(\.index).sorted()
        if inHand != p.hand.map(\.face.index).sorted() { out.append("tiles lost: \(inHand.count) of \(p.hand.count)") }
        let onTable = held(layout.groups.filter(\.onTable)).map(\.index).sorted()
        if onTable != p.melds.flatMap(\.tiles).map(\.face.index).sorted() { out.append("sets on the table differ") }
        if layout.text.isEmpty { out.append("no words") }
        return out
    }

    func check(_ rules: RuleSet, seeds: ClosedRange<UInt64>, options: [HouseRule]? = nil, goulash: Bool = false) -> (wrong: [String], seen: Int) {
        var wrong: [String] = []
        var seen = 0
        for seed in seeds {
            play(rules, seed: seed, options: options, goulash: goulash) { game in
                for seat in 0..<4 {
                    for plan in Coach.chinesePlans(game, seat: seat) {
                        seen += 1
                        let label = "\(rules) seed \(seed) seat \(seat) \(plan.name) with \(game.players[seat].hand.map(\.face.description).joined(separator: " "))"
                        guard let layout = game.handLayout(named: plan.name, for: seat) else { wrong.append("\(label): no layout"); continue }
                        for f in faults(layout, away: plan.tilesAway, game: game, seat: seat) { wrong.append("\(label): \(f)") }
                    }
                    for line in Coach.cardProgress(game, seat: seat) {
                        seen += 1
                        let label = "american seed \(seed) seat \(seat) \(line.hand.pattern)"
                        guard let layout = game.cardLayout(line.hand.id, for: seat) else { wrong.append("\(label): no layout"); continue }
                        for f in faults(layout, away: line.distance, game: game, seat: seat) { wrong.append("\(label): \(f)") }
                    }
                }
            }
        }
        return (wrong, seen)
    }

    @Test(arguments: RuleSet.allCases) func everyHandInTheStripCanBeLaidOut(_ rules: RuleSet) {
        let result = check(rules, seeds: 1...6)
        // Indian has the one hand to aim for, so fewer are seen.
        #expect(result.seen > 40, "\(rules): only \(result.seen) hands looked at")
        #expect(result.wrong.isEmpty, "\(result.wrong.count) wrong, such as \(result.wrong.prefix(4))")
    }

    @Test func jokersTakeThePlaceOfTilesStillToCome() {
        // A British goulash and the Filipino joker both put wild tiles in the hand.
        let goulash = check(.british, seeds: 1...4, goulash: true)
        #expect(goulash.seen > 50 && goulash.wrong.isEmpty, "\(goulash.wrong.prefix(4))")
        let filipino = check(.filipino, seeds: 1...4, options: [.filipinoJoker])
        #expect(filipino.seen > 50 && filipino.wrong.isEmpty, "\(filipino.wrong.prefix(4))")
    }

    @Test func theRecordedReadingCountsAsTheQuickOneDoes() {
        var rng = SeededRNG(seed: 11)
        for _ in 0..<400 {
            var counts = [Int](repeating: 0, count: 34)
            for _ in 0..<Int.random(in: 4...14, using: &rng) {
                let i = Int.random(in: 0..<34, using: &rng)
                if counts[i] < 4 { counts[i] += 1 }
            }
            for (need, pungsOnly, maxRuns) in [(4, false, Int.max), (4, true, Int.max), (3, false, 1), (5, false, Int.max), (2, false, 0)] {
                let quick = Shanten.standard(counts, need: need, pungsOnly: pungsOnly, maxRuns: maxRuns)
                let reading = Shanten.reading(counts, need: need, pungsOnly: pungsOnly, maxRuns: maxRuns)
                #expect(reading.distance == quick)
                #expect(reading.sets.count + reading.partials.count <= need)
            }
            for jokers in 0...2 {
                #expect(IndianScorer.nearest(counts, need: 4, jokers: jokers, record: true).distance == IndianScorer.distance(counts, need: 4, jokers: jokers))
            }
        }
    }

    @Test func aChineseHandIsLaidOutPartByPart() throws {
        // Two chows of a Mixed Triple Chow made and the third one tile short.
        let filler = TileFace.parse("1m 9m 1p 9p 1s 9s E S W N C F P")
        let game = Game(rules: .chinese, hands: [TileFace.parse("345m 345p 35s 77s EE 9p"), filler, filler, filler],
                        wall: TileFace.parse("2m 2m 2m 2m 6m 6m 6m 6m"), dealer: 0)
        let plans = Coach.chinesePlans(game, seat: 0)
        let plan = try #require(plans.first { $0.name == "Mixed Triple Chow" })
        let layout = try #require(game.handLayout(named: plan.name, for: 0))
        #expect(layout.away == plan.tilesAway)
        #expect(layout.groups.contains { $0.slots == [.held(TileFace.parse("3s")[0]), .missing(TileFace.parse("4s")[0]), .held(TileFace.parse("5s")[0])] })
        #expect(layout.text.contains("3 sets shown first"))
    }
}
