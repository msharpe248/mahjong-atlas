import SwiftUI
import MahjongCore

// A part of a hand drawn as tiles. A tile that is settled (the East wind, the 5 of Dots) is
// drawn as itself. One that is still open (any wind, a number in some suit) is drawn as a
// wildcard: a tile with what is known written on it, a number above and a suit below.

/// One tile of a part as it is drawn: a real tile, or a wildcard with what is known of it.
enum TileGlyph: Hashable {
    /// What a wildcard is coloured by: the suit it belongs to, if that is known.
    enum Tint: Hashable {
        case none, characters, dots, bamboo, a, b, c

        init(_ ref: HandPattern.SuitRef?) {
            switch ref {
            case nil: self = .none
            case .named(let n)?: self = [.characters, .dots, .bamboo][min(max(n, 0), 2)]
            case .letter(let v)?: self = [.a, .b, .c][min(max(v, 0), 2)]
            }
        }

        /// The word written at the foot of a wildcard for this suit.
        var word: String {
            switch self {
            case .none: "any"
            case .characters: "Char"
            case .dots: "Dots"
            case .bamboo: "Bam"
            case .a: "A"
            case .b: "B"
            case .c: "C"
            }
        }

        /// A suit of the player's choosing, written as a letter in a disc.
        var isLetter: Bool { self == .a || self == .b || self == .c }
    }

    case face(TileFace)
    case wild(top: String, bottom: String, tint: Tint)

    /// What a screen reader says for the tile.
    var spoken: String {
        switch self {
        case .face(let face): face.name()
        case .wild(let top, let bottom, _): [top == "?" ? "any" : top, bottom].filter { !$0.isEmpty }.joined(separator: " ")
        }
    }
}

/// Which tile a pair, pung or kong may be, as the pictures of the editor hold it: numbers in
/// one suit (or in any), and winds and dragons beside them. Most parts of most hands can be
/// said this way; one that cannot is left as its text.
struct TileChoice: Equatable {
    enum Suit: String, CaseIterable, Identifiable {
        case any, characters, bamboo, dots, a, b, c

        var id: String { rawValue }
        var title: String {
            switch self {
            case .any: "Any suit"
            case .characters: "Characters"
            case .bamboo: "Bamboo"
            case .dots: "Dots"
            case .a: "Suit A"
            case .b: "Suit B"
            case .c: "Suit C"
            }
        }
        var ref: HandPattern.SuitRef? {
            switch self {
            case .any: nil
            case .characters: .named(0)
            case .dots: .named(1)
            case .bamboo: .named(2)
            case .a: .letter(0)
            case .b: .letter(1)
            case .c: .letter(2)
            }
        }
        init(_ ref: HandPattern.SuitRef?) {
            switch ref {
            case nil: self = .any
            case .named(let n)?: self = [.characters, .dots, .bamboo][min(max(n, 0), 2)]
            case .letter(let v)?: self = [.a, .b, .c][min(max(v, 0), 2)]
            }
        }
        var tint: TileGlyph.Tint { TileGlyph.Tint(ref) }
    }

    var suit = Suit.any
    /// The numbers it may be, 1 to 9. None: no numbered tile.
    var numbers: Set<Int> = []
    /// The number is one shared with other parts of the hand: 0, 1, 2 for x, y, z.
    var linked: Int?
    /// What is added to the shared number: x+1.
    var plus = 0
    var winds: Set<Int> = []
    var dragons: Set<Int> = []
    var ownWind = false
    /// The dragon that goes with the suit chosen.
    var suitDragon = false
    var flowers = false

    static let everyNumber = Set(1...9)
    static let everyWind = Set(0...3)
    static let everyDragon = Set(0...2)

    /// Any tile at all.
    static let anyTile = TileChoice(suit: .any, numbers: everyNumber, winds: everyWind, dragons: everyDragon)
    /// Any numbered tile: the suit and the number both open.
    static let anyNumbered = TileChoice(suit: .any, numbers: everyNumber)

    var hasNumbers: Bool { linked != nil || !numbers.isEmpty }
    var isEmpty: Bool { !hasNumbers && winds.isEmpty && dragons.isEmpty && !ownWind && !(suitDragon && suit != .any) && !flowers }

    /// The choice as the hand language writes it.
    var terms: [HandPattern.Term] {
        var out: [HandPattern.Term] = []
        let allHonours = winds == TileChoice.everyWind && dragons == TileChoice.everyDragon
        var honoursSaid = false
        if let v = linked {
            let rank = HandPattern.Rank.letter(v, plus: plus)
            if let ref = suit.ref { out.append(.suited([rank], ref)) } else { out += (0..<3).map { .suited([rank], .named($0)) } }
        } else if !numbers.isEmpty {
            let ranks = numbers.sorted().map(HandPattern.Rank.number)
            if let ref = suit.ref {
                out.append(.suited(ranks, ref))
            } else if numbers == TileChoice.everyNumber {
                if allHonours { out.append(.any); honoursSaid = true } else { out.append(.numbers) }
            } else if numbers == [1, 9] {
                out.append(.terminals)
            } else {
                out += (0..<3).map { .suited(ranks, .named($0)) }
            }
        }
        if !honoursSaid {
            if allHonours {
                out.append(.honours)
            } else {
                if winds == TileChoice.everyWind { out.append(.winds) } else { out += winds.sorted().map(HandPattern.Term.wind) }
                if dragons == TileChoice.everyDragon { out.append(.dragons) } else { out += dragons.sorted().map(HandPattern.Term.dragon) }
            }
        }
        if ownWind { out.append(.ownWind) }
        if suitDragon, let ref = suit.ref { out.append(.dragonOf(ref)) }
        if flowers { out.append(.flowers) }
        return out
    }

    init(suit: Suit = .any, numbers: Set<Int> = [], winds: Set<Int> = [], dragons: Set<Int> = []) {
        self.suit = suit
        self.numbers = numbers
        self.winds = winds
        self.dragons = dragons
    }

    /// Reads a choice from the hand language, or nil where it says something the pictures
    /// cannot: numbers in two different suits, or a mixture of numbers and number letters.
    init?(terms: [HandPattern.Term]) {
        var suited: [(ranks: [HandPattern.Rank], ref: HandPattern.SuitRef)] = []
        var anySuit: Set<Int>?
        var dragonRef: HandPattern.SuitRef?
        for term in terms {
            switch term {
            case .suited(let ranks, let ref): suited.append((ranks, ref))
            case .wind(let i): winds.insert(i)
            case .dragon(let i): dragons.insert(i)
            case .winds: winds = TileChoice.everyWind
            case .dragons: dragons = TileChoice.everyDragon
            case .honours: winds = TileChoice.everyWind; dragons = TileChoice.everyDragon
            case .terminals: anySuit = (anySuit ?? []).union([1, 9])
            case .numbers: anySuit = TileChoice.everyNumber
            case .any: anySuit = TileChoice.everyNumber; winds = TileChoice.everyWind; dragons = TileChoice.everyDragon
            case .ownWind: ownWind = true
            case .flowers: flowers = true
            case .dragonOf(let ref):
                guard dragonRef == nil || dragonRef == ref else { return nil }
                dragonRef = ref
            }
        }
        if let anySuit {
            guard suited.isEmpty else { return nil }
            suit = .any
            numbers = anySuit
        } else if suited.count == 1 || (suited.count == 3 && Set(suited.map(\.ranks)).count == 1
                                         && Set(suited.map(\.ref)) == [.named(0), .named(1), .named(2)]) {
            suit = suited.count == 1 ? Suit(suited[0].ref) : .any
            let ranks = suited[0].ranks
            if ranks.count == 1, case .letter(let v, let more) = ranks[0] {
                linked = v
                plus = more
            } else {
                for rank in ranks {
                    guard case .number(let n) = rank, (1...9).contains(n) else { return nil }
                    numbers.insert(n)
                }
                guard numbers.count == ranks.count else { return nil }
            }
        } else if !suited.isEmpty {
            return nil
        }
        if let dragonRef {
            // The dragon goes with the one suit the part has.
            if hasNumbers { guard suit.ref == dragonRef else { return nil } } else { suit = Suit(dragonRef) }
            suitDragon = true
        }
    }

    /// The one tile this is, where nothing is left open.
    var onlyFace: TileFace? {
        guard linked == nil, !ownWind, !suitDragon, !flowers else { return nil }
        if numbers.count == 1, winds.isEmpty, dragons.isEmpty, case .named(let s)? = suit.ref, let n = numbers.first {
            return TileFace(index: s * 9 + n - 1)
        }
        if numbers.isEmpty, winds.count + dragons.count == 1 {
            return TileFace(index: winds.first.map { 27 + $0 } ?? 31 + (dragons.first ?? 0))
        }
        return nil
    }

    /// How the choice is drawn on one tile.
    var glyph: TileGlyph {
        if let face = onlyFace { return .face(face) }
        var others: [String] = []
        if winds == TileChoice.everyWind && dragons == TileChoice.everyDragon {
            others.append("honour")
        } else {
            if winds == TileChoice.everyWind { others.append("wind") } else { others += winds.sorted().map { ["E", "S", "W", "N"][$0] } }
            if dragons == TileChoice.everyDragon { others.append("dragon") } else { others += dragons.sorted().map { ["red", "green", "white"][$0] } }
        }
        if ownWind { others.append("own wind") }
        if suitDragon && suit != .any { others.append("dragon") }
        if flowers { others.append("flower") }
        if self == TileChoice.anyTile { return .wild(top: "?", bottom: "any", tint: .none) }
        if hasNumbers {
            let top = linked.map { TileChoice.letter($0, plus: plus) } ?? TileChoice.label(numbers)
            return .wild(top: top, bottom: suit.tint.word + (others.isEmpty ? "" : " +"), tint: suit.tint)
        }
        if others.isEmpty { return .wild(top: "", bottom: "", tint: .none) }
        return .wild(top: "?", bottom: others.count > 2 ? "mixed" : others.joined(separator: " "), tint: suitDragon ? suit.tint : .none)
    }

    static func letter(_ v: Int, plus: Int) -> String {
        ["x", "y", "z"][min(max(v, 0), 2)] + (plus == 0 ? "" : plus > 0 ? "+\(plus)" : "\(plus)")
    }

    /// A few numbers as they fit on a tile: `?` for all of them, `2–8`, `1·9`, `odd`.
    static func label(_ numbers: Set<Int>) -> String {
        let sorted = numbers.sorted()
        guard let low = sorted.first, let high = sorted.last else { return "" }
        if numbers == everyNumber { return "?" }
        if sorted.count == 1 { return "\(low)" }
        if numbers == [1, 3, 5, 7, 9] { return "odd" }
        if numbers == [2, 4, 6, 8] { return "even" }
        if sorted.count == high - low + 1 { return "\(low)–\(high)" }
        if sorted.count <= 3 { return sorted.map(String.init).joined(separator: "·") }
        return "…"
    }
}

/// How the parts of a hand are drawn.
enum PatternGlyphs {
    /// The tiles of one copy of a part, and how many copies of it the hand has.
    static func block(_ item: HandPattern.Item) -> (tiles: [TileGlyph], copies: Int, different: Bool) {
        switch item {
        case .tiles(let terms):
            return (terms.flatMap(listed), 1, false)
        case .choice(let count, let different, let kind, let terms):
            let glyph = TileChoice(terms: terms)?.glyph ?? .wild(top: "?", bottom: "mixed", tint: .none)
            return ([TileGlyph](repeating: glyph, count: kind.rawValue), count, different)
        case .chow(let count, let ranks, let suits):
            let suit = suits.first
            if ranks.isEmpty {
                return (["n", "n+1", "n+2"].map { .wild(top: $0, bottom: TileGlyph.Tint(suit).word, tint: TileGlyph.Tint(suit)) }, count, false)
            }
            return (ranks.map { tile($0, suit) }, count, false)
        case .run(let length, let suits):
            let suit = suits.first
            let tops = (0..<max(length, 1)).map { $0 == 0 ? "n" : "+\($0)" }
            return (tops.map { .wild(top: $0, bottom: TileGlyph.Tint(suit).word, tint: TileGlyph.Tint(suit)) }, 1, false)
        case .mixedChow(let count):
            return (zip(["n", "n+1", "n+2"], ["①", "②", "③"]).map { .wild(top: $0, bottom: $1, tint: .none) }, count, false)
        case .knittedPair(let count, let suits):
            if suits.count == 2 { return (suits.map { .wild(top: "n", bottom: TileGlyph.Tint($0).word, tint: TileGlyph.Tint($0)) }, count, false) }
            return (["①", "②"].map { .wild(top: "n", bottom: $0, tint: .none) }, count, false)
        case .knittedTriple(let count):
            return ([TileGlyph.Tint.characters, .dots, .bamboo].map { .wild(top: "n", bottom: $0.word, tint: $0) }, count, false)
        case .mixedRun(let numbers):
            return (numbers.map { .wild(top: "\($0)", bottom: "mixed", tint: .none) }, 1, false)
        }
    }

    /// The short name of a part, said under its tiles.
    static func name(_ item: HandPattern.Item) -> String {
        switch item {
        case .tiles: "Tiles"
        case .choice(_, _, let kind, _): ["Tile", "Pair", "Pung", "Kong", "Five", "Six"][kind.rawValue - 1]
        case .chow: "Chow"
        case .run: "Run"
        case .mixedChow: "Mixed chow"
        case .knittedPair: "Knitted pair"
        case .knittedTriple: "Knitted triple"
        case .mixedRun: "Mixed run"
        }
    }

    /// One numbered tile: itself where the suit is named and the number given, or a wildcard.
    static func tile(_ rank: HandPattern.Rank, _ suit: HandPattern.SuitRef?) -> TileGlyph {
        switch (rank, suit) {
        case (.number(let n), .named(let s)?) where (1...9).contains(n): return .face(TileFace(index: s * 9 + n - 1))
        case (.number(let n), _): return .wild(top: "\(n)", bottom: TileGlyph.Tint(suit).word, tint: TileGlyph.Tint(suit))
        case (.letter(let v, let plus), _): return .wild(top: TileChoice.letter(v, plus: plus), bottom: TileGlyph.Tint(suit).word, tint: TileGlyph.Tint(suit))
        }
    }

    /// The tiles a word of a list stands for, every one of them part of the hand.
    static func listed(_ term: HandPattern.Term) -> [TileGlyph] {
        switch term {
        case .suited(let ranks, let suit): ranks.map { tile($0, suit) }
        case .wind(let i): [.face(TileFace(index: 27 + i))]
        case .dragon(let i): [.face(TileFace(index: 31 + i))]
        case .winds: (27...30).map { .face(TileFace(index: $0)) }
        case .dragons: (31...33).map { .face(TileFace(index: $0)) }
        case .honours: (27...33).map { .face(TileFace(index: $0)) }
        case .terminals: [0, 8, 9, 17, 18, 26].map { .face(TileFace(index: $0)) }
        case .numbers: [.wild(top: "all", bottom: "numbers", tint: .none)]
        case .any: [.wild(top: "all", bottom: "tiles", tint: .none)]
        case .ownWind: [.wild(top: "?", bottom: "own wind", tint: .none)]
        case .flowers: [.wild(top: "?", bottom: "flower", tint: .none)]
        case .dragonOf(let suit): [.wild(top: "?", bottom: "dragon", tint: TileGlyph.Tint(suit))]
        }
    }
}

// MARK: - Drawing

extension TileGlyph.Tint {
    /// The colour of the suit, in the inks of a tile style. The lettered suits have colours
    /// of their own, so that A is never taken for Bamboo.
    func color(_ style: TileStyle) -> Color {
        switch self {
        case .none: style.ink.color.opacity(0.7)
        case .characters: style.red.color
        case .dots: style.blue.color
        case .bamboo: style.green.color
        case .a: Color(red: 0.52, green: 0.27, blue: 0.72)
        case .b: Color(red: 0.86, green: 0.47, blue: 0.08)
        case .c: Color(red: 0.05, green: 0.55, blue: 0.6)
        }
    }
}

/// One tile of a part: a real tile, or a wildcard drawn as a tile with a broken line inside
/// it, a number or a question mark above and the suit below.
struct GlyphTile: View {
    var glyph: TileGlyph
    var width: CGFloat
    var style: TileStyle

    var body: some View {
        switch glyph {
        case .face(let face):
            TileView(face: face, width: width, style: style)
        case .wild(let top, let bottom, let tint):
            let height = TileView.height(for: width)
            let color = tint.color(style)
            Canvas { ctx, size in
                let w = size.width, h = size.height
                let depth = w * 0.09, radius = w * 0.14
                let body = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: radius)
                let top = CGRect(x: 0, y: 0, width: w, height: h - depth)
                ctx.fill(body, with: .color(style.back.color))
                ctx.fill(Path(roundedRect: top, cornerRadius: radius), with: .color(style.face.color))
                ctx.stroke(body, with: .color(.black.opacity(0.28)), lineWidth: max(0.5, w * 0.014))
                let inner = top.insetBy(dx: w * 0.09, dy: w * 0.09)
                ctx.stroke(Path(roundedRect: inner, cornerRadius: radius * 0.6), with: .color(color.opacity(0.75)),
                           style: StrokeStyle(lineWidth: max(1, w * 0.04), dash: [w * 0.12, w * 0.09]))
            }
            .frame(width: width, height: height)
            .overlay {
                VStack(spacing: 0) {
                    Text(top)
                        .font(.system(size: width * 0.46, weight: .bold, design: .rounded))
                        .foregroundStyle(style.ink.color)
                    if tint.isLetter && bottom.count <= 3 {
                        Text(bottom.prefix(1))
                            .font(.system(size: width * 0.26, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: width * 0.42, height: width * 0.42)
                            .background(Circle().fill(color))
                    } else {
                        Text(bottom)
                            .font(.system(size: width * 0.25, weight: .semibold, design: .rounded))
                            .foregroundStyle(color)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .padding(.horizontal, width * 0.13)
                .padding(.bottom, width * 0.09)
            }
        }
    }
}

/// A part of a hand drawn as its tiles, with a count after them where the hand has several.
struct PartGlyphs: View {
    @Environment(AppModel.self) private var app
    var item: HandPattern.Item
    var width: CGFloat

    var body: some View {
        let block = PatternGlyphs.block(item)
        HStack(spacing: width * 0.2) {
            HStack(spacing: 1) {
                ForEach(Array(block.tiles.enumerated()), id: \.offset) { _, glyph in
                    GlyphTile(glyph: glyph, width: width, style: app.tileStyle)
                }
            }
            if block.copies > 1 {
                Text("×\(block.copies)")
                    .font(.system(size: width * 0.6, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
