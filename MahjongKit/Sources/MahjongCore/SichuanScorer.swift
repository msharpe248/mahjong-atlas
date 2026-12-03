import Foundation

/// A scoring element in Sichuan mahjong, worth a number of fan. Each fan doubles the hand.
public enum SichuanFan: String, CaseIterable, Sendable, Identifiable {
    // The hand
    case plain, allSimples, allPungs, goldenHook, sevenPairs, fullFlush, terminalSets, root
    // How the hand was won
    case selfDraw, kongFlower, kongDiscard, robbingKong, lastTile

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case hand = "The hand"
        case winning = "How the hand is won"
    }

    private var info: (name: String, chinese: String, fan: Int, group: Group, about: String) {
        switch self {
        case .plain: ("Plain Hand", "素胡", 0, .hand, "Four sets and a pair with nothing else to count.")
        case .allSimples: ("All Simples", "断幺九", 1, .hand, "No ones or nines.")
        case .allPungs: ("All Pungs", "大对子", 1, .hand, "Four pungs or kongs and a pair.")
        case .goldenHook: ("Golden Hook", "金钩钓", 1, .hand, "All four sets on the table, waiting on a single tile for the pair.")
        case .sevenPairs: ("Seven Pairs", "七对子", 2, .hand, "Seven pairs. Four of a kind count as two pairs, and as a Root.")
        case .fullFlush: ("Full Flush", "清一色", 2, .hand, "Every tile from one suit.")
        case .terminalSets: ("Terminals in Every Set", "全带幺", 2, .hand, "Every set and the pair include a one or a nine.")
        case .root: ("Root", "根", 1, .hand, "Each four of a kind in the hand, whether or not it was declared as a kong.")
        case .selfDraw: ("Self-Draw", "自摸", 1, .winning, "You drew the winning tile yourself.")
        case .kongFlower: ("Flower on the Kong", "杠上花", 1, .winning, "Winning on the replacement tile for a kong.")
        case .kongDiscard: ("Shot from the Kong", "杠上炮", 1, .winning, "Winning on the tile a player discards straight after making a kong.")
        case .robbingKong: ("Robbing the Kong", "抢杠", 1, .winning, "Winning on the tile another player adds to a pung.")
        case .lastTile: ("Last Tile", "海底捞月", 1, .winning, "Winning on the last tile of the wall.")
        }
    }

    public var name: String { info.name }
    public var chineseName: String { info.chinese }
    public var fan: Int { info.fan }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a completed Sichuan hand in fan.
///
/// A hand is four sets and a pair, or seven pairs, using at most two suits. Add up the fan for
/// everything that applies; each fan doubles what the hand is paid, up to the cap.
public enum SichuanScorer {
    /// The most fan a hand is paid for.
    public static let cap = 3
    /// The stake one unit of payment stands for.
    public static let base = 1

    /// What a hand of this many fan is paid by each player who pays.
    public static func value(fan: Int) -> Int { base << min(max(fan, 0), cap) }

    /// Whether these concealed tiles, with `melds` sets already made, form a complete hand.
    public static func isWinningShape(_ counts: [Int], melds: Int) -> Bool {
        ChineseScorer.canFormStandard(counts, need: 4 - melds) || (melds == 0 && ChineseScorer.isSevenPairs(counts))
    }

    /// Scores a completed hand, choosing the reading worth the most. Returns nil when the
    /// tiles are not a winning hand, or still include the suit the player gave up.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let counts = win.concealed.counts34
        var all = counts
        for m in win.melds { all[m.face.index] += m.kind == .kong ? 4 : 3 }
        let suits = Set((0..<27).filter { all[$0] > 0 }.map { $0 / 9 })
        if let gone = win.voidSuit, suits.contains(gone.rawValue) { return nil }
        guard suits.count <= 2 else { return nil }

        var best: [SichuanFan: Int]?
        var bestReading: [ScoredGroup]?
        func consider(_ bag: [SichuanFan: Int], _ reading: [ScoredGroup]?) {
            if best == nil || total(bag) > total(best!) { best = bag; bestReading = reading }
        }
        // Every four of a kind is a root, whether it was declared or sits in the hand.
        let roots = (0..<27).filter { all[$0] >= 4 }.count
        func finish(_ hand: [SichuanFan: Int]) -> [SichuanFan: Int] {
            var bag = hand
            if suits.count == 1 { bag[.fullFlush] = 1 }
            if (0..<27).allSatisfy({ all[$0] == 0 || ($0 % 9 != 0 && $0 % 9 != 8) }) { bag[.allSimples] = 1 }
            if roots > 0 { bag[.root] = roots }
            if win.selfDrawn { bag[.selfDraw] = 1 }
            if win.selfDrawn && win.isReplacement { bag[.kongFlower] = 1 }
            if !win.selfDrawn && win.isKongDiscard { bag[.kongDiscard] = 1 }
            if win.isRobbingKong { bag[.robbingKong] = 1 }
            if win.isLastTile { bag[.lastTile] = 1 }
            if bag.isEmpty { bag[.plain] = 1 }
            return bag
        }
        if win.melds.isEmpty && ChineseScorer.isSevenPairs(counts) {
            consider(finish([.sevenPairs: 1]), ScoredGroup.pairs(counts))
        }
        for d in ChineseScorer.decompositions(counts, need: 4 - win.melds.count) {
            var bag: [SichuanFan: Int] = [:]
            let chowsInHand = d.sets.filter(\.chow)
            if chowsInHand.isEmpty && win.melds.allSatisfy({ $0.kind != .chow }) {
                bag[.allPungs] = 1
                // Nothing left in the hand but the tile waiting for its pair.
                if win.melds.count == 4 { bag[.goldenHook] = 1 }
            }
            func hasTerminal(_ face: Int, chow: Bool) -> Bool {
                chow ? (face % 9 == 0 || face % 9 == 6) : (face % 9 == 0 || face % 9 == 8)
            }
            if d.sets.allSatisfy({ hasTerminal($0.face, chow: $0.chow) })
                && win.melds.allSatisfy({ hasTerminal($0.face.index, chow: $0.kind == .chow) })
                && hasTerminal(d.pair, chow: false) {
                bag[.terminalSets] = 1
            }
            consider(finish(bag), ScoredGroup.made(win.melds) + d.sets.map { .set(chow: $0.chow, face: $0.face) } + [.pair(d.pair)])
        }
        guard let bag = best else { return nil }
        let order = SichuanFan.allCases
        let lines = bag.sorted { order.firstIndex(of: $0.key)! < order.firstIndex(of: $1.key)! }
            .sorted { $0.key.fan * $0.value > $1.key.fan * $1.value }
            .map { ScoreLine(name: $0.value > 1 ? "\($0.key.name) ×\($0.value)" : $0.key.name, detail: $0.key.chineseName, points: $0.key.fan * $0.value) }
        var score = HandScore(lines: lines, points: total(bag))
        score.reading = bestReading
        return score
    }

    private static func total(_ bag: [SichuanFan: Int]) -> Int { bag.reduce(0) { $0 + $1.key.fan * $1.value } }
}
