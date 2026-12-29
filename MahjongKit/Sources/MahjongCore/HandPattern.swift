import Foundation

/// The tiles of a hand, written as text a player can read, type and pass on.
///
/// A pattern is a list of items separated by commas. Each item is one part of the hand:
///
///     1-9 A, E S W N, single wind            a run in one suit, each wind, one wind paired
///     pung 1 A, pung 9 A, 2-8 A, single 2-8 A
///     7 different pairs terminal honour
///     chow A, chow B, chow C, pung own, pair dragon
///     pung x A, pung x B, pung x C, pung honour, pair any; x 2-8
///
/// - A list of tiles with nothing in front of it means every tile listed: `1-9 A`, `E S W N`,
///   `red green white`, `2 4 4 6 6 6 A`, `each wind`.
/// - `single`, `pair`, `pung`, `kong`, `quint` and `sextet` mean that many of one tile chosen
///   from the tiles that follow. A number in front repeats the part, and `different` keeps the
///   repeats from choosing the same tile twice.
/// - `chow A` is any three in a row in that suit, `chow 123 dots` those three; `run 4 A` is any
///   four in a row as single tiles.
/// - `mixed chow` is three numbers in a row, one from each suit; `knitted pair` and
///   `knitted triple` are one number in two or three suits; `mixed run 1-7` is those numbers
///   in order with no two neighbours in the same suit.
/// - `A`, `B` and `C` stand for suits, any three as long as they differ. `bamboo`,
///   `characters` and `dots` name one. `x`, `y` and `z` stand for numbers that differ.
/// - `wind`, `dragon`, `honour`, `terminal`, `number` and `any` are kinds of tile; `own` is the
///   player's own wind, and `dragon of A` the dragon that goes with a suit (Characters red,
///   Bamboo green, Dots white).
/// - After a semicolon, `x 2-8` keeps a number within a range and `A characters dots` keeps a
///   suit to those named. A suit followed by numbers keeps the whole hand to those tiles of
///   it: `bamboo 2 3 4 6 8` (only the green Bamboos), `A 1-4`, or `numbers 3-7` for every suit.
public struct HandPattern: Sendable, Hashable {
    public enum SuitRef: Hashable, Sendable {
        /// 0 Characters, 1 Dots, 2 Bamboo.
        case named(Int)
        /// 0, 1, 2 for A, B, C.
        case letter(Int)
    }

    public enum Rank: Hashable, Sendable {
        case number(Int)
        /// 0, 1, 2 for x, y, z, and what to add to it.
        case letter(Int, plus: Int)
    }

    public enum Term: Hashable, Sendable {
        case suited([Rank], SuitRef)
        case wind(Int)
        case dragon(Int)
        case winds, dragons, honours, terminals, numbers, any, flowers
        case ownWind
        case dragonOf(SuitRef)
    }

    public enum Kind: Int, Sendable, CaseIterable {
        case single = 1, pair, pung, kong, quint, sextet

        public var word: String { ["single", "pair", "pung", "kong", "quint", "sextet"][rawValue - 1] }
        public var plural: String { word + "s" }
    }

    public enum Item: Hashable, Sendable {
        /// Every tile listed.
        case tiles([Term])
        /// `count` parts, each `kind` of one tile chosen from the terms.
        case choice(count: Int, different: Bool, kind: Kind, of: [Term])
        /// Three in a row in one suit. No ranks: any three. No suits: any suit.
        case chow(count: Int, ranks: [Rank], suits: [SuitRef])
        /// This many in a row as single tiles, in one of these suits (none given: any suit).
        case run(length: Int, suits: [SuitRef])
        case mixedChow(count: Int)
        /// The same number in two suits: these two, or any two.
        case knittedPair(count: Int, suits: [SuitRef])
        case knittedTriple(count: Int)
        /// These numbers in order, each in a suit different from its neighbours'.
        case mixedRun([Int])
    }

    public var items: [Item]
    /// The numbers a letter may stand for, where the pattern says.
    public var numberLimits: [Int: [Int]] = [:]
    /// The suits a letter may stand for, where the pattern says.
    public var suitLimits: [Int: [Int]] = [:]
    /// The only numbers of a suit the hand may hold anywhere in it, where the pattern says.
    public var tileLimits: [TileLimit] = []

    /// A suit, or every suit, kept to some of its numbers throughout the hand.
    public struct TileLimit: Hashable, Sendable {
        /// Nil is every suit.
        public var suit: SuitRef?
        public var numbers: [Int]

        public init(suit: SuitRef?, numbers: [Int]) {
            self.suit = suit
            self.numbers = numbers
        }
    }

    public init(items: [Item] = []) { self.items = items }

    public struct Problem: Error, Sendable, Equatable, CustomStringConvertible {
        public var message: String
        public init(_ message: String) { self.message = message }
        public var description: String { message }
    }

    // MARK: Reading the text

    static let suitNames: [String: Int] = [
        "characters": 0, "character": 0, "chars": 0, "char": 0, "craks": 0, "crak": 0, "cracks": 0, "crack": 0, "wan": 0,
        "dots": 1, "dot": 1, "circles": 1, "circle": 1, "balls": 1,
        "bamboo": 2, "bamboos": 2, "bams": 2, "bam": 2, "sticks": 2,
    ]
    static let windNames: [String: Int] = ["e": 0, "east": 0, "s": 1, "south": 1, "w": 2, "west": 2, "n": 3, "north": 3]
    static let dragonNames: [String: Int] = ["red": 0, "green": 1, "white": 2, "soap": 2]
    static let kindNames: [String: Kind] = {
        var out: [String: Kind] = [:]
        for k in Kind.allCases { out[k.word] = k; out[k.plural] = k }
        out["one"] = .single
        out["pong"] = .pung; out["pongs"] = .pung
        out["four"] = .kong
        return out
    }()
    static let fillers: Set<String> = ["of", "in", "and", "or", "+", "the", "is", "="]

    public init(_ text: String) throws {
        // A line written as an American card writes it is read that way.
        if HandPattern.looksLikeACard(text) {
            self = try HandPattern(card: text)
            return
        }
        var body = text
        var limits = ""
        if let at = body.firstIndex(of: ";") {
            limits = String(body[body.index(after: at)...])
            body = String(body[..<at])
        }
        var items: [Item] = []
        for piece in body.split(separator: ",") {
            let words = HandPattern.words(String(piece))
            guard !words.isEmpty else { continue }
            items.append(try HandPattern.item(words))
        }
        guard !items.isEmpty else { throw Problem("No tiles are given.") }
        self.items = items
        try readLimits(limits)
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\u{00A0}" })
            .map(String.init)
    }

    private static func isCount(_ word: String) -> Int? {
        guard let n = Int(word), (1...14).contains(n) else { return nil }
        return n
    }

    private static func item(_ all: [String]) throws -> Item {
        var words = all
        var count = 1
        var different = false
        // A number counts parts only when a part's word follows it.
        if words.count > 1, let n = isCount(words[0]) {
            let next = words[1]
            if ["different", "distinct", "chow", "chows", "mixed", "knitted"].contains(next) || kindNames[next] != nil {
                count = n
                words.removeFirst()
            }
        }
        if let first = words.first, first == "different" || first == "distinct" {
            different = true
            words.removeFirst()
        }
        guard let head = words.first else { throw Problem("Something is missing after a number.") }
        let rest = Array(words.dropFirst())
        switch head {
        case "chow", "chows":
            let terms = try self.terms(rest, wholeSuits: true)
            var ranks: [Rank] = []
            var suits: [SuitRef] = []
            for term in terms {
                switch term {
                case .suited(let r, let s):
                    if !(r.count == 9 && r == (1...9).map(Rank.number)) {
                        guard ranks.isEmpty || ranks == r else { throw Problem("A chow is one set of three numbers.") }
                        ranks = r
                    }
                    suits.append(s)
                case .any, .numbers: break
                default: throw Problem("A chow is made of numbers in a suit.")
                }
            }
            if !ranks.isEmpty {
                guard ranks.count == 3 else { throw Problem("A chow is three numbers in a row.") }
            }
            return .chow(count: count, ranks: ranks, suits: suits)
        case "run":
            guard let first = rest.first, let n = Int(first), (2...9).contains(n) else {
                throw Problem("Say how long the run is, from 2 to 9: “run 4 A”.")
            }
            let terms = try self.terms(Array(rest.dropFirst()), wholeSuits: true)
            var suits: [SuitRef] = []
            for term in terms {
                switch term {
                case .suited(_, let s): suits.append(s)
                case .any, .numbers: break
                default: throw Problem("A run is made of numbers in a suit.")
                }
            }
            return .run(length: n, suits: suits)
        case "mixed":
            guard let what = rest.first else { throw Problem("“mixed” needs “chow” or “run” after it.") }
            if what == "chow" || what == "chows" { return .mixedChow(count: count) }
            if what == "run" {
                let ranks = try numbers(Array(rest.dropFirst()))
                guard ranks.count >= 2 else { throw Problem("A mixed run needs its numbers: “mixed run 1-7”.") }
                return .mixedRun(ranks)
            }
            throw Problem("“mixed” needs “chow” or “run” after it.")
        case "knitted":
            guard let what = rest.first else { throw Problem("“knitted” needs “pair” or “triple” after it.") }
            if what == "triple" || what == "triples" { return .knittedTriple(count: count) }
            if what == "pair" || what == "pairs" {
                let terms = try self.terms(Array(rest.dropFirst()), wholeSuits: true)
                var suits: [SuitRef] = []
                for term in terms {
                    guard case .suited(_, let s) = term else { throw Problem("After “knitted pair” give two suits, or nothing.") }
                    suits.append(s)
                }
                guard suits.isEmpty || suits.count == 2 else { throw Problem("A knitted pair uses two suits.") }
                return .knittedPair(count: count, suits: suits)
            }
            throw Problem("“knitted” needs “pair” or “triple” after it.")
        default:
            if let kind = kindNames[head] {
                let set = try self.terms(rest, wholeSuits: true)
                guard !set.isEmpty else { throw Problem("Say which tiles the \(kind.word) may be: “\(kind.word) wind”.") }
                return .choice(count: count, different: different, kind: kind, of: set)
            }
            guard count == 1, !different else { throw Problem("“\(head)” is not a kind of set.") }
            let listed = try self.terms(words, wholeSuits: false)
            guard !listed.isEmpty else { throw Problem("No tiles are given.") }
            return .tiles(listed)
        }
    }

    private static func numbers(_ words: [String]) throws -> [Int] {
        var out: [Int] = []
        for w in words where !fillers.contains(w) {
            guard let ranks = self.ranks(w) else { throw Problem("“\(w)” is not a number from 1 to 9.") }
            for r in ranks {
                guard case .number(let n) = r else { throw Problem("A mixed run is written with numbers.") }
                out.append(n)
            }
        }
        return out
    }

    /// The ranks a word stands for, or nil if it is not a word for ranks.
    private static func ranks(_ word: String) -> [Rank]? {
        if word == "odd" { return [1, 3, 5, 7, 9].map(Rank.number) }
        if word == "even" { return [2, 4, 6, 8].map(Rank.number) }
        if word.allSatisfy({ ("1"..."9").contains($0) }), !word.isEmpty {
            return word.map { .number(Int(String($0))!) }
        }
        let parts = word.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]), (1...9).contains(a), (1...9).contains(b), a <= b {
            return (a...b).map(Rank.number)
        }
        if let first = word.first, let v = "xyz".firstIndex(of: first) {
            let index = "xyz".distance(from: "xyz".startIndex, to: v)
            let tail = word.dropFirst()
            if tail.isEmpty { return [.letter(index, plus: 0)] }
            if let sign = tail.first, sign == "+" || sign == "-", let n = Int(tail.dropFirst()), (1...8).contains(n) {
                return [.letter(index, plus: sign == "+" ? n : -n)]
            }
        }
        return nil
    }

    private static func suit(_ word: String) -> SuitRef? {
        if let s = suitNames[word] { return .named(s) }
        if word.count == 1, let i = "abc".firstIndex(of: word.first!) { return .letter("abc".distance(from: "abc".startIndex, to: i)) }
        return nil
    }

    /// The tiles a run of words names. `wholeSuits` is for a set to choose from, where a kind
    /// of tile means any of that kind; in a plain list it must be spelt `each wind`.
    private static func terms(_ words: [String], wholeSuits: Bool) throws -> [Term] {
        var out: [Term] = []
        var pending: [Rank] = []
        var each = false
        var i = 0
        func flush(_ w: String) throws {
            guard pending.isEmpty else { throw Problem("The numbers before “\(w)” need a suit after them.") }
        }
        while i < words.count {
            let w = words[i]
            i += 1
            if fillers.contains(w) { continue }
            if w == "each" || w == "every" || w == "all" { each = true; continue }
            if w == "suit" || w == "suits" || w == "tile" || w == "tiles" { continue }
            if let r = ranks(w) { pending += r; continue }
            if let s = suit(w) {
                out.append(.suited(pending.isEmpty ? (1...9).map(Rank.number) : pending, s))
                pending = []
                each = false
                continue
            }
            try flush(w)
            if let n = windNames[w] { out.append(.wind(n)); continue }
            if let d = dragonNames[w] { out.append(.dragon(d)); continue }
            let whole = wholeSuits || each
            switch w {
            case "own":
                if i < words.count, words[i] == "wind" { i += 1 }
                out.append(.ownWind)
            case "wind", "winds":
                guard whole else { throw Problem("In a list of tiles write “each wind” or “E S W N”; “single wind” is one of them.") }
                out.append(.winds)
            case "dragon", "dragons":
                if i + 1 < words.count, words[i] == "of", let s = suit(words[i + 1]) {
                    i += 2
                    out.append(.dragonOf(s))
                } else {
                    guard whole else { throw Problem("In a list of tiles write “each dragon”; “single dragon” is one of them.") }
                    out.append(.dragons)
                }
            case "honour", "honours", "honor", "honors":
                guard whole else { throw Problem("In a list of tiles write “each honour”.") }
                out.append(.honours)
            case "terminal", "terminals":
                guard whole else { throw Problem("In a list of tiles write “each terminal”.") }
                out.append(.terminals)
            case "number", "numbers", "suited":
                guard wholeSuits else { throw Problem("“number” is any tile of the suits: use it after “pair”, “pung” or “single”.") }
                out.append(.numbers)
            case "any", "anything":
                guard wholeSuits else { throw Problem("“any” is any tile at all: use it after “pair”, “pung” or “single”.") }
                out.append(.any)
            case "flower", "flowers":
                out.append(.flowers)
            default:
                throw Problem("“\(w)” is not a tile or a kind of tile.")
            }
            each = false
        }
        guard pending.isEmpty else { throw Problem("The numbers at the end need a suit after them.") }
        return out
    }

    private mutating func readLimits(_ text: String) throws {
        let words = HandPattern.words(text.replacingOccurrences(of: ",", with: " ")).filter { !HandPattern.fillers.contains($0) && $0 != "where" }
        var i = 0
        while i < words.count {
            let w = words[i]
            i += 1
            if w.count == 1, let v = "xyz".firstIndex(of: w.first!) {
                var allowed: [Int] = []
                while i < words.count, let r = HandPattern.ranks(words[i]), r.allSatisfy({ if case .number = $0 { true } else { false } }) {
                    for case .number(let n) in r { allowed.append(n) }
                    i += 1
                }
                guard !allowed.isEmpty else { throw Problem("After “\(w)” give the numbers it may be: “\(w) 2-8”.") }
                numberLimits["xyz".distance(from: "xyz".startIndex, to: v)] = allowed
            } else if w == "number" || w == "numbers" || HandPattern.suit(w) != nil,
                      i < words.count, let first = HandPattern.ranks(words[i]), first.allSatisfy({ if case .number = $0 { true } else { false } }) {
                // A suit and then numbers: the only tiles of that suit the hand may hold.
                var allowed: [Int] = []
                while i < words.count, let r = HandPattern.ranks(words[i]), r.allSatisfy({ if case .number = $0 { true } else { false } }) {
                    for case .number(let n) in r where !allowed.contains(n) { allowed.append(n) }
                    i += 1
                }
                tileLimits.append(TileLimit(suit: HandPattern.suit(w), numbers: allowed.sorted()))
            } else if case .letter(let v)? = HandPattern.suit(w) {
                var allowed: [Int] = []
                while i < words.count, case .named(let s)? = HandPattern.suit(words[i]) {
                    allowed.append(s)
                    i += 1
                }
                guard !allowed.isEmpty else { throw Problem("After “\(w.uppercased())” name the suits it may be, or the numbers of it the hand may hold.") }
                suitLimits[v] = allowed
            } else {
                throw Problem("After the semicolon, “\(w)” is not a number letter or a suit letter.")
            }
        }
    }

    // MARK: Writing the text

    private static let suitWords = ["characters", "dots", "bamboo"]
    private static let windLetters = ["E", "S", "W", "N"]
    private static let dragonWords = ["red", "green", "white"]

    private static func write(_ s: SuitRef) -> String {
        switch s {
        case .named(let n): suitWords[n]
        case .letter(let n): ["A", "B", "C"][n]
        }
    }

    private static func write(_ ranks: [Rank]) -> String {
        let plain = ranks.compactMap { r -> Int? in if case .number(let n) = r { n } else { nil } }
        if plain.count == ranks.count {
            if plain.count >= 3, plain == Array(plain[0]...(plain[0] + plain.count - 1)) { return "\(plain[0])-\(plain[plain.count - 1])" }
            return plain.map(String.init).joined(separator: " ")
        }
        return ranks.map { r in
            switch r {
            case .number(let n): "\(n)"
            case .letter(let v, let plus): ["x", "y", "z"][v] + (plus == 0 ? "" : plus > 0 ? "+\(plus)" : "\(plus)")
            }
        }.joined(separator: " ")
    }

    private static func write(_ terms: [Term], listed: Bool) -> String {
        terms.map { t in
            switch t {
            case .suited(let r, let s):
                r == (1...9).map(Rank.number) && !listed ? write(s) : "\(write(r)) \(write(s))"
            case .wind(let n): windLetters[n]
            case .dragon(let n): dragonWords[n]
            case .winds: listed ? "each wind" : "wind"
            case .dragons: listed ? "each dragon" : "dragon"
            case .honours: listed ? "each honour" : "honour"
            case .terminals: listed ? "each terminal" : "terminal"
            case .numbers: "number"
            case .any: "any"
            case .flowers: "flower"
            case .ownWind: "own"
            case .dragonOf(let s): "dragon of \(write(s))"
            }
        }.joined(separator: " ")
    }

    /// The pattern as text, in one fixed spelling: reading it back gives the same pattern.
    public var text: String {
        var out = items.map { item -> String in
            func n(_ count: Int) -> String { count > 1 ? "\(count) " : "" }
            switch item {
            case .tiles(let terms): return HandPattern.write(terms, listed: true)
            case .choice(let count, let different, let kind, let of):
                return n(count) + (different ? "different " : "") + (count > 1 ? kind.plural : kind.word) + " " + HandPattern.write(of, listed: false)
            case .chow(let count, let ranks, let suits):
                let r = ranks.isEmpty ? "" : " " + HandPattern.write(ranks).replacingOccurrences(of: " ", with: "")
                let s = suits.isEmpty ? " any" : " " + suits.map(HandPattern.write).joined(separator: " ")
                return n(count) + (count > 1 ? "chows" : "chow") + r + s
            case .run(let length, let suits):
                return "run \(length)" + (suits.isEmpty ? " any" : " " + suits.map(HandPattern.write).joined(separator: " "))
            case .mixedChow(let count): return n(count) + (count > 1 ? "mixed chows" : "mixed chow")
            case .knittedPair(let count, let suits):
                return n(count) + (count > 1 ? "knitted pairs" : "knitted pair") + (suits.isEmpty ? "" : " " + suits.map(HandPattern.write).joined(separator: " "))
            case .knittedTriple(let count): return n(count) + (count > 1 ? "knitted triples" : "knitted triple")
            case .mixedRun(let ranks): return "mixed run " + HandPattern.write(ranks.map(Rank.number))
            }
        }.joined(separator: ", ")
        var limits: [String] = []
        for v in numberLimits.keys.sorted() {
            limits.append(["x", "y", "z"][v] + " " + HandPattern.write((numberLimits[v] ?? []).map(Rank.number)))
        }
        for v in suitLimits.keys.sorted() {
            limits.append(["A", "B", "C"][v] + " " + (suitLimits[v] ?? []).map { HandPattern.suitWords[$0] }.joined(separator: " "))
        }
        for limit in tileLimits {
            limits.append((limit.suit.map(HandPattern.write) ?? "numbers") + " " + HandPattern.write(limit.numbers.map(Rank.number)))
        }
        if !limits.isEmpty { out += "; " + limits.joined(separator: ", ") }
        return out
    }

    // MARK: For an editor

    /// Whether what was typed where numbers go means every number: nothing at all, or a word
    /// for it such as `all` or `any`.
    public static func meansEveryNumber(_ text: String) -> Bool {
        words(text.replacingOccurrences(of: ",", with: " ")).allSatisfy { ["all", "any", "every", "number", "numbers"].contains($0.lowercased()) }
    }

    /// The numbers a few typed words stand for (`1-9`, `2 4 6`, `odd`, `x x+1`), or nil if any
    /// of them is not a number. Nothing typed, or `all`, is every number, 1 to 9.
    public static func ranks(from text: String) -> [Rank]? {
        let all = words(text.replacingOccurrences(of: ",", with: " "))
        guard !meansEveryNumber(text) else { return (1...9).map(Rank.number) }
        var out: [Rank] = []
        for w in all {
            guard let some = ranks(w) else { return nil }
            out += some
        }
        return out
    }

    /// A set of tiles as it is written in a pattern: `1-9 A`, `wind`, `E S W N`.
    public static func text(of terms: [Term], listed: Bool) -> String { write(terms, listed: listed) }

    /// Numbers as they are written in a pattern.
    public static func text(of ranks: [Rank]) -> String { write(ranks) }

    // MARK: What it uses

    private func each(_ body: (Term) -> Void) {
        for item in items {
            switch item {
            case .tiles(let t), .choice(_, _, _, let t): t.forEach(body)
            case .chow(_, let ranks, let suits):
                for s in suits { body(.suited(ranks, s)) }
                if suits.isEmpty { body(.suited(ranks, .named(0))) }
            case .run(_, let suits), .knittedPair(_, let suits): suits.forEach { body(.suited([], $0)) }
            case .mixedChow, .knittedTriple, .mixedRun: break
            }
        }
    }

    /// Whether the hand depends on whose it is (the player's own wind).
    public var usesOwnWind: Bool {
        var found = false
        each { if case .ownWind = $0 { found = true } }
        return found
    }

    public var usesFlowers: Bool {
        var found = false
        each { if case .flowers = $0 { found = true } }
        return found
    }

    private var suitLetters: [Int] {
        var seen = Set<Int>()
        each { term in
            switch term {
            case .suited(_, .letter(let v)), .dragonOf(.letter(let v)): seen.insert(v)
            default: break
            }
        }
        return seen.sorted()
    }

    /// The suit letters (0, 1, 2 for A, B, C) and the number letters (for x, y, z) the hand
    /// uses, for offering what each may be kept to.
    public var lettersUsed: (suits: [Int], numbers: [Int]) { (suitLetters, numberLetters) }

    private var numberLetters: [Int] {
        var seen = Set<Int>()
        each { term in
            if case .suited(let ranks, _) = term {
                for case .letter(let v, _) in ranks { seen.insert(v) }
            }
        }
        return seen.sorted()
    }

    // MARK: Turning it into readings

    /// One part of a reading with its suits and numbers settled: the tile groups that would
    /// fill it. Face indices are the usual 0 to 33, and 34 for any flower.
    struct Piece: Hashable {
        enum Kind: Hashable { case loose, pung, chow }
        var kind: Kind
        var options: [[Int]]
        var group = 0
        var repeats = false
        var word = ""
        var ordered = false
    }

    /// One way of settling the letters: the parts, and the numbers of a run across the suits.
    struct Reading: Hashable {
        var pieces: [Piece]
        var run: [Int] = []
        var size: Int { pieces.reduce(run.count) { $0 + ($1.options.first?.count ?? 0) } }
    }

    static let flowerFace = 34
    private static let suitOrders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]

    /// Every reading of the pattern for a player sitting at `seat`. Throws if the pattern
    /// cannot be made at all, or would take too many readings to be searched.
    func readings(seat: Wind = .east, most: Int = 3000) throws -> [Reading] {
        let suitVars = suitLetters, numberVars = numberLetters
        var out: [Reading] = []
        var seen = Set<[Piece]>()

        func assignSuits(_ k: Int, _ chosen: [Int: Int], _ body: ([Int: Int]) throws -> Void) throws {
            if k == suitVars.count { try body(chosen); return }
            let v = suitVars[k]
            for s in suitLimits[v] ?? [0, 1, 2] where !chosen.values.contains(s) {
                var next = chosen
                next[v] = s
                try assignSuits(k + 1, next, body)
            }
        }
        func assignNumbers(_ k: Int, _ chosen: [Int: Int], _ body: ([Int: Int]) throws -> Void) throws {
            if k == numberVars.count { try body(chosen); return }
            let v = numberVars[k]
            for n in numberLimits[v] ?? Array(1...9) where !chosen.values.contains(n) {
                var next = chosen
                next[v] = n
                try assignNumbers(k + 1, next, body)
            }
        }

        try assignSuits(0, [:]) { suits in
            try assignNumbers(0, [:]) { numbers in
                guard let reading = try settle(suits: suits, numbers: numbers, seat: seat) else { return }
                // The same parts in another order are the same reading.
                let key = reading.pieces.sorted { HandPattern.before($0, $1) } + [Piece(kind: .loose, options: [reading.run])]
                guard seen.insert(key).inserted else { return }
                out.append(reading)
                if out.count > most { throw Problem("This hand has too many readings to play: name the suits or the numbers more closely.") }
            }
        }
        guard !out.isEmpty else { throw Problem("No tiles can make this hand: a number runs past 1 or 9, or the suits run out.") }
        let sizes = Set(out.map(\.size))
        guard sizes.count == 1 else { throw Problem("The readings of this hand do not all have the same number of tiles.") }
        return out
    }

    private static func before(_ a: Piece, _ b: Piece) -> Bool {
        if a.options.count != b.options.count { return a.options.count < b.options.count }
        if a.options != b.options { return a.options.lexicographicallyPrecedes(b.options) { $0.lexicographicallyPrecedes($1) } }
        return a.word < b.word
    }

    private func settle(suits: [Int: Int], numbers: [Int: Int], seat: Wind) throws -> Reading? {
        func suit(_ s: SuitRef) -> Int {
            switch s {
            case .named(let n): n
            case .letter(let v): suits[v] ?? 0
            }
        }
        func rank(_ r: Rank) -> Int? {
            switch r {
            case .number(let n): return n
            case .letter(let v, let plus):
                let n = (numbers[v] ?? 0) + plus
                return (1...9).contains(n) ? n : nil
            }
        }
        /// The tiles of a term, or nil if a number runs off the end of a suit.
        func tiles(_ term: Term) -> [Int]? {
            switch term {
            case .suited(let ranks, let s):
                var out: [Int] = []
                for r in ranks {
                    guard let n = rank(r) else { return nil }
                    out.append(suit(s) * 9 + n - 1)
                }
                return out
            case .wind(let n): return [27 + n]
            case .dragon(let n): return [31 + n]
            case .winds: return Array(27...30)
            case .dragons: return Array(31...33)
            case .honours: return Array(27...33)
            case .terminals: return [0, 8, 9, 17, 18, 26]
            case .numbers: return Array(0..<27)
            case .any: return Array(0..<34)
            case .flowers: return [HandPattern.flowerFace]
            case .ownWind: return [27 + seat.rawValue]
            case .dragonOf(let s): return [[31, 33, 32][suit(s)]]
            }
        }

        var pieces: [Piece] = []
        var mixedRuns: [[Int]] = []
        var group = 0
        for item in items {
            switch item {
            case .tiles(let terms):
                var all: [Int] = []
                for t in terms {
                    guard let some = tiles(t) else { return nil }
                    all += some
                }
                let sorted = all.sorted()
                let inARow = sorted.count >= 4 && sorted[sorted.count - 1] < 27 && sorted[0] / 9 == sorted[sorted.count - 1] / 9
                    && sorted == Array(sorted[0]...(sorted[0] + sorted.count - 1))
                pieces.append(Piece(kind: .loose, options: [sorted], word: inARow ? "run" : ""))
            case .choice(let count, let different, let kind, let terms):
                var set: [Int] = []
                for t in terms {
                    guard let some = tiles(t) else { return nil }
                    for x in some where !set.contains(x) { set.append(x) }
                }
                set.sort()
                guard !set.isEmpty else { return nil }
                if kind == .single, different, count > 1 {
                    // So many different tiles of a set, as one part.
                    guard set.count >= count else { return nil }
                    let picks = HandPattern.choose(set, count)
                    if picks.count <= 400 {
                        pieces.append(Piece(kind: .loose, options: picks, word: "\(count) different"))
                        continue
                    }
                }
                let n = kind.rawValue
                let options = set.map { [Int](repeating: $0, count: n) }
                let word = kind == .single ? "one" : kind == .kong ? "four" : kind.word
                if count > 1 { group += 1 }
                let piece = Piece(kind: kind == .pung ? .pung : .loose, options: options, group: count > 1 ? group : 0,
                                  repeats: count > 1 && !different && kind != .pung, word: word)
                pieces += [Piece](repeating: piece, count: count)
            case .chow(let count, let ranks, let named):
                let where_ = named.isEmpty ? [0, 1, 2] : named.map(suit)
                var options: [[Int]] = []
                if ranks.isEmpty {
                    for s in where_ { for n in 1...7 { options.append([s * 9 + n - 1, s * 9 + n, s * 9 + n + 1]) } }
                } else {
                    var three: [Int] = []
                    for r in ranks {
                        guard let n = rank(r) else { return nil }
                        three.append(n)
                    }
                    three.sort()
                    guard three[1] == three[0] + 1, three[2] == three[0] + 2 else { throw Problem("A chow is three numbers in a row.") }
                    for s in where_ { options.append(three.map { s * 9 + $0 - 1 }) }
                }
                if count > 1 { group += 1 }
                pieces += [Piece](repeating: Piece(kind: .chow, options: options, group: count > 1 ? group : 0, repeats: true, word: "chow"), count: count)
            case .run(let length, let named):
                let where_ = named.isEmpty ? [0, 1, 2] : named.map(suit)
                var options: [[Int]] = []
                for s in where_ { for n in 1...(10 - length) { options.append((0..<length).map { s * 9 + n - 1 + $0 }) } }
                pieces.append(Piece(kind: .loose, options: options, word: "run"))
            case .mixedChow(let count):
                let options = (1...7).flatMap { n in HandPattern.suitOrders.map { [$0[0] * 9 + n - 1, $0[1] * 9 + n, $0[2] * 9 + n + 1] } }
                if count > 1 { group += 1 }
                pieces += [Piece](repeating: Piece(kind: .loose, options: options, group: count > 1 ? group : 0, repeats: true, word: "mixed chow"), count: count)
            case .knittedPair(let count, let named):
                let two: [(Int, Int)] = named.count == 2 ? [(suit(named[0]), suit(named[1]))] : [(0, 1), (0, 2), (1, 2)]
                guard two.allSatisfy({ $0.0 != $0.1 }) else { return nil }
                let options = (1...9).flatMap { n in two.map { [min($0.0, $0.1) * 9 + n - 1, max($0.0, $0.1) * 9 + n - 1] } }
                if count > 1 { group += 1 }
                pieces += [Piece](repeating: Piece(kind: .loose, options: options, group: count > 1 ? group : 0, repeats: true, word: "knitted pair"), count: count)
            case .knittedTriple(let count):
                let options = (1...9).map { [$0 - 1, 9 + $0 - 1, 18 + $0 - 1] }
                if count > 1 { group += 1 }
                pieces += [Piece](repeating: Piece(kind: .loose, options: options, group: count > 1 ? group : 0, repeats: true, word: "knitted triple"), count: count)
            case .mixedRun(let ranks):
                mixedRuns.append(ranks)
            }
        }
        // One long run across the suits is counted by its own search, which is far quicker
        // than listing every way of dealing it out; any others are listed.
        var run: [Int] = []
        if let at = mixedRuns.lastIndex(where: { $0.count >= 7 && Set($0).count == $0.count }) {
            run = mixedRuns.remove(at: at)
        }
        for ranks in mixedRuns {
            var options: [[Int]] = []
            func extend(_ tiles: [Int], _ last: Int) {
                if tiles.count == ranks.count { options.append(tiles); return }
                for s in 0..<3 where s != last { extend(tiles + [s * 9 + ranks[tiles.count] - 1], s) }
            }
            extend([], -1)
            pieces.insert(Piece(kind: .loose, options: options, word: "mixed run", ordered: true), at: 0)
        }
        // Where the hand is kept to some numbers of a suit, a part may only be filled with those.
        if !tileLimits.isEmpty {
            guard run.isEmpty else { throw Problem("A long run across the suits cannot be kept to some numbers of a suit.") }
            var barred = Set<Int>()
            for limit in tileLimits {
                for s in limit.suit.map({ [suit($0)] }) ?? [0, 1, 2] {
                    for n in 1...9 where !limit.numbers.contains(n) { barred.insert(s * 9 + n - 1) }
                }
            }
            for i in pieces.indices {
                pieces[i].options.removeAll { $0.contains(where: barred.contains) }
                if pieces[i].options.isEmpty { return nil }
            }
        }
        return Reading(pieces: pieces, run: run)
    }

    static func choose(_ tiles: [Int], _ k: Int) -> [[Int]] {
        if k == 0 { return [[]] }
        guard tiles.count >= k else { return [] }
        return choose(Array(tiles.dropFirst()), k - 1).map { [tiles[0]] + $0 } + choose(Array(tiles.dropFirst()), k)
    }

    /// How many tiles the hand has.
    public func size() throws -> Int { try readings().first?.size ?? 0 }

    // MARK: In words

    private static func say(_ s: SuitRef, _ names: inout [Int: String]) -> String {
        switch s {
        case .named(let n): return ["Characters", "Dots", "Bamboo"][n]
        case .letter(let v):
            if let name = names[v] { return name }
            let name = ["one suit", "a second suit", "the third suit"][min(names.count, 2)]
            names[v] = ["the first suit", "the second suit", "the third suit"][min(names.count, 2)]
            return name
        }
    }

    private static func say(_ ranks: [Rank], choosing: Bool = false) -> String {
        let plain = ranks.compactMap { r -> Int? in if case .number(let n) = r { n } else { nil } }
        if plain.count == ranks.count {
            if plain == Array(1...9) { return "" }
            if plain.count >= 3, plain == Array(plain[0]...(plain[0] + plain.count - 1)) { return "\(plain[0]) to \(plain[plain.count - 1])" }
            if plain.count == 1 { return "\(plain[0])" }
            return plain.dropLast().map(String.init).joined(separator: ", ") + (choosing ? " or " : " and ") + "\(plain[plain.count - 1])"
        }
        // The same few numbers in a row each time the letter comes up.
        let steps = ranks.compactMap { r -> Int? in if case .letter(_, let plus) = r { plus } else { nil } }
        if steps.count == ranks.count, steps.count > 1, steps == Array(0..<steps.count) {
            return "\(counts[steps.count]) numbers in a row (the same \(counts[steps.count]) wherever they are asked for)"
        }
        return ranks.map { r in
            switch r {
            case .number(let n): "\(n)"
            case .letter(let v, let plus):
                ["one number", "a second number", "a third number"][v] + (plus == 0 ? "" : plus > 0 ? " plus \(plus)" : " less \(-plus)")
            }
        }.joined(separator: ", ")
    }

    private static func say(_ terms: [Term], choosing: Bool, _ names: inout [Int: String]) -> String {
        var parts: [String] = []
        for t in terms {
            switch t {
            case .suited(let r, let s):
                let numbers = say(r, choosing: choosing)
                let lettered: Bool
                if case .letter = s { lettered = true } else { lettered = false }
                let suit = say(s, &names)
                if numbers.isEmpty { parts.append(choosing ? "any tile \(lettered ? "in" : "of") \(suit)" : "1 to 9 \(lettered ? "in" : "of") \(suit)") }
                else { parts.append("\(numbers) \(lettered ? "in" : "of") \(suit)") }
            case .wind(let n): parts.append(["East", "South", "West", "North"][n])
            case .dragon(let n): parts.append(["Red Dragon", "Green Dragon", "White Dragon"][n])
            case .winds: parts.append(choosing ? "any wind" : "each wind")
            case .dragons: parts.append(choosing ? "any dragon" : "each dragon")
            case .honours: parts.append(choosing ? "any wind or dragon" : "each wind and dragon")
            case .terminals: parts.append(choosing ? "any 1 or 9" : "each 1 and 9")
            case .numbers: parts.append("any numbered tile")
            case .any: parts.append("any tile")
            case .flowers: parts.append("a flower")
            case .ownWind: parts.append("your own wind")
            case .dragonOf(let s): parts.append("the dragon that goes with \(say(s, &names))")
            }
        }
        if parts.count <= 1 { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + (choosing ? " or " : " and ") + parts[parts.count - 1]
    }

    private static let counts = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen"]

    /// The pattern in plain words, for the sheet.
    public var words: String {
        var parts = partWords
        var names = suitNames
        for v in numberLimits.keys.sorted() {
            let allowed = (numberLimits[v] ?? []).map(Rank.number)
            parts.append("\(["the number", "the second number", "the third number"][v]) is \(HandPattern.say(allowed).replacingOccurrences(of: " and ", with: " or "))")
        }
        for v in suitLimits.keys.sorted() {
            let allowed = (suitLimits[v] ?? []).map { ["Characters", "Dots", "Bamboo"][$0] }.joined(separator: " or ")
            parts.append("\(names[v] ?? HandPattern.say(.letter(v), &names)) is \(allowed)")
        }
        for limit in tileLimits {
            let which = HandPattern.say(limit.numbers.map(Rank.number)).replacingOccurrences(of: " and ", with: " or ")
            let of: String
            switch limit.suit {
            case .named(let n)?: of = "the only \(["Characters", "Dots", "Bamboo"][n]) in the hand are \(which)"
            case .letter(let v)?: of = "the only tiles of \(names[v] ?? HandPattern.say(.letter(v), &names)) in the hand are \(which)"
            case nil: of = "the only numbers in the hand are \(which)"
            }
            parts.append(of)
        }
        guard var first = parts.first else { return "" }
        first = first.prefix(1).uppercased() + first.dropFirst()
        return ([first] + parts.dropFirst()).joined(separator: "; ") + "."
    }

    /// What each suit letter is called once it has been met: "the first suit".
    private var suitNames: [Int: String] {
        var names: [Int: String] = [:]
        _ = describe(&names)
        return names
    }

    /// Each part in plain words, in order. A suit letter is "one suit" where it is first met
    /// and "the first suit" after that, so the parts read together.
    public var partWords: [String] {
        var names: [Int: String] = [:]
        return describe(&names)
    }

    private func describe(_ names: inout [Int: String]) -> [String] {
        func many(_ count: Int, _ one: String, _ plural: String) -> String {
            count == 1 ? "a \(one)" : "\(HandPattern.counts[min(count, 14)]) \(plural)"
        }
        return items.map { item -> String in
            switch item {
            case .tiles(let terms):
                return HandPattern.say(terms, choosing: false, &names)
            case .choice(let count, let different, let kind, let of):
                let set = HandPattern.say(of, choosing: true, &names)
                let number = HandPattern.counts[min(count, 14)]
                switch kind {
                case .single:
                    return count == 1 ? "one more tile from \(set)" : "\(number)\(different ? " different" : "") single tiles from \(set)"
                case .pung: return (count == 1 ? "a pung or kong" : "\(number) pungs or kongs") + " of \(set)"
                case .kong: return (count == 1 ? "four" : "\(number) fours") + " of \(set)"
                default: return (count == 1 ? "a \(kind.word)" : "\(number)\(different ? " different" : "") \(kind.plural)") + " of \(set)"
                }
            case .chow(let count, let ranks, let suits):
                let r = ranks.isEmpty ? "" : " of " + HandPattern.say(ranks)
                let s = suits.isEmpty ? " in any suit" : " in " + suits.map { HandPattern.say($0, &names) }.joined(separator: " or ")
                return many(count, "chow", "chows") + r + s
            case .run(let length, let suits):
                let s = suits.isEmpty ? "any suit" : suits.map { HandPattern.say($0, &names) }.joined(separator: " or ")
                return "\(HandPattern.counts[length]) numbers in a row in \(s)"
            case .mixedChow(let count): return many(count, "mixed chow", "mixed chows")
            case .knittedPair(let count, let suits):
                let s = suits.count == 2 ? " in " + suits.map { HandPattern.say($0, &names) }.joined(separator: " and ") : ""
                return many(count, "knitted pair", "knitted pairs") + s
            case .knittedTriple(let count): return many(count, "knitted triple", "knitted triples")
            case .mixedRun(let ranks):
                return "the numbers \(ranks.map(String.init).joined(separator: ", ")) mixed between the suits, no two neighbours in the same suit"
            }
        }
    }
}

// MARK: - The American card's notation

extension HandPattern {
    /// A line written the way an American card writes it: groups separated by spaces, each a run
    /// of symbols with a suit letter after it (`FFFF 2468a 222b 888b`). `1` to `9` are
    /// numbers, `0` the White Dragon as a zero, `F` a flower, `N E W S` the winds, and `D` the
    /// dragon that goes with the group's suit. `a b c` are three different suits; `x` after a
    /// group of one symbol is any suit, or any dragon. The word `run` after the line lets the
    /// numbers all slide up or down together.
    public init(card text: String) throws {
        var tokens = text.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\u{00A0}" }).map(String.init)
        var slides = false
        while let last = tokens.last?.lowercased(), ["run", "shift", "slide", "sliding", "any"].contains(last) {
            if last != "any" { slides = true }
            tokens.removeLast()
        }
        guard !tokens.isEmpty else { throw Problem("No tiles are given.") }
        let digits = tokens.flatMap { $0.compactMap(\.wholeNumberValue) }.filter { $0 > 0 }
        let low = digits.min() ?? 1
        func rank(_ n: Int) -> Rank { slides ? .letter(0, plus: n - low) : .number(n) }

        var items: [Item] = []
        for token in tokens {
            var body = Array(token)
            var suit: SuitRef?
            var anySuit = false
            if let last = body.last, let i = "abc".firstIndex(of: Character(last.lowercased())), body.count > 1 {
                suit = .letter("abc".distance(from: "abc".startIndex, to: i))
                body.removeLast()
            } else if let last = body.last, "xyz".contains(Character(last.lowercased())), body.count > 1 {
                anySuit = true
                body.removeLast()
            }
            let symbols = body.map { Character($0.uppercased()) }
            guard !symbols.isEmpty, symbols.allSatisfy({ "123456789FNEWSD0".contains($0) }) else {
                throw Problem("“\(token)” is not a group of a card: use 1 to 9, 0, F, N E W S and D, with a suit letter a, b or c after it.")
            }
            func term(_ ch: Character) throws -> Term {
                switch ch {
                case "F": return .flowers
                case "E": return .wind(0)
                case "S": return .wind(1)
                case "W": return .wind(2)
                case "N": return .wind(3)
                case "0": return .dragon(2)
                case "D":
                    guard let suit else { throw Problem("A dragon in “\(token)” needs a suit letter after the group: it is the dragon that goes with that suit.") }
                    return .dragonOf(suit)
                default:
                    guard let suit else { throw Problem("The numbers in “\(token)” need a suit letter after them: a, b or c.") }
                    return .suited([rank(ch.wholeNumberValue!)], suit)
                }
            }
            if Set(symbols).count == 1, let kind = Kind(rawValue: symbols.count) {
                let ch = symbols[0]
                if anySuit {
                    // Any suit, or any dragon.
                    if ch == "D" {
                        items.append(.choice(count: 1, different: false, kind: kind, of: [.dragons]))
                    } else if let n = ch.wholeNumberValue, n > 0 {
                        items.append(.choice(count: 1, different: false, kind: kind, of: (0..<3).map { .suited([rank(n)], .named($0)) }))
                    } else {
                        throw Problem("“\(token)”: only a number or a dragon can be of any suit.")
                    }
                } else if kind == .single {
                    items.append(.tiles([try term(ch)]))
                } else {
                    items.append(.choice(count: 1, different: false, kind: kind, of: [try term(ch)]))
                }
            } else {
                guard !anySuit else { throw Problem("“\(token)”: a group of different tiles needs one of the suit letters a, b or c.") }
                guard Set(symbols).count > 1 || symbols.count <= 6 else { throw Problem("“\(token)” is more than six of one tile.") }
                // Different symbols in a group are single tiles, one of each as written.
                var terms: [Term] = []
                var pending: [Rank] = []
                for ch in symbols {
                    if let n = ch.wholeNumberValue, n > 0 {
                        pending.append(rank(n))
                    } else {
                        if !pending.isEmpty, let suit { terms.append(.suited(pending, suit)); pending = [] }
                        terms.append(try term(ch))
                    }
                }
                if !pending.isEmpty {
                    guard let suit else { throw Problem("The numbers in “\(token)” need a suit letter after them: a, b or c.") }
                    terms.append(.suited(pending, suit))
                }
                items.append(.tiles(terms))
            }
        }
        self.items = items
    }

    /// Whether text looks like a line of an American card rather than this game's own way of
    /// writing a hand: no commas, and every word a run of card symbols.
    static func looksLikeACard(_ text: String) -> Bool {
        guard !text.contains(",") && !text.contains(";") else { return false }
        var tokens = text.split(separator: " ").map { $0.lowercased() }
        // The word that lets the numbers slide comes last on a card; first, it is this game's
        // own word for a run of single tiles.
        while let last = tokens.last, ["run", "shift", "slide", "sliding"].contains(last) { tokens.removeLast() }
        guard !tokens.isEmpty else { return false }
        var grouped = false
        for t in tokens {
            var symbols = Substring(t)
            if symbols.count > 1, let last = symbols.last, "abcxyz".contains(last) { symbols = symbols.dropLast() }
            guard !symbols.isEmpty, symbols.allSatisfy({ "123456789fnewsd0".contains($0) }) else { return false }
            if t.count > 1 { grouped = true }
        }
        return grouped
    }

    /// The pattern as an American card would print it, where it can be: every part one given
    /// tile, the suits by letter, and the numbers either fixed or all sliding together.
    public var cardNotation: (pattern: String, slides: Bool)? {
        guard numberLimits.isEmpty, suitLimits.isEmpty, tileLimits.isEmpty else { return nil }
        var slides = false, fixed = false
        func symbol(_ r: Rank) -> String? {
            switch r {
            case .number(let n): fixed = true; return "\(n)"
            case .letter(let v, let plus):
                guard v == 0, (0...8).contains(plus) else { return nil }
                slides = true
                return "\(1 + plus)"
            }
        }
        func letter(_ s: SuitRef) -> String? { if case .letter(let v) = s { ["a", "b", "c"][v] } else { nil } }
        /// The symbols of a term and the suit letter they take, if any.
        func write(_ t: Term) -> (symbols: String, suit: String)? {
            switch t {
            case .suited(let ranks, let s):
                guard let l = letter(s) else { return nil }
                var out = ""
                for r in ranks { guard let x = symbol(r) else { return nil }; out += x }
                return (out, l)
            case .wind(let n): return (["E", "S", "W", "N"][n], "")
            case .dragon(2): return ("0", "")
            case .flowers: return ("F", "")
            case .dragonOf(let s): return letter(s).map { ("D", $0) }
            default: return nil
            }
        }
        var groups: [String] = []
        for item in items {
            switch item {
            case .choice(let count, _, let kind, let of):
                guard count == 1 else { return nil }
                if of == [.dragons] { groups.append(String(repeating: "D", count: kind.rawValue) + "x"); continue }
                guard of.count == 1, let w = write(of[0]), w.symbols.count == 1 else { return nil }
                groups.append(String(repeating: w.symbols, count: kind.rawValue) + w.suit)
            case .tiles(let terms):
                var run = "", suit = ""
                for t in terms {
                    guard let w = write(t) else { return nil }
                    if !w.suit.isEmpty, !suit.isEmpty, w.suit != suit { groups.append(run + suit); run = ""; suit = "" }
                    run += w.symbols
                    if !w.suit.isEmpty { suit = w.suit }
                }
                groups.append(run + suit)
            default:
                return nil
            }
        }
        guard !(slides && fixed) else { return nil }
        return (groups.joined(separator: " "), slides)
    }

    /// Every hand of fourteen exact tiles the pattern allows, as an American card counts them:
    /// groups of one tile, where three or more alike may hold jokers. Throws when there are
    /// too many to list.
    func cardVariants(handID: Int, most: Int = 6000) throws -> [CardVariant] {
        var out: [CardVariant] = []
        var seen = Set<[CardGroup]>()
        for reading in try readings() {
            var mixed: [[Int]] = [[]]
            for r in reading.run {
                mixed = mixed.flatMap { sofar in (0..<3).filter { s in sofar.last.map { $0 / 9 != s } ?? true }.map { sofar + [$0 * 9 + r - 1] } }
            }
            func groups(_ tiles: [Int]) -> [CardGroup] {
                Set(tiles).count == 1 ? [CardGroup(face: tiles[0], count: tiles.count)] : tiles.map { CardGroup(face: $0, count: 1) }
            }
            var chosen: [CardGroup] = []
            func go(_ i: Int, _ last: Int) throws {
                if i == reading.pieces.count {
                    for run in mixed {
                        let all = chosen + run.map { CardGroup(face: $0, count: 1) }
                        let key = all.sorted { ($0.face, $0.count) < ($1.face, $1.count) }
                        if seen.insert(key).inserted {
                            out.append(CardVariant(handID: handID, groups: all))
                            if out.count > most { throw Problem("This hand can be made in too many ways for the American game: name its suits and numbers more closely.") }
                        }
                    }
                    return
                }
                let p = reading.pieces[i]
                let grouped = i > 0 && p.group != 0 && reading.pieces[i - 1].group == p.group
                let start = grouped ? (p.repeats ? last : last + 1) : 0
                guard start < p.options.count else { return }
                for j in start..<p.options.count {
                    let g = groups(p.options[j])
                    chosen += g
                    try go(i + 1, j)
                    chosen.removeLast(g.count)
                }
            }
            try go(0, -1)
        }
        return out
    }
}
