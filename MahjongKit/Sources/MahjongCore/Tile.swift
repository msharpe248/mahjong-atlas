import Foundation

public enum Suit: Int, Codable, CaseIterable, Sendable {
    case characters = 0, dots = 1, bamboo = 2
}

public enum Wind: Int, Codable, CaseIterable, Sendable {
    case east = 0, south, west, north

    public var next: Wind { Wind(rawValue: (rawValue + 1) % 4)! }
    public var name: String { ["East", "South", "West", "North"][rawValue] }
    public var letter: String { ["E", "S", "W", "N"][rawValue] }
    public var glyph: String { ["東", "南", "西", "北"][rawValue] }
}

public enum Dragon: Int, Codable, CaseIterable, Sendable {
    case red = 0, green, white

    public var name: String { ["Red", "Green", "White"][rawValue] }
}

/// The picture on a tile. Many physical tiles share a face.
///
/// Index layout: 0–8 characters, 9–17 dots, 18–26 bamboo, 27–30 winds (E S W N),
/// 31–33 dragons (red, green, white), 34–37 flowers, 38–41 seasons, 42 joker,
/// 43–46 the Singaporean animals (cat, mouse, rooster, centipede).
public struct TileFace: Hashable, Sendable, Comparable, CustomStringConvertible {
    public let index: Int

    public static let playableCount = 34
    public static let flowerIndex = 34
    public static let jokerIndex = 42

    public init(index: Int) {
        precondition((0...46).contains(index), "bad tile index \(index)")
        self.index = index
    }

    public static func suited(_ suit: Suit, _ rank: Int) -> TileFace {
        precondition((1...9).contains(rank))
        return TileFace(index: suit.rawValue * 9 + rank - 1)
    }
    public static func wind(_ w: Wind) -> TileFace { TileFace(index: 27 + w.rawValue) }
    public static func dragon(_ d: Dragon) -> TileFace { TileFace(index: 31 + d.rawValue) }
    /// Flowers 1–4 (plum, orchid, chrysanthemum, bamboo).
    public static func flower(_ n: Int) -> TileFace { TileFace(index: 33 + n) }
    /// Seasons 1–4 (spring, summer, autumn, winter).
    public static func season(_ n: Int) -> TileFace { TileFace(index: 37 + n) }
    public static let joker = TileFace(index: jokerIndex)

    public var isSuited: Bool { index < 27 }
    public var isHonor: Bool { (27...33).contains(index) }
    public var isWind: Bool { (27...30).contains(index) }
    public var isDragon: Bool { (31...33).contains(index) }
    public var isFlower: Bool { (34...41).contains(index) }
    /// Cat, mouse, rooster or centipede: a bonus tile in Singaporean play.
    public var isAnimal: Bool { (43...46).contains(index) }
    /// Set aside and replaced when drawn, in the rules that use it: a flower, season or animal.
    public var isBonus: Bool { isFlower || isAnimal }
    /// The four animals, in order: cat, mouse, rooster, centipede.
    public static func animal(_ n: Int) -> TileFace { TileFace(index: 42 + n) }
    public var isJoker: Bool { index == 42 }
    public var suit: Suit? { isSuited ? Suit(rawValue: index / 9) : nil }
    /// 1–9 for suited tiles.
    public var rank: Int? { isSuited ? index % 9 + 1 : nil }
    public var wind: Wind? { isWind ? Wind(rawValue: index - 27) : nil }
    public var dragon: Dragon? { isDragon ? Dragon(rawValue: index - 31) : nil }
    public var isTerminal: Bool { isSuited && (index % 9 == 0 || index % 9 == 8) }
    /// 1–4 for flowers and seasons.
    public var flowerNumber: Int? { isFlower ? (index - 34) % 4 + 1 : nil }

    public static func < (a: TileFace, b: TileFace) -> Bool { a.index < b.index }

    /// Display name. American play uses Crak / Dot / Bam and calls the white dragon Soap.
    public func name(american: Bool = false) -> String {
        if let s = suit, let r = rank {
            let n = american ? ["Crak", "Dot", "Bam"][s.rawValue] : ["Characters", "Dots", "Bamboo"][s.rawValue]
            return "\(r) \(n)"
        }
        if let w = wind { return "\(w.name) Wind" }
        if let d = dragon { return american && d == .white ? "Soap (White Dragon)" : "\(d.name) Dragon" }
        if isJoker { return "Joker" }
        if isAnimal { return ["Cat", "Mouse", "Rooster", "Centipede"][index - 43] }
        if american { return "Flower" }
        let names = ["Plum", "Orchid", "Chrysanthemum", "Bamboo", "Spring", "Summer", "Autumn", "Winter"]
        return names[index - 34]
    }

    /// Compact code used in tests and reference data: `3m` `5p` `7s` (characters, dots, bamboo),
    /// `E S W N`, `C F P` (red, green, white dragon), `H` flower, `J` joker.
    public var description: String {
        if let s = suit, let r = rank { return "\(r)\(["m", "p", "s"][s.rawValue])" }
        if let w = wind { return w.letter }
        if let d = dragon { return ["C", "F", "P"][d.rawValue] }
        return isJoker ? "J" : isAnimal ? "A\(index - 42)" : "H\(index - 33)"
    }

    /// Parses compact notation such as `"123m 456p 99s EEE CC"`. Flowers and seasons can be
    /// numbered `1h`–`8h` (5–8 are the seasons) and the animals `1a`–`4a`.
    public static func parse(_ text: String) -> [TileFace] {
        var out: [TileFace] = []
        var digits: [Int] = []
        for ch in text {
            if let d = ch.wholeNumberValue { digits.append(d); continue }
            switch ch {
            case "m", "p", "s":
                let suit: Suit = ch == "m" ? .characters : ch == "p" ? .dots : .bamboo
                out += digits.map { .suited(suit, $0) }
                digits = []
            case "h":
                out += digits.filter { (1...8).contains($0) }.map { TileFace(index: 33 + $0) }
                digits = []
            case "a":
                out += digits.filter { (1...4).contains($0) }.map(TileFace.animal)
                digits = []
            case "E": out.append(.wind(.east))
            case "S": out.append(.wind(.south))
            case "W": out.append(.wind(.west))
            case "N": out.append(.wind(.north))
            case "C": out.append(.dragon(.red))
            case "F": out.append(.dragon(.green))
            case "P": out.append(.dragon(.white))
            case "H": out.append(.flower(1))
            case "J": out.append(.joker)
            default: break
            }
        }
        return out
    }
}

extension TileFace: Codable {
    public init(from decoder: Decoder) throws {
        self.init(index: try decoder.singleValueContainer().decode(Int.self))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(index)
    }
}

/// One physical tile. `id` is stable for the whole hand so the UI can animate it.
public struct Tile: Hashable, Codable, Sendable, Identifiable {
    public let id: Int
    public let face: TileFace
    /// Riichi with red fives: this five is the red one. Absent for every other tile, so that
    /// saved games from before red fives still load.
    private var red: Bool?
    public var isRed: Bool { red == true }

    public init(id: Int, face: TileFace, red: Bool = false) {
        self.id = id
        self.face = face
        self.red = red ? true : nil
    }
}

public enum RuleSet: String, Codable, CaseIterable, Sendable, Identifiable {
    case chinese, hongKong, taiwanese, riichi, sichuan, singaporean, british, filipino, indian, australian, american

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .chinese: "Chinese Official"
        case .hongKong: "Hong Kong"
        case .taiwanese: "Taiwanese"
        case .riichi: "Japanese Riichi"
        case .sichuan: "Sichuan Bloody Battle"
        case .singaporean: "Singaporean"
        case .british: "British"
        case .filipino: "Filipino"
        case .indian: "Indian"
        case .australian: "Australian"
        case .american: "American"
        }
    }
    public var subtitle: String {
        switch self {
        case .chinese: "144 tiles · chows, pungs and kongs · 81 scoring patterns"
        case .hongKong: "144 tiles · chows, pungs and kongs · simple scoring in faan"
        case .taiwanese: "144 tiles · sixteen-tile hands of five sets · the dealer keeps the deal by winning"
        case .riichi: "136 tiles · riichi, dora and furiten · a hand needs a yaku"
        case .sichuan: "108 tiles · give up a suit · no chows · play on until three have won"
        case .singaporean: "148 tiles · four animal tiles · payments on the spot for kongs and bonus pairs"
        case .british: "Points and doubles · one chow a hand · special hands · everyone settles with everyone"
        case .filipino: "Sixteen tiles · winds and dragons are flowers · extras add to the payment"
        case .indian: "Mixed chows and crochets across the suits · flowers are jokers · the first Mahjong wins the hand"
        case .australian: "Western style · the Basic Hand or a special hand from the sheet · points for Mahjong and for fishing"
        case .american: "152 tiles · jokers · Charleston · hands from the card"
        }
    }

    /// A full unshuffled set of tiles for this rule set. With `redFives`, one five in each
    /// suit is red.
    public func makeTiles(redFives: Bool = false) -> [Tile] {
        var faces: [TileFace] = []
        // Sichuan is played with the three suits alone.
        for i in 0..<(self == .sichuan ? 27 : 34) { faces += Array(repeating: TileFace(index: i), count: 4) }
        if self != .riichi && self != .sichuan { for i in 34...41 { faces.append(TileFace(index: i)) } }
        if self == .american { faces += Array(repeating: .joker, count: 8) }
        if self == .singaporean { faces += (1...4).map(TileFace.animal) }
        var redLeft: Set<Int> = redFives ? [4, 13, 22] : []
        return faces.enumerated().map { Tile(id: $0.offset, face: $0.element, red: redLeft.remove($0.element.index) != nil) }
    }
}

/// Small, fast, seedable generator so that a game can be replayed exactly from its seed.
public struct SeededRNG: RandomNumberGenerator, Codable, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension Array where Element == TileFace {
    /// Counts per face index for the 34 ordinary faces. Flowers and jokers are ignored.
    public var counts34: [Int] {
        var c = [Int](repeating: 0, count: 34)
        for f in self where f.index < 34 { c[f.index] += 1 }
        return c
    }
}
