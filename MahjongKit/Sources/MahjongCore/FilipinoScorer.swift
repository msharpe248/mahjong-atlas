import Foundation

/// Something a Filipino hand is paid for. Amounts are in quarters of a full stake: going out is
/// worth 4, and each extra adds 1 (a quarter) or 2 (a half).
public enum FilipinoBonus: String, CaseIterable, Sendable, Identifiable {
    // Going out
    case winning, allChows, allPungs, concealed, allRevealed, quickWin, pureStraight, fullFlush, sevenPairs
    // The wait
    case backToBack, single, paningit
    // Flowers at the end
    case noFlowersAtWin
    // Paid at once, during the hand
    case noFlowers, thirteenFlowers, openKong, secretKong, sagasa

    public var id: String { rawValue }

    public enum Group: String, CaseIterable, Sendable {
        case hand = "The hand"
        case wait = "What you were waiting for"
        case instant = "Paid at once"
    }

    private var info: (name: String, local: String, value: Int, group: Group, about: String) {
        switch self {
        case .winning: ("Going out", "todas", 4, .hand, "Every winning hand: five sets and a pair, or seven pairs and a set.")
        case .allChows: ("All Chows", "", 1, .hand, "Every set is a run.")
        case .allPungs: ("All Pongs", "todo pong", 1, .hand, "Every set is a pong or a kang.")
        case .concealed: ("Concealed Hand", "all up", 1, .hand, "No set claimed from a discard: none of your tiles were on show.")
        case .allRevealed: ("All Revealed", "all down", 1, .hand, "All five sets on the table, waiting only to pair the last tile.")
        case .quickWin: ("Quick Win", "before the fifth", 1, .hand, "Going out within the first five discards of the hand.")
        case .pureStraight: ("Pure Straight", "escalera", 2, .hand, "1 to 9 in one suit, as three runs.")
        case .fullFlush: ("Full Flush", "", 2, .hand, "Every tile from one suit.")
        case .sevenPairs: ("Seven Pairs", "siete pares", 2, .hand, "Seven pairs and one set of three.")
        case .noFlowersAtWin: ("No Flowers", "sin flores", 1, .hand, "Going out without a single flower. This is on top of the payment at the deal.")
        case .backToBack: ("Back to Back", "", 1, .wait, "Waiting on two pairs, either of which a third tile would finish.")
        case .single: ("Single", "", 1, .wait, "Only one tile could finish the hand: the end of a run, or the other half of the pair.")
        case .paningit: ("Paningit", "paningit", 1, .wait, "Only one tile could finish the hand, and it is the middle of a run. This takes the place of Single.")
        case .noFlowers: ("No Flowers at the deal", "sin flores", 1, .instant, "Dealt a hand with no flowers at all: paid by everyone at once.")
        case .thirteenFlowers: ("Thirteen Flowers", "", 1, .instant, "Collecting a thirteenth flower: paid by everyone at once.")
        case .openKong: ("Kang", "kang", 1, .instant, "A kang made with a discard: paid by everyone at once.")
        case .secretKong: ("Secret", "secret", 2, .instant, "A kang of four tiles you drew yourself, kept face down: paid by everyone at once.")
        case .sagasa: ("Sagasa", "sagasa", 2, .instant, "Adding the fourth tile you drew to a pong you had shown: paid by everyone at once.")
        }
    }

    public var name: String { info.name }
    public var localName: String { info.local }
    public var value: Int { info.value }
    public var group: Group { info.group }
    public var summary: String { info.about }
}

/// Scores a Filipino hand of seventeen tiles. Only the three suits are played: winds and
/// dragons are flowers, set aside like the rest.
public enum FilipinoScorer {
    /// What going out is worth, before extras. Extras are quarters and halves of it.
    public static let stake = 4

    /// Seven pairs and a set of three, from the tiles in hand and at most one set on the table.
    static func isSevenPairsAndASet(_ counts: [Int], melds: Int) -> Bool {
        if melds == 1 { return counts.prefix(34).reduce(0, +) == 14 && counts.allSatisfy { $0 % 2 == 0 } }
        guard melds == 0, counts.prefix(34).reduce(0, +) == 17 else { return false }
        var c = counts
        for i in 0..<27 {
            if c[i] >= 3 {
                c[i] -= 3
                if c.allSatisfy({ $0 % 2 == 0 }) { return true }
                c[i] += 3
            }
            if i % 9 <= 6, c[i] > 0, c[i + 1] > 0, c[i + 2] > 0 {
                c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1
                let ok = c.allSatisfy { $0 % 2 == 0 }
                c[i] += 1; c[i + 1] += 1; c[i + 2] += 1
                if ok { return true }
            }
        }
        return false
    }

    public static func isWinningShape(_ counts: [Int], melds: Int) -> Bool {
        ChineseScorer.canFormStandard(counts, need: 5 - melds) || isSevenPairsAndASet(counts, melds: melds)
    }

    /// The tiles that would have completed the hand before the winning one arrived.
    static func waits(_ win: ChineseWin) -> [Int] {
        var counts = win.concealed.counts34
        counts[win.winningTile.index] -= 1
        var out: [Int] = []
        for t in 0..<27 where counts[t] < 4 {
            counts[t] += 1
            if isWinningShape(counts, melds: win.melds.count) { out.append(t) }
            counts[t] -= 1
        }
        return out
    }

    /// Scores a completed hand, choosing the reading worth the most. Returns nil when the tiles
    /// are not a hand. `points` is what one player owes before any doubling.
    public static func score(_ win: ChineseWin) -> HandScore? {
        let counts = win.concealed.counts34
        let t = win.winningTile.index
        let waiting = waits(win)
        var best: [FilipinoBonus]?
        func total(_ bag: [FilipinoBonus]) -> Int { bag.reduce(0) { $0 + $1.value } }
        func consider(_ bag: [FilipinoBonus]) {
            if best == nil || total(bag) > total(best!) { best = bag }
        }
        var common: [FilipinoBonus] = [.winning]
        if win.melds.allSatisfy({ $0.kind == .kong && $0.concealed }) { common.append(.concealed) }
        if win.isQuickWin { common.append(.quickWin) }
        if win.flowers == 0 && win.flowerTiles.isEmpty { common.append(.noFlowersAtWin) }
        let all = win.concealed.map(\.index) + win.melds.flatMap { m in
            m.kind == .chow ? [m.face.index, m.face.index + 1, m.face.index + 2] : [m.face.index]
        }
        if Set(all.map { $0 / 9 }).count == 1 { common.append(.fullFlush) }

        if isSevenPairsAndASet(counts, melds: win.melds.count) {
            // The last tile always pairs one already held, so only that tile would do.
            consider(common + [.sevenPairs] + (waiting.count == 1 ? [.single] : []))
        }
        for d in ChineseScorer.decompositions(counts, need: 5 - win.melds.count) {
            var bag = common
            var sets = win.melds.map { (chow: $0.kind == .chow, face: $0.face.index) }
            sets += d.sets.map { (chow: $0.chow, face: $0.face) }
            if sets.allSatisfy(\.chow) { bag.append(.allChows) }
            if sets.allSatisfy({ !$0.chow }) { bag.append(.allPungs) }
            if win.melds.count == 5 && win.melds.allSatisfy({ !$0.concealed }) { bag.append(.allRevealed) }
            if (0..<3).contains(where: { s in [0, 3, 6].allSatisfy { r in sets.contains { $0.chow && $0.face == s * 9 + r } } }) {
                bag.append(.pureStraight)
            }
            // The wait, read from where the winning tile sits in this arrangement.
            let inPung = d.sets.contains { !$0.chow && $0.face == t }
            let middle = d.sets.contains { $0.chow && $0.face + 1 == t }
            if inPung && waiting.count >= 2 && waiting.contains(d.pair) {
                bag.append(.backToBack)
            } else if waiting.count == 1 {
                bag.append(middle && d.pair != t ? .paningit : .single)
            }
            consider(bag)
        }
        guard let bag = best else { return nil }
        let lines = bag.map { ScoreLine(name: $0.name, detail: $0.localName, points: $0.value) }
        return HandScore(lines: lines, points: total(bag))
    }
}
