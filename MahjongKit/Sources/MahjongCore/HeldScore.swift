import Foundation

/// A hand that did not go out, as it stood when play stopped: what a scorer needs to count
/// the parts of it that were already finished.
public struct HeldHand: Sendable {
    /// The tiles still in the hand.
    public var concealed: [TileFace]
    /// The sets on the table.
    public var melds: [ChineseMeld]
    public var seatWind: Wind
    public var prevalentWind: Wind
    /// The flowers, seasons and other bonus tiles set aside.
    public var flowerTiles: [TileFace]
    /// Sets in a complete hand, beside the pair.
    public var setsInHand: Int

    public init(concealed: [TileFace], melds: [ChineseMeld] = [], seatWind: Wind = .east, prevalentWind: Wind = .east,
                flowerTiles: [TileFace] = [], setsInHand: Int = 4) {
        self.concealed = concealed
        self.melds = melds
        self.seatWind = seatWind
        self.prevalentWind = prevalentWind
        self.flowerTiles = flowerTiles
        self.setsInHand = setsInHand
    }
}

/// Counting a hand that did not go out.
///
/// Under most rules only the hand that goes out is scored, so this is not a score anyone is
/// paid: it is what the finished parts of the hand would have brought to it. Two things count:
/// the finished sets (the ones on the table, and any pung or chow complete in the hand), and
/// the bonus tiles set aside. A pattern counts when the sets that make it are all there.
/// Nothing counts that needs the whole hand (a one-suit hand, all pungs, all chows), that
/// needs the pair, or that depends on how the hand is won.
///
/// Tiles in the hand can often be read more than one way (1-1-1-2-3 is a pung and two tiles,
/// or a chow and a pair). The reading that counts for most is taken, and among those the one
/// with the most finished sets.
public enum HeldScorer {
    typealias Selection = [(chow: Bool, face: Int)]

    /// Every way of taking up to `limit` finished sets out of `counts`, the empty way included.
    /// Each way is listed once: its sets run from the lowest tile up, a pung before a chow
    /// that starts on the same tile.
    static func selections(_ counts: [Int], limit: Int) -> [Selection] {
        var results: [Selection] = [[]]
        var c = counts
        var current: Selection = []
        func extend(from start: Int) {
            guard current.count < limit else { return }
            for k in start..<68 {
                let (i, chow) = (k / 2, k % 2 == 1)
                if chow {
                    guard i < 27, i % 9 <= 6, c[i] > 0, c[i + 1] > 0, c[i + 2] > 0 else { continue }
                    c[i] -= 1; c[i + 1] -= 1; c[i + 2] -= 1
                } else {
                    guard c[i] >= 3 else { continue }
                    c[i] -= 3
                }
                current.append((chow, i))
                results.append(current)
                extend(from: k)
                current.removeLast()
                if chow { c[i] += 1; c[i + 1] += 1; c[i + 2] += 1 } else { c[i] += 3 }
            }
        }
        extend(from: 0)
        return results
    }

    /// The best of the readings: the most points, then the most sets.
    private static func best<Bag>(_ hand: HeldHand, _ evaluate: (Selection) -> Bag, total: (Bag) -> Int) -> (bag: Bag, sets: Selection) {
        let counts = hand.concealed.filter { $0.index < 34 }.counts34
        var chosen: (bag: Bag, sets: Selection, total: Int)?
        for sets in selections(counts, limit: max(0, hand.setsInHand - hand.melds.count)) {
            let bag = evaluate(sets)
            let t = total(bag)
            if let c = chosen, (c.total, c.sets.count) >= (t, sets.count) { continue }
            chosen = (bag, sets, t)
        }
        return (chosen!.bag, chosen!.sets)
    }

    private static func reading(_ hand: HeldHand, _ sets: Selection) -> [ScoredGroup] {
        ScoredGroup.made(hand.melds) + sets.map { .set(chow: $0.chow, face: $0.face) }
    }

    private static func flowers(_ hand: HeldHand) -> (flowers: [Int], seasons: [Int]) {
        (hand.flowerTiles.filter { (34...37).contains($0.index) }.map { $0.index - 34 },
         hand.flowerTiles.filter { (38...41).contains($0.index) }.map { $0.index - 38 })
    }

    // MARK: Chinese Official

    /// Chinese Official: the patterns the finished sets make, and a point for each flower.
    public static func chinese(_ hand: HeldHand) -> HandScore {
        let made = hand.melds.map {
            ChineseScorer.SetItem(chow: $0.kind == .chow, kong: $0.kind == .kong, face: $0.face.index,
                                  concealed: $0.kind == .kong && $0.concealed)
        }
        let (bag, sets) = best(hand, { sets -> FanBag in
            let all = made + sets.map { ChineseScorer.SetItem(chow: $0.chow, kong: false, face: $0.face, concealed: !$0.chow) }
            var f = ChineseScorer.setFans(sets: all, pair: -1, seat: hand.seatWind, round: hand.prevalentWind)
            // All four of a tile, in finished sets, without a kong.
            var used = [Int](repeating: 0, count: 34)
            for s in all where !s.kong {
                for t in s.chow ? [s.face, s.face + 1, s.face + 2] : [s.face, s.face, s.face] { used[t] += 1 }
            }
            let hogs = used.filter { $0 == 4 }.count
            if hogs > 0 { f[.tileHog] = hogs }
            ChineseScorer.adjust(&f)
            return f
        }, total: ChineseScorer.total)
        var fans = bag.map { FanCount(fan: $0.key, count: $0.value) }
            .sorted { ($0.fan.points, -$0.fan.rawValue) > ($1.fan.points, -$1.fan.rawValue) }
        let points = fans.reduce(0) { $0 + $1.points }
        let flowers = hand.flowerTiles.count
        if flowers > 0 { fans.append(FanCount(fan: .flowerTiles, count: flowers)) }
        var score = HandScore(ChineseScore(fans: fans, points: points, flowerPoints: flowers))
        score.reading = reading(hand, sets)
        return score
    }

    // MARK: Hong Kong

    /// Hong Kong: pungs of dragons and of the seat and round winds, the player's own flower
    /// and season or a full set of either, and the limit hands that are sets alone.
    public static func hongKong(_ hand: HeldHand) -> HandScore {
        let (bag, sets) = best(hand, { sets -> [HongKongFaan: Int] in
            var bag: [HongKongFaan: Int] = [:]
            let pungs = hand.melds.filter { $0.kind != .chow }.map { (face: $0.face.index, kong: $0.kind == .kong, concealed: $0.concealed) }
                + sets.filter { !$0.chow }.map { (face: $0.face, kong: false, concealed: true) }
            let winds = pungs.filter { (27...30).contains($0.face) }.count
            let dragons = pungs.filter { $0.face >= 31 }.count
            // A limit hand counts alone.
            var limits: [HongKongFaan] = []
            if winds == 4 { limits.append(.greatWinds) }
            if pungs.count == 4 && pungs.allSatisfy(\.kong) { limits.append(.allKongs) }
            if pungs.count == 4 && pungs.allSatisfy(\.concealed) { limits.append(.selfTriplets) }
            if let top = limits.max(by: { $0.faan < $1.faan }) { return [top: 1] }
            if dragons == 3 { bag[.greatDragons] = 1 }
            for p in pungs {
                switch p.face {
                case 31: bag[.redDragon] = 1
                case 32: bag[.greenDragon] = 1
                case 33: bag[.whiteDragon] = 1
                case 27...30:
                    if p.face - 27 == hand.seatWind.rawValue { bag[.seatWind] = 1 }
                    if p.face - 27 == hand.prevalentWind.rawValue { bag[.prevailingWind] = 1 }
                default: break
                }
            }
            let (flowers, seasons) = flowers(hand)
            if flowers.count == 4 { bag[.allFlowers] = 1 } else if flowers.contains(hand.seatWind.rawValue) { bag[.ownFlower] = 1 }
            if seasons.count == 4 { bag[.allSeasons] = 1 } else if seasons.contains(hand.seatWind.rawValue) { bag[.ownSeason] = 1 }
            return bag
        }, total: { $0.reduce(0) { $0 + $1.key.faan * $1.value } })
        let order = HongKongFaan.allCases
        var score = lines(bag.map { (order.firstIndex(of: $0.key)!, $0.key.name, $0.key.chineseName, $0.key.faan, $0.value) },
                          limit: HongKongScorer.limit, unit: "faan")
        score.reading = reading(hand, sets)
        return score
    }

    // MARK: Taiwanese

    /// Taiwanese: pungs of dragons and of the seat and round winds, three or more concealed
    /// pungs, and the player's own flowers and seasons or a full set of either.
    public static func taiwanese(_ hand: HeldHand) -> HandScore {
        let (bag, sets) = best(hand, { sets -> [TaiwaneseTai: Int] in
            var bag: [TaiwaneseTai: Int] = [:]
            let pungs = hand.melds.filter { $0.kind != .chow }.map { (face: $0.face.index, concealed: $0.concealed) }
                + sets.filter { !$0.chow }.map { (face: $0.face, concealed: true) }
            let winds = pungs.filter { (27...30).contains($0.face) }.count
            let dragons = pungs.filter { $0.face >= 31 }.count
            if dragons == 3 { bag[.bigDragons] = 1 } else if dragons > 0 { bag[.dragon] = dragons }
            if winds == 4 {
                bag[.bigWinds] = 1
            } else {
                if pungs.contains(where: { $0.face == 27 + hand.prevalentWind.rawValue }) { bag[.roundWind] = 1 }
                if pungs.contains(where: { $0.face == 27 + hand.seatWind.rawValue }) { bag[.seatWind] = 1 }
            }
            let hidden = pungs.filter(\.concealed).count
            if hidden >= 5 { bag[.fiveConcealed] = 1 } else if hidden == 4 { bag[.fourConcealed] = 1 } else if hidden == 3 { bag[.threeConcealed] = 1 }
            let (flowers, seasons) = flowers(hand)
            let own = (flowers + seasons).filter { $0 == hand.seatWind.rawValue }.count
            if own > 0 { bag[.ownFlower] = own }
            let fullSets = (flowers.count == 4 ? 1 : 0) + (seasons.count == 4 ? 1 : 0)
            if fullSets > 0 { bag[.flowerSet] = fullSets }
            return bag
        }, total: { $0.reduce(0) { $0 + $1.key.tai * $1.value } })
        let order = TaiwaneseTai.allCases
        var score = lines(bag.map { (order.firstIndex(of: $0.key)!, $0.key.name, $0.key.chineseName, $0.key.tai, $0.value) }, limit: nil, unit: "tai")
        score.reading = reading(hand, sets)
        return score
    }

    // MARK: Singaporean

    /// Singaporean: the bonus tiles set aside, and pungs of dragons and of the seat and round winds.
    public static func singaporean(_ hand: HeldHand) -> HandScore {
        let (bag, sets) = best(hand, { sets -> [SingaporeTai: Int] in
            var bag = SingaporeScorer.bonusTai(hand.flowerTiles, seat: hand.seatWind)
            let pungs = hand.melds.filter { $0.kind != .chow }.map(\.face.index) + sets.filter { !$0.chow }.map(\.face)
            let dragons = pungs.filter { $0 >= 31 }.count
            let winds = pungs.filter { (27...30).contains($0) }.count
            if dragons == 3 { bag[.bigDragons] = 1 } else if dragons > 0 { bag[.dragon] = dragons }
            if winds == 4 {
                bag[.bigWinds] = 1
            } else {
                if pungs.contains(27 + hand.prevalentWind.rawValue) { bag[.prevailingWind] = 1 }
                if pungs.contains(27 + hand.seatWind.rawValue) { bag[.seatWind] = 1 }
            }
            return bag
        }, total: { $0.reduce(0) { $0 + $1.key.tai * $1.value } })
        let order = SingaporeTai.allCases
        var score = lines(bag.map { (order.firstIndex(of: $0.key)!, $0.key.name, $0.key.chineseName, $0.key.tai, $0.value) },
                          limit: SingaporeScorer.limit, unit: "tai")
        score.reading = reading(hand, sets)
        return score
    }

    /// The lines of a count, the largest first and then in the order of the rules' own list.
    private static func lines(_ items: [(order: Int, name: String, detail: String, each: Int, count: Int)], limit: Int?, unit: String) -> HandScore {
        var lines = items.sorted { ($1.each * $1.count, $0.order) < ($0.each * $0.count, $1.order) }
            .map { ScoreLine(name: $0.count > 1 ? "\($0.name) ×\($0.count)" : $0.name, detail: $0.detail, points: $0.each * $0.count) }
        let sum = items.reduce(0) { $0 + $1.each * $1.count }
        if let limit, sum > limit {
            lines.append(ScoreLine(name: "Limit", detail: "No hand counts for more than \(limit) \(unit)", points: limit - sum))
        }
        return HandScore(lines: lines, points: limit.map { min(sum, $0) } ?? sum)
    }
}
