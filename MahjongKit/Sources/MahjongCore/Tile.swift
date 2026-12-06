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
/// 43–46 the Singaporean animals (cat, mouse, rooster, centipede), 47–50 the Vietnamese kings,
/// 51–54 the queens, 55–63 the Vietnamese jokers and the Big Flower (see `LimitedJoker`).
public struct TileFace: Hashable, Sendable, Comparable, CustomStringConvertible {
    public let index: Int

    public static let playableCount = 34
    public static let flowerIndex = 34
    public static let jokerIndex = 42

    public init(index: Int) {
        precondition((0...63).contains(index), "bad tile index \(index)")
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
    /// A flower or season, or one of the Vietnamese kings and queens.
    public var isFlower: Bool { (34...41).contains(index) || (47...54).contains(index) }
    /// Vietnamese: kings 1–4 and queens 1–4, two more quartets of flowers.
    public static func king(_ n: Int) -> TileFace { TileFace(index: 46 + n) }
    public static func queen(_ n: Int) -> TileFace { TileFace(index: 50 + n) }
    /// Vietnamese: the Big Flower, a flower worth more than the others. It comes with the
    /// jokers but stands for nothing.
    public static let bigFlower = TileFace(index: 59)
    public var isBigFlower: Bool { index == 59 }
    /// Vietnamese: a joker that stands for one kind of tile only.
    public var limitedJoker: LimitedJoker? { LimitedJoker(rawValue: index) }
    public var isLimitedJoker: Bool { limitedJoker != nil }
    public static func joker(_ kind: LimitedJoker) -> TileFace { TileFace(index: kind.rawValue) }
    /// Which of the four quartets a flower belongs to: flowers, seasons, kings, queens.
    public var flowerQuartet: Int? {
        switch index {
        case 34...37: 0
        case 38...41: 1
        case 47...50: 2
        case 51...54: 3
        default: nil
        }
    }
    /// Cat, mouse, rooster or centipede: a bonus tile in Singaporean play.
    public var isAnimal: Bool { (43...46).contains(index) }
    /// Set aside and replaced when drawn, in the rules that use it: a flower, season or animal.
    public var isBonus: Bool { isFlower || isAnimal || isBigFlower }
    /// The four animals, in order: cat, mouse, rooster, centipede.
    public static func animal(_ n: Int) -> TileFace { TileFace(index: 42 + n) }
    public var isJoker: Bool { index == 42 }
    public var suit: Suit? { isSuited ? Suit(rawValue: index / 9) : nil }
    /// 1–9 for suited tiles.
    public var rank: Int? { isSuited ? index % 9 + 1 : nil }
    public var wind: Wind? { isWind ? Wind(rawValue: index - 27) : nil }
    public var dragon: Dragon? { isDragon ? Dragon(rawValue: index - 31) : nil }
    public var isTerminal: Bool { isSuited && (index % 9 == 0 || index % 9 == 8) }
    /// 1–4 for flowers and seasons, and for the kings and queens.
    public var flowerNumber: Int? { isFlower ? (index < 47 ? (index - 34) % 4 + 1 : (index - 47) % 4 + 1) : nil }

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
        if let j = limitedJoker { return j.name }
        if isBigFlower { return "Big Flower" }
        if (47...50).contains(index) { return "King \(index - 46)" }
        if (51...54).contains(index) { return "Queen \(index - 50)" }
        if american { return "Flower" }
        let names = ["Plum", "Orchid", "Chrysanthemum", "Bamboo", "Spring", "Summer", "Autumn", "Winter"]
        return names[index - 34]
    }

    /// Compact code used in tests and reference data: `3m` `5p` `7s` (characters, dots, bamboo),
    /// `E S W N`, `C F P` (red, green, white dragon), `H` flower, `J` joker. Vietnamese: `K` and
    /// `Q` with a number for kings and queens, `V` with a number for the jokers.
    public var description: String {
        if let s = suit, let r = rank { return "\(r)\(["m", "p", "s"][s.rawValue])" }
        if let w = wind { return w.letter }
        if let d = dragon { return ["C", "F", "P"][d.rawValue] }
        if (47...50).contains(index) { return "K\(index - 46)" }
        if (51...54).contains(index) { return "Q\(index - 50)" }
        if index >= 55 { return "V\(index - 54)" }
        return isJoker ? "J" : isAnimal ? "A\(index - 42)" : "H\(index - 33)"
    }

    /// Parses compact notation such as `"123m 456p 99s EEE CC"`. Flowers and seasons can be
    /// numbered `1h`–`8h` (5–8 are the seasons) and the animals `1a`–`4a`. Vietnamese: kings
    /// `1k`–`4k`, queens `1q`–`4q`, and `1j`–`9j` for the Anything, Dot, Bamboo and Character
    /// Jokers, the Big Flower, and the Wind, Dragon, Number and Honor Jokers.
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
            case "k":
                out += digits.filter { (1...4).contains($0) }.map(TileFace.king)
                digits = []
            case "q":
                out += digits.filter { (1...4).contains($0) }.map(TileFace.queen)
                digits = []
            case "j":
                out += digits.filter { (1...9).contains($0) }.map { TileFace(index: 54 + $0) }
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

/// The Vietnamese jokers. Each stands for one kind of tile only. The raw value is the face
/// index. The Big Flower sits among them (index 59) but is a flower, not a joker.
public enum LimitedJoker: Int, CaseIterable, Sendable, Codable {
    case anything = 55, dot = 56, bamboo = 57, character = 58
    case wind = 60, dragon = 61, number = 62, honor = 63

    public var name: String {
        switch self {
        case .anything: "Anything Joker"
        case .dot: "Dot Joker"
        case .bamboo: "Bamboo Joker"
        case .character: "Character Joker"
        case .wind: "Wind Joker"
        case .dragon: "Dragon Joker"
        case .number: "Number Joker"
        case .honor: "Honor Joker"
        }
    }

    /// The character written on the tile.
    public var glyph: String {
        switch self {
        case .anything: "總"
        case .dot: "筒"
        case .bamboo: "索"
        case .character: "萬"
        case .wind: "喜"
        case .dragon: "元"
        case .number: "合"
        case .honor: "元喜"
        }
    }

    /// Whether the joker can stand for the tile with this face index (0–33).
    public func stands(for index: Int) -> Bool {
        switch self {
        case .anything: index < 34
        case .character: index < 9
        case .dot: (9..<18).contains(index)
        case .bamboo: (18..<27).contains(index)
        case .number: index < 27
        case .wind: (27...30).contains(index)
        case .dragon: (31...33).contains(index)
        case .honor: (27...33).contains(index)
        }
    }

    /// How many different tiles the joker can stand for. When two players call the same tile,
    /// the one whose jokers can stand for less has the better claim.
    public var reach: Int { (0..<34).filter(stands(for:)).count }

    /// The blue jokers are the Anything, Dot, Bamboo and Character Jokers. The rest, with the
    /// Big Flower, are the red ones.
    public var isBlue: Bool { self == .anything || self == .dot || self == .bamboo || self == .character }

    /// The seat each joker belongs to: it is worth more set aside by that player. The Honor
    /// Joker takes the seat of whichever joker it is played in place of.
    public func seat(honorFor replaced: LimitedJoker = .wind) -> Wind {
        switch self {
        case .anything: .east
        case .dot, .wind: .south
        case .bamboo, .dragon: .west
        case .character, .number: .north
        case .honor: replaced == .dragon ? .west : .south
        }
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
    /// Vietnamese, with more than one set of jokers: which copy of a joker this is, shown by
    /// the shape of its frame (0 rectangle, 1 circle, 2 diamond, 3 hexagon). Absent elsewhere.
    public private(set) var frame: Int?

    public init(id: Int, face: TileFace, red: Bool = false, frame: Int? = nil) {
        self.id = id
        self.face = face
        self.red = red ? true : nil
        self.frame = frame
    }
}

public enum RuleSet: String, Codable, CaseIterable, Sendable, Identifiable {
    case chinese, hongKong, taiwanese, riichi, sichuan, singaporean, vietnamese, british, filipino, indian, australian, american

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .chinese: "Chinese Official"
        case .hongKong: "Hong Kong"
        case .taiwanese: "Taiwanese"
        case .riichi: "Japanese Riichi"
        case .sichuan: "Sichuan Bloody Battle"
        case .singaporean: "Singaporean"
        case .vietnamese: "Vietnamese"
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
        case .vietnamese: "Sixteen flowers · jokers that each stand for one kind of tile · scored in phán and mủn"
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
        if self == .vietnamese { faces += (1...4).map(TileFace.king) + (1...4).map(TileFace.queen) }
        var redLeft: Set<Int> = redFives ? [4, 13, 22] : []
        return faces.enumerated().map { Tile(id: $0.offset, face: $0.element, red: redLeft.remove($0.element.index) != nil) }
    }

    /// The Vietnamese jokers that go with the 152 other tiles: `sets` copies of each of the
    /// eight (one in the Classic game), each copy with its own frame. With an Honor Joker in
    /// play it takes the place of the Wind or the Dragon Joker in every set.
    public static func vietnameseJokers(sets: Int, honorFor replaced: LimitedJoker? = nil, firstID: Int) -> [Tile] {
        var faces: [TileFace] = [.joker(.anything), .joker(.dot), .joker(.bamboo), .joker(.character),
                                 .bigFlower, .joker(.wind), .joker(.dragon), .joker(.number)]
        if let replaced, replaced == .wind || replaced == .dragon {
            faces = faces.map { $0 == .joker(replaced) ? .joker(.honor) : $0 }
        }
        var out: [Tile] = []
        for copy in 0..<max(1, min(sets, 4)) {
            for face in faces { out.append(Tile(id: firstID + out.count, face: face, frame: copy)) }
        }
        return out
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
