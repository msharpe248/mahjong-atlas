import Foundation
import Testing
@testable import MahjongCore

/// The breakdown of a finished hand: every player's tiles set by set, and every payment.
@Suite struct HandSheetTests {
    /// Plays whole matches with the computer players and hands each finished hand to `look`.
    private func play(_ rules: RuleSet, seeds: ClosedRange<UInt64>, hands: Int = 8, options: [HouseRule]? = nil,
                      look: (Game, HandResult) throws -> Void) throws {
        for seed in seeds {
            var match = Match(config: MatchConfig(rules: rules, hands: hands, houseRules: options), seed: seed)
            var rng = SeededRNG(seed: seed)
            for _ in 0..<hands {
                var steps = 0
                while match.game.phase != .finished {
                    let seat = try #require(match.game.seatsToAct.first)
                    _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
                    steps += 1
                    try #require(steps < 5000, "a hand that never ends")
                }
                try look(match.game, try #require(match.game.result))
                match.recordResult()
                match.startNextHand()
            }
        }
    }

    /// Every rule set, with and without the options that change what is paid.
    private static let tables: [(RuleSet, [HouseRule]?)] = RuleSet.allCases.map { ($0, nil) } + [
        (.hongKong, [.sevenPairs]), (.riichi, [.redFives, .abortiveDraws]), (.singaporean, [.singaporeSevenPairs, .instantSets]),
        (.british, [.goulash]), (.filipino, [.jaiAlai, .doubleDice, .filipinoJoker]), (.indian, [.indianNoJokers]),
        (.australian, [.australianGoulash, .australianRepeats]),
    ]

    @Test(arguments: 0..<tables.count)
    func everyPaymentIsAccountedFor(_ index: Int) throws {
        let (rules, options) = Self.tables[index]
        var finished = 0, won = 0
        try play(rules, seeds: 1...4, options: options) { game, result in
            finished += 1
            if result.winner != nil { won += 1 }
            let transfers = try #require(result.transfers, "\(rules): the payments of a hand should be listed one by one")
            #expect(Transfer.net(transfers) == result.payments)
            #expect(transfers.allSatisfy { $0.amount > 0 && !$0.why.isEmpty })
        }
        #expect(finished == 32)
        #expect(won > 0, "\(rules): somebody should win a hand in four matches")
    }

    @Test(arguments: 0..<tables.count)
    func everyPlayerHasASheetHoldingAllTheirTiles(_ index: Int) throws {
        let (rules, options) = Self.tables[index]
        var read = 0, wins = 0
        try play(rules, seeds: 1...3, options: options) { game, result in
            let sheets = try #require(result.sheets)
            #expect(sheets.map(\.seat) == [0, 1, 2, 3])
            let winners = Set([result.winner].compactMap { $0 } + (result.otherWinners ?? []).map(\.seat))
            for sheet in sheets {
                let p = game.players[sheet.seat]
                #expect(sheet.won == winners.contains(sheet.seat))
                #expect(sheet.wind == game.seatWind(sheet.seat))
                #expect(sheet.flowers == p.flowers)
                // Every tile the player holds is in exactly one group. A second winner on the
                // same discard is shown with the tile that was not theirs to keep.
                let shown = sheet.groups.flatMap(\.tiles).map(\.id).sorted()
                let held = (p.hand + p.melds.flatMap(\.tiles)).map(\.id)
                let borrowed = sheet.won && !p.hand.contains { $0.id == sheet.winningTileID } ? [sheet.winningTileID].compactMap { $0 } : []
                #expect(shown == (held + borrowed).sorted(), "\(rules) seat \(sheet.seat)")
                #expect(sheet.groups.prefix(p.melds.count).allSatisfy { $0.melded })
                for group in sheet.groups {
                    switch group.kind {
                    case .pair: #expect(group.tiles.count == 2)
                    case .chow, .pung: #expect(group.tiles.count == 3)
                    case .kong: #expect(group.tiles.count == 4)
                    default: break
                    }
                }
                if sheet.won {
                    wins += 1
                    #expect(sheet.value != nil)
                    // A Taiwanese hand with no tai at all is paid the base and lists nothing.
                    #expect(!sheet.lines.isEmpty || sheet.value == 0)
                    #expect(sheet.waiting.isEmpty)
                    if sheet.groups.contains(where: { $0.kind == .pair }) { read += 1 }
                }
            }
            if let winner = result.winner {
                #expect(sheets[winner].value == result.points)
                #expect(sheets[winner].headline == result.headline)
            }
        }
        // Nearly every winning hand is sets and a pair, and is shown that way. Not so where
        // hands are read off a card or a sheet.
        if rules != .american && rules != .australian { #expect(read * 10 >= wins * 7, "\(rules): \(read) of \(wins) winning hands were read set by set") }
    }

    @Test func britishSetsCarryTheirPointsAndEveryHandIsScored() throws {
        var pungs = 0
        try play(.british, seeds: 1...8) { game, result in
            guard result.winner != nil else { return }
            let sheets = try #require(result.sheets)
            let scores = try #require(result.handScores)
            for sheet in sheets {
                #expect(sheet.value == scores[sheet.seat], "the sheet shows what the hand scored")
                for group in sheet.groups where group.kind == .pung || group.kind == .kong {
                    // A special hand is paid as a whole, so its sets carry no points of their own.
                    guard let value = group.value else { continue }
                    pungs += 1
                    let face = try #require(group.tiles.first { !$0.face.isJoker }?.face ?? group.tiles.first?.face)
                    if !group.tiles.contains(where: { $0.face.isJoker }) {
                        #expect(value == BritishScorer.setPoints(kong: group.kind == .kong, face: face, concealed: group.concealed))
                    }
                }
                for group in sheet.groups where group.kind == .chow { #expect(group.value == nil || group.value == 0) }
                // The points for sets and pairs are the lines that are not doubles, less the
                // ones for going out, the wall and the flowers.
                if sheet.setsScore {
                    let fromSets = sheet.groups.compactMap(\.value).reduce(0, +)
                    let named = sheet.lines.filter { $0.doubles == nil && ($0.name.hasPrefix("Pung") || $0.name.hasPrefix("Kong") || $0.name.hasPrefix("Pair")) }
                    #expect(fromSets == named.reduce(0) { $0 + $1.points })
                }
            }
        }
        #expect(pungs > 10)
    }

    @Test func riichiFuAddUpToTheFuOfTheHand() throws {
        var counted = 0
        try play(.riichi, seeds: 1...10) { game, result in
            guard let winner = result.winner, let sheet = result.sheets?[winner] else { return }
            guard let fu = sheet.fu else { return }
            counted += 1
            let total = fu.reduce(0) { $0 + $1.points }
            #expect(result.headline.contains("\(total) fu") || !result.headline.contains(" fu"), "\(result.headline) against \(fu)")
            // The fu shown under the sets are the ones in the list.
            let fromSets = sheet.groups.compactMap(\.value).reduce(0, +)
            let named = fu.filter { $0.name.hasPrefix("Pung") || $0.name.hasPrefix("Kong") || $0.name.hasPrefix("Pair of") }
            #expect(fromSets == named.reduce(0) { $0 + $1.points })
        }
        #expect(counted > 5)
    }

    @Test func aPlayerOneTileShortIsShownWhatTheyWereWaitingFor() throws {
        var waiting = 0
        try play(.hongKong, seeds: 1...4) { game, result in
            for sheet in try #require(result.sheets) where !sheet.won {
                #expect(sheet.waiting == game.waitingFaces(for: sheet.seat))
                #expect(sheet.lines.isEmpty && sheet.value == nil, "only the winner's hand scores in Hong Kong")
                if !sheet.waiting.isEmpty { waiting += 1 }
            }
        }
        #expect(waiting > 0)
    }

    @Test func aFinishedHandSurvivesBeingSaved() throws {
        var match = Match(config: MatchConfig(rules: .british, hands: 2), seed: 4)
        var rng = SeededRNG(seed: 4)
        while match.game.phase != .finished {
            let seat = try #require(match.game.seatsToAct.first)
            _ = try match.game.apply(Bot(level: .expert).decide(match.game, seat: seat, rng: &rng), by: seat)
        }
        match.recordResult()
        let copy = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        #expect(copy.history.first?.result.sheets == match.history.first?.result.sheets)
        #expect(copy.history.first?.result.transfers == match.history.first?.result.transfers)
        #expect(copy.history.first?.result.sheets?.count == 4)
    }

    @Test func aHandSavedBeforeTheBreakdownStillLoads() throws {
        // A result as build 5 wrote it has neither sheets nor transfers.
        let old = #"{"selfDrawn":false,"headline":"The wall ran out — no winner","lines":[],"points":0,"payments":[0,0,0,0]}"#
        let result = try JSONDecoder().decode(HandResult.self, from: Data(old.utf8))
        #expect(result.sheets == nil && result.transfers == nil)
    }
}
