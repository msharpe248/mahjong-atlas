import Foundation

/// One hand of a hand list: its name, its tiles as one or more patterns (any one of which makes
/// the hand), how it may be played, and what it is worth under each set of rules it is for.
public struct SetHand: Codable, Hashable, Sendable, Identifiable {
    /// What may be taken from the discards on the way to the hand.
    public enum Play: String, Codable, Sendable, CaseIterable {
        case concealed, pungs, open

        public var title: String {
            switch self {
            case .concealed: "Concealed"
            case .pungs: "Pungs may be claimed"
            case .open: "Any set may be claimed"
            }
        }
    }

    public var id = UUID()
    public var name: String
    public var tiles: [String]
    public var play: Play = .concealed
    /// The last tile must be the player's own draw.
    public var fromTheWall = false
    /// What the hand is worth, by rule set (`RuleSet.rawValue`). A hand is in a game only if
    /// it has an entry for that game's rules.
    public var scores: [String: HandValue] = [:]
    /// Anything the set's maker wants said about the hand.
    public var note = ""
    /// Set only for a hand that is switched off, so that lists saved before there was a
    /// switch still load, and one with every hand on is the same as it ever was.
    private var off: Bool?

    /// Whether the hand is played when its list is. One switched off stays in the list, as
    /// it was, to be switched on again.
    public var isOn: Bool {
        get { off != true }
        set { off = newValue ? nil : true }
    }

    public init(name: String, tiles: [String], play: Play = .concealed, fromTheWall: Bool = false,
                scores: [String: HandValue] = [:], note: String = "") {
        self.name = name
        self.tiles = tiles
        self.play = play
        self.fromTheWall = fromTheWall
        self.scores = scores
        self.note = note
    }

    public func value(for rules: RuleSet) -> HandValue? { scores[rules.rawValue] }

    /// The patterns read, or what is wrong with the first that cannot be.
    public func patterns() throws -> [HandPattern] {
        guard !tiles.isEmpty else { throw HandPattern.Problem("This hand has no tiles yet.") }
        return try tiles.map { try HandPattern($0) }
    }

    /// How many tiles the hand has, or what is wrong with it.
    public func size() throws -> Int {
        let sizes = try Set(patterns().map { try $0.size() })
        guard sizes.count == 1, let n = sizes.first else { throw HandPattern.Problem("The ways of making this hand do not all have the same number of tiles.") }
        return n
    }

    /// What is wrong with the hand as it stands, in a sentence, or nil if it can be played.
    public var problem: String? {
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return "The hand needs a name." }
        do {
            let n = try size()
            if n != 14 && n != 17 { return "This is \(n) tiles. A hand is 14 tiles, or 17 in the games played with sixteen." }
        } catch let p as HandPattern.Problem {
            return p.message
        } catch {
            return "The tiles cannot be read."
        }
        return cannotBeMade
    }

    /// Why no hand of tiles can make this hand, where that is so: there are four of each
    /// tile, and a hand can ask for more than that, more even than jokers could make up.
    /// Nil if some hand makes it, or if that could not be settled.
    public var cannotBeMade: String? { shortfall(jokers: false).map { "No hand of tiles can make this. " + $0 } }

    /// Why this hand can be made only with jokers standing in, which is the American game
    /// alone: without them it asks for more of some tile than there is. Nil if it needs none.
    public var needsJokers: String? {
        shortfall(jokers: true).map { "Without jokers no hand of tiles can make this, so it is for the American game only. " + $0 }
    }

    /// What the first way that cannot be made from the tiles alone is short of. With
    /// `jokers`, only where jokers would make it up; without, only where they would not.
    private func shortfall(jokers: Bool) -> String? {
        guard let patterns = try? patterns() else { return nil }
        for (way, pattern) in patterns.enumerated() {
            guard let why = pattern.shortfall, pattern.jokersMakeItUp == jokers else { continue }
            return patterns.count > 1 ? "Way \(way + 1): \(why)" : why
        }
        return nil
    }

    /// A hand of tiles that makes this hand, for showing what it looks like: one of the many
    /// there may be, a different one for each `seed`. The tiles come part by part.
    public func example(seed: UInt64 = 0, seat: Wind = .east) -> [[TileFace]]? {
        guard let patterns = try? patterns(), !patterns.isEmpty else { return nil }
        let pattern = patterns[Int(seed % UInt64(patterns.count))]
        var rng = SeededRNG(seed: seed &* 7919 &+ 11)
        // A hand of fourteen ordinary tiles, each suit on its own, then the winds, then the dragons.
        // One picked at random; or, where chance does not find one in a few tries (a hand with
        // little room in it), the first one a search of every choice comes to.
        if !pattern.usesFlowers, let size = try? pattern.size(),
           let hand = try? AustralianHand(SetHand(name: name, tiles: [pattern.text]), value: nil, set: "", id: AustralianHand.firstAddedID, size: size),
           let counts = AustralianScorer.sample(hand, seat: seat, using: &rng) ?? pattern.someHand(seat: seat) {
            return [0..<9, 9..<18, 18..<27, 27..<31, 31..<34].map { range in
                range.flatMap { t in [TileFace](repeating: TileFace(index: t), count: counts[t]) }
            }.filter { !$0.isEmpty }
        }
        // A hand with flowers in it, or one that asks for more of a tile than the four there
        // are, is laid out group by group as an American card would count it, with jokers
        // for the tiles past the fourth.
        guard let all = try? pattern.cardVariants(handID: 0, most: 6000).filter(\.canBeHeld), !all.isEmpty else { return nil }
        let pick = all[Int(rng.next() % UInt64(all.count))]
        var flower = 0
        var used = [Int: Int]()
        var out: [[TileFace]] = []
        var lastWasSingle = false
        for g in pick.groups {
            let tiles: [TileFace] = (0..<g.count).map { _ in
                if g.face == HandPattern.flowerFace {
                    flower += 1
                    return TileFace(index: TileFace.flowerIndex + (flower - 1) % 8)
                }
                used[g.face, default: 0] += 1
                return used[g.face]! > 4 ? TileFace.joker : TileFace(index: g.face)
            }
            // Single tiles that follow one another stand together, as a card prints them: 2027.
            let single = g.count == 1 && g.face != HandPattern.flowerFace
            if single && lastWasSingle { out[out.count - 1] += tiles } else { out.append(tiles) }
            lastWasSingle = single
        }
        return out
    }

    /// The hand in plain words.
    public var words: String {
        let said = tiles.compactMap { try? HandPattern($0).words }
        return said.joined(separator: " Or: ")
    }
}

/// A named list of hands that can be added to a game.
public struct HandSet: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var about: String
    public var hands: [SetHand]
    /// What the list suggests a hand should be worth before it may go out, for each set of
    /// rules that takes such a minimum, by the rules' name. A suggestion only: New Game marks
    /// it among its choices and the player decides. Optional so that lists saved before this
    /// still load.
    public var minimums: [String: Int]?

    public init(id: String = UUID().uuidString, name: String, about: String = "", hands: [SetHand] = [], minimums: [String: Int]? = nil) {
        self.id = id
        self.name = name
        self.about = about
        self.hands = hands
        self.minimums = minimums?.isEmpty == false ? minimums : nil
    }

    /// The most a suggested minimum may be.
    public static let largestMinimum = 100_000

    /// The minimum the list suggests under these rules, if it suggests one.
    public func minimum(for rules: RuleSet) -> Int? {
        guard rules.takesTableMinimum, let n = minimums?[rules.rawValue], n > 0 else { return nil }
        return n
    }

    public mutating func setMinimum(_ amount: Int?, for rules: RuleSet) {
        var all = minimums ?? [:]
        if let amount, amount > 0, rules.takesTableMinimum { all[rules.rawValue] = min(amount, HandSet.largestMinimum) } else { all[rules.rawValue] = nil }
        minimums = all.isEmpty ? nil : all
    }

    /// The rule sets some hand of the set has a score for, whether it is switched on or not.
    public var rules: [RuleSet] {
        RuleSet.allCases.filter { r in hands.contains { $0.scores[r.rawValue] != nil } }
    }

    /// How many of the hands are played under these rules: the ones for them that are on.
    public func count(for rules: RuleSet) -> Int { hands.filter { $0.isOn && $0.scores[rules.rawValue] != nil }.count }

    /// How many of the hands are for these rules, the ones switched off among them.
    public func whole(for rules: RuleSet) -> Int { hands.filter { $0.scores[rules.rawValue] != nil }.count }

    /// How many of the hands are switched on.
    public var countOn: Int { hands.filter(\.isOn).count }

    /// Switches every hand on, or every hand off.
    public mutating func switchAll(on: Bool) {
        for i in hands.indices { hands[i].isOn = on }
    }

    /// Puts a copy of a hand straight after it, under a name of its own, and says which hand
    /// the copy is. Many hands of a list are one hand with a part changed, and this is the
    /// quick way to make the next.
    @discardableResult
    public mutating func duplicate(_ id: UUID) -> UUID? {
        guard let at = hands.firstIndex(where: { $0.id == id }), hands.count < HandSet.mostHands else { return nil }
        var copy = hands[at]
        copy.id = UUID()
        let base = copy.name.isEmpty ? "Hand" : copy.name
        var name = "\(base) copy"
        var n = 2
        while hands.contains(where: { $0.name == name }) {
            name = "\(base) copy \(n)"
            n += 1
        }
        copy.name = name
        // Made to be changed and played, whatever the hand it came from.
        copy.isOn = true
        hands.insert(copy, at: at + 1)
        return copy.id
    }

    // MARK: As text

    static let heading = "Mahjong Atlas hand list"
    /// The most text a pasted set may be, and the most hands in one.
    static let longest = 400_000
    static let mostHands = 400

    /// The set as text that can be copied, sent and pasted back in.
    public var text: String {
        var out = [HandSet.heading, "Name: \(HandSet.oneLine(name))"]
        if !about.isEmpty { out.append("About: \(HandSet.oneLine(about))") }
        for rules in RuleSet.allCases {
            if let least = minimum(for: rules) { out.append("Minimum \(rules.rawValue.lowercased()): \(least)") }
        }
        for hand in hands {
            out.append("")
            out.append("Hand: \(HandSet.oneLine(hand.name))")
            for t in hand.tiles { out.append("Tiles: \(HandSet.oneLine(t))") }
            var play = hand.play.rawValue
            if hand.fromTheWall { play += ", from the wall" }
            out.append("Play: \(play)")
            for rules in RuleSet.allCases {
                guard let v = hand.scores[rules.rawValue] else { continue }
                // In the Australian game a worth of nothing is a hand with no value of its own.
                var line = "Score \(rules.rawValue.lowercased()): \(rules == .australian && v.value == 0 ? "plain" : "\(v.value)")"
                if let f = v.fishing { line += ", fishing \(f)" }
                if let e = v.exposed { line += ", exposed \(e)" }
                if let ef = v.exposedFishing { line += ", exposed fishing \(ef)" }
                out.append(line)
            }
            if !hand.note.isEmpty { out.append("Note: \(HandSet.oneLine(hand.note))") }
            if !hand.isOn { out.append("Switch: off") }
        }
        return out.joined(separator: "\n") + "\n"
    }

    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    public struct TextProblem: Error, Sendable, Equatable, CustomStringConvertible {
        public var line: Int
        public var message: String
        public var description: String { line > 0 ? "Line \(line): \(message)" : message }
    }

    /// Reads a set from text. Anything pasted in is taken as it comes: lines may be in any
    /// case, blank lines and lines starting with `#` are skipped, and a problem is reported
    /// with the line it is on.
    public init(text: String) throws {
        guard text.utf8.count <= HandSet.longest else { throw TextProblem(line: 0, message: "This is too long to be a hand list.") }
        var name = ""
        var about = ""
        var minimums: [String: Int] = [:]
        var hands: [SetHand] = []
        var current: SetHand?
        var startedAt = 0
        var sawHeading = false

        func close(_ at: Int) throws {
            guard let hand = current else { return }
            if let problem = hand.problem { throw TextProblem(line: startedAt, message: "\(hand.name.isEmpty ? "This hand" : hand.name): \(problem)") }
            hands.append(hand)
            guard hands.count <= HandSet.mostHands else { throw TextProblem(line: at, message: "A list holds at most \(HandSet.mostHands) hands.") }
        }

        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
        for (index, raw) in lines.enumerated() {
            let number = index + 1
            let line = raw.replacingOccurrences(of: "\u{00A0}", with: " ").trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            // The first line, however it is worded after the game's name.
            if line.lowercased().hasPrefix("mahjong atlas hand") && !line.contains(":") { sawHeading = true; continue }
            guard let colon = line.firstIndex(of: ":") else {
                throw TextProblem(line: number, message: "Each line starts with a word and a colon, such as “Hand:” or “Tiles:”.")
            }
            let key = line[..<colon].lowercased().split(separator: " ").map(String.init)
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            guard let word = key.first else { throw TextProblem(line: number, message: "A word is missing before the colon.") }
            guard value.count <= 600 else { throw TextProblem(line: number, message: "This line is too long.") }
            switch word {
            case "name", "set", "list":
                name = String(value.prefix(80))
            case "about":
                about = String(value.prefix(600))
            case "minimum":
                // What the list suggests a hand be worth to go out, under one set of rules.
                let takers = RuleSet.allCases.filter(\.takesTableMinimum)
                guard key.count == 2, let rules = takers.first(where: { $0.rawValue.lowercased() == key[1] }) else {
                    let names = takers.map { $0.rawValue.lowercased() }.joined(separator: ", ")
                    throw TextProblem(line: number, message: "After “Minimum” name the rules it is for: \(names).")
                }
                let digits = value.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: " ", with: "")
                guard let amount = Int(digits), amount > 0, amount <= HandSet.largestMinimum else {
                    throw TextProblem(line: number, message: "A minimum is a number: what a hand must be worth to go out.")
                }
                minimums[rules.rawValue] = amount
            case "hand":
                try close(number)
                guard !value.isEmpty else { throw TextProblem(line: number, message: "The hand needs a name.") }
                current = SetHand(name: String(value.prefix(80)), tiles: [])
                startedAt = number
            case "tiles", "or":
                guard current != nil else { throw TextProblem(line: number, message: "“Tiles:” comes after a “Hand:” line.") }
                do {
                    _ = try HandPattern(value).readings()
                } catch let p as HandPattern.Problem {
                    throw TextProblem(line: number, message: p.message)
                }
                guard current!.tiles.count < 12 else { throw TextProblem(line: number, message: "A hand has at most twelve ways of being made.") }
                current!.tiles.append(value)
            case "play":
                guard current != nil else { throw TextProblem(line: number, message: "“Play:” comes after a “Hand:” line.") }
                let words = value.lowercased().replacingOccurrences(of: ",", with: " ").split(separator: " ").map(String.init)
                guard let first = words.first, let play = SetHand.Play(rawValue: first == "exposed" ? "open" : first) else {
                    throw TextProblem(line: number, message: "“Play:” is concealed, pungs or open.")
                }
                current!.play = play
                current!.fromTheWall = words.contains("wall")
            case "score":
                guard current != nil else { throw TextProblem(line: number, message: "“Score” comes after a “Hand:” line.") }
                guard key.count == 2, let rules = RuleSet.allCases.first(where: { $0.rawValue.lowercased() == key[1] }) else {
                    let names = RuleSet.allCases.map { $0.rawValue.lowercased() }.joined(separator: ", ")
                    throw TextProblem(line: number, message: "After “Score” name the rules it is for: \(names).")
                }
                guard let v = HandSet.value(value) else {
                    throw TextProblem(line: number, message: "A score is a number, with “fishing” and “exposed” amounts after it if there are any.")
                }
                current!.scores[rules.rawValue] = v
            case "note":
                guard current != nil else { throw TextProblem(line: number, message: "“Note:” comes after a “Hand:” line.") }
                current!.note = String(value.prefix(400))
            case "switch":
                guard current != nil else { throw TextProblem(line: number, message: "“Switch:” comes after a “Hand:” line.") }
                switch value.lowercased() {
                case "on": current!.isOn = true
                case "off": current!.isOn = false
                default: throw TextProblem(line: number, message: "“Switch:” is on or off.")
                }
            default:
                throw TextProblem(line: number, message: "“\(word)” is not a line this knows. The lines are Name, About, Minimum, Hand, Tiles, Play, Score, Note and Switch.")
            }
        }
        try close(lines.count)
        guard sawHeading || !hands.isEmpty else { throw TextProblem(line: 0, message: "This is not a hand list: it should start with “\(HandSet.heading)”.") }
        guard !hands.isEmpty else { throw TextProblem(line: 0, message: "The list has no hands in it.") }
        self.id = UUID().uuidString
        self.name = name.isEmpty ? "Pasted hands" : name
        self.about = about
        self.hands = hands
        self.minimums = minimums.isEmpty ? nil : minimums
    }

    /// `1000`, `1000 / 400`, `1000, fishing 400, exposed 500, exposed fishing 200`.
    static func value(_ text: String) -> HandValue? {
        var v = HandValue(value: -1)
        var exposed = false, fishing = false
        // A comma between digits is part of the number: 1,000.
        let joined = text.lowercased().replacingOccurrences(of: #"(\d),(\d{3})(?!\d)"#, with: "$1$2", options: .regularExpression)
        let spaced = joined.replacingOccurrences(of: "/", with: " / ").replacingOccurrences(of: ",", with: " , ")
            .replacingOccurrences(of: ";", with: " , ")
        for w in spaced.split(separator: " ").map(String.init) {
            switch w {
            case ",": exposed = false; fishing = false
            case "exposed", "open": exposed = true; fishing = false
            case "fishing", "/": fishing = true
            case "plain", "none": if !exposed && !fishing { v.value = 0 }
            default:
                guard let n = Int(w.filter(\.isNumber)), w.contains(where: \.isNumber), (0...1_000_000).contains(n) else { return nil }
                switch (exposed, fishing) {
                case (false, false): v.value = n
                case (false, true): v.fishing = n
                case (true, false): v.exposed = n
                case (true, true): v.exposedFishing = n
                }
                fishing = false
            }
        }
        return v.value >= 0 ? v : nil
    }
}

/// The hands added to one game: the sets chosen, highest first, and where the game's own hands
/// sit among them. Where two hands are the same, the higher one's name and score are used.
public struct HandChoice: Codable, Sendable, Equatable {
    public private(set) var sets: [HandSet]
    /// How many of the sets come before the game's own hands; nil leaves those out (for the
    /// games played from a sheet or a card).
    public private(set) var ownHandsAfter: Int?
    /// Told apart from every other choice, so that what is worked out from it can be kept.
    private(set) var stamp = UUID()

    public init(sets: [HandSet] = [], ownHandsAfter: Int? = nil) {
        self.sets = sets
        self.ownHandsAfter = ownHandsAfter.map { min(max($0, 0), sets.count) }
    }

    public static func == (a: HandChoice, b: HandChoice) -> Bool { a.sets == b.sets && a.ownHandsAfter == b.ownHandsAfter }

    public var isEmpty: Bool { sets.isEmpty && ownHandsAfter != nil }

    /// The sets by name, in order, with the game's own hands among them.
    public func order(own: String) -> [String] {
        var out = sets.map(\.name)
        if let at = ownHandsAfter { out.insert(own, at: at) }
        return out
    }
}

/// The hands in play in one game, worked out from the sets chosen for it.
public struct PlayedHands: Sendable {
    /// Every hand, the game's own and the added ones, in the order that settles a tie.
    public var hands: [AustralianHand]
    /// The added hands only.
    public var added: [AustralianHand] { hands.filter { !$0.isBuiltIn } }
    /// Hands of the chosen sets that are left out, with the reason: a name or the tiles are
    /// already in a set above, or the hand cannot be played under these rules.
    public var leftOut: [(name: String, set: String, why: String)] = []

    public func hand(_ id: Int) -> AustralianHand? { hands.first { $0.id == id } }
}

extension HandChoice {
    /// The sheet for a game under `rules`. `own` are the hands those rules come with, for the
    /// games that have a sheet of their own.
    /// `keep` are hands of its own a game never plays without (the Basic Hand): they stay,
    /// below everything else, when the rest are left out.
    public func played(rules: RuleSet, own: [AustralianHand], keep: [AustralianHand] = []) -> PlayedHands {
        HandCache.shared.played(self, rules: rules, own: own, keep: keep)
    }

    fileprivate func work(rules: RuleSet, own: [AustralianHand], keep: [AustralianHand]) -> PlayedHands {
        var out = PlayedHands(hands: [])
        var names = Set<String>()
        var nextID = AustralianHand.firstAddedID
        let size = rules.handSize + 1

        func key(_ name: String) -> String {
            name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }
        }
        func take(_ hand: AustralianHand, from set: String) {
            // One of the game's own that is already in its place.
            if hand.isBuiltIn, out.hands.contains(where: { $0.id == hand.id }) { return }
            if names.contains(key(hand.name)) {
                out.leftOut.append((hand.name, set, "A hand of this name is in a list above."))
                return
            }
            if let at = out.hands.firstIndex(where: { AustralianScorer.sameTiles($0, hand) }) {
                if key(out.hands[at].name) != key(hand.name), !out.hands[at].alsoCalled.contains(hand.name) {
                    out.hands[at].alsoCalled.append(hand.name)
                }
                out.leftOut.append((hand.name, set, "The same tiles as \(out.hands[at].name), which is in a list above."))
                return
            }
            names.insert(key(hand.name))
            out.hands.append(hand)
        }

        for at in 0...sets.count {
            if ownHandsAfter == at { for hand in own { take(hand, from: "") } }
            guard at < sets.count else { break }
            let set = sets[at]
            for hand in set.hands where hand.isOn {
                guard let value = hand.value(for: rules) else { continue }
                if hand.needsJokers != nil {
                    out.leftOut.append((hand.name, set.name, "It can be made only with jokers, which these rules do not have."))
                    continue
                }
                do {
                    // In the Australian game a worth of nothing is a hand with no value of its own.
                    let made = try AustralianHand(hand, value: rules == .australian && value.value == 0 ? nil : value,
                                                  set: set.name, id: nextID, size: size)
                    // A hand the game never plays without stays the game's own, in this place.
                    if let kept = keep.first(where: { AustralianScorer.sameTiles($0, made) }) {
                        take(kept, from: "")
                        // It takes its worth from the first list that gives it one, and is
                        // known by that list's name for it too.
                        if let at = out.hands.firstIndex(where: { $0.id == kept.id }), out.hands[at].value == nil, made.value != nil {
                            out.hands[at].value = made.value
                            if key(hand.name) != key(kept.name), !out.hands[at].alsoCalled.contains(hand.name) { out.hands[at].alsoCalled.append(hand.name) }
                            out.leftOut.append((hand.name, set.name, "\(kept.name) is always the game's own. It takes this hand's worth."))
                        } else {
                            out.leftOut.append((hand.name, set.name, "\(kept.name) is always the game's own."))
                        }
                        continue
                    }
                    nextID += 1
                    take(made, from: set.name)
                } catch let p as HandPattern.Problem {
                    out.leftOut.append((hand.name, set.name, p.message))
                } catch {
                    out.leftOut.append((hand.name, set.name, "The tiles cannot be read."))
                }
            }
        }
        if ownHandsAfter == nil {
            for hand in keep where !out.hands.contains(where: { $0.id == hand.id }) { take(hand, from: "") }
        }
        return out
    }
}

extension AustralianHand {
    /// A hand of a set, made ready to play. Throws if it is not `size` tiles, or cannot be made.
    init(_ hand: SetHand, value: HandValue?, set: String, id: Int, size: Int) throws {
        let patterns = try hand.patterns()
        // Where each way's readings end, for each seat they were worked out for.
        var ends: [[Int]] = []
        func variants(_ seat: Wind) throws -> [AustralianScorer.Variant] {
            var out: [AustralianScorer.Variant] = []
            var row: [Int] = []
            for p in patterns {
                if p.usesFlowers { throw HandPattern.Problem("This hand uses flowers, which these rules set aside.") }
                for reading in try p.readings(seat: seat) {
                    guard reading.size == size else {
                        throw HandPattern.Problem("This hand is \(reading.size) tiles, and these rules play with \(size).")
                    }
                    out.append(AustralianScorer.Variant(reading))
                }
                row.append(out.count)
            }
            ends.append(row)
            return out
        }
        let own = patterns.contains { $0.usesOwnWind }
        let bySeat = own ? try Wind.allCases.map(variants) : nil
        let plain = try bySeat?[0] ?? variants(.east)
        let all = bySeat?.flatMap { $0 } ?? plain
        self.init(id: id, name: hand.name, section: set, text: hand.note.isEmpty ? hand.words : hand.note,
                  exposure: hand.play == .concealed ? .concealed : hand.play == .pungs ? .pungs : .open,
                  variants: plain, mask: all.reduce(0) { $0 | $1.mask }, bySeat: bySeat)
        self.value = value
        self.selfDrawnOnly = hand.fromTheWall
        self.pattern = hand.tiles.joined(separator: " | ")
        // Written in more than one way, and said in the words of its tiles: each way can be
        // said alone, for the result of a hand to show the one that was made.
        if patterns.count > 1, hand.note.isEmpty {
            self.ways = patterns.map(\.words)
            self.wayEnds = ends
        }
    }
}

extension HandPattern {
    /// A hand of tiles that makes the pattern, as tile counts: the first that a search of
    /// every choice comes to. Nil if there is none, or the search was given up.
    func someHand(seat: Wind = .east) -> [Int]? {
        guard !usesFlowers, let readings = try? readings(seat: seat) else { return nil }
        var budget = 200_000
        for reading in readings {
            guard let found = AustralianScorer.anyHand(AustralianScorer.Variant(reading), budget: &budget) else { return nil }
            if let counts = found { return counts }
        }
        return nil
    }

    /// Whether jokers could make up what the tiles alone cannot, as the American game lets
    /// them: some way of listing the pattern as a line of a card can be held.
    var jokersMakeItUp: Bool {
        // Too many ways to list is taken as yes: nothing is refused that could not be checked.
        guard let lines = try? cardVariants(handID: 0, most: 6000) else { return true }
        return lines.contains(where: \.canBeHeld)
    }

    /// What stops the 136 ordinary tiles making this pattern, in a sentence, or nil if they
    /// can (or it cannot be told). A pattern with flowers in it is only ever a line of a card.
    var shortfall: String? {
        guard !usesFlowers else { return jokersMakeItUp ? nil : "Its groups need more of some tile than there is." }
        guard let readings = try? readings(), !readings.isEmpty else { return nil }
        var budget = 200_000
        for reading in readings {
            switch AustralianScorer.anyHand(AustralianScorer.Variant(reading), budget: &budget) {
            case .some(.some): return nil
            case .some(.none): continue
            case .none: return nil
            }
        }
        // Say which part asks for too much, where it is one part by itself.
        let said = partWords
        for (index, item) in items.enumerated() {
            guard case .choice(let count, _, let kind, _) = item, let pieces = try? HandPattern(items: [item]).readings().first?.pieces else { continue }
            let tiles = Set(pieces.flatMap { $0.options.flatMap { $0 } })
            // Each tile there are four of makes one pung or kong, two pairs, four single tiles.
            let most = tiles.count * (4 / kind.rawValue)
            guard count > most else { continue }
            let what = said.indices.contains(index) ? said[index] : "this part"
            let only = tiles.count == 1 ? "one tile" : "\(tiles.count) different tiles"
            return "“\(what.prefix(1).uppercased() + what.dropFirst())” has only \(only) to choose from, with four of each, which is not enough for \(count)."
        }
        return "Between them its parts need more than the four there are of some tile."
    }
}

extension CardVariant {
    /// Whether the tiles of an American set can make this line: four of each tile and eight
    /// flowers, with the eight jokers for what is missing from groups of three or more.
    var canBeHeld: Bool {
        var full = [Int](repeating: 4, count: 35)
        full[HandPattern.flowerFace] = 8
        guard let short = missing(counts: full, exposures: []) else { return false }
        return short.small == 0 && short.big <= 8
    }
}

extension AustralianScorer {
    /// A hand of tiles that makes one reading, as tile counts, found by trying every choice
    /// for its parts in turn. `.some(nil)` means there is none; nil means the search was
    /// given up, having used its `budget` of steps.
    static func anyHand(_ v: Variant, budget: inout Int) -> [Int]?? {
        var counts = [Int](repeating: 0, count: 34)
        var taken: [Int: Set<Int>] = [:]
        var steps = budget
        // The parts with fewest choices first, so that a dead end is met early.
        let order = v.parts.indices.sorted { v.parts[$0].options.count < v.parts[$1].options.count }

        func run(_ k: Int, _ last: Int) -> Bool {
            if k == v.run.count { return true }
            for suit in 0..<3 where suit != last {
                let t = suit * 9 + v.run[k] - 1
                guard counts[t] < 4 else { continue }
                counts[t] += 1
                if run(k + 1, suit) { return true }
                counts[t] -= 1
            }
            return false
        }
        func place(_ k: Int) -> Bool {
            if k == order.count { return run(0, -1) }
            let p = v.parts[order[k]]
            let distinct = p.group != 0 && !p.repeats
            for (i, option) in p.options.enumerated() {
                steps -= 1
                if steps < 0 { return false }
                if distinct && taken[p.group, default: []].contains(i) { continue }
                var fits = true
                for t in option where t < 34 {
                    counts[t] += 1
                    if counts[t] > 4 { fits = false }
                }
                if fits {
                    if distinct { taken[p.group, default: []].insert(i) }
                    if place(k + 1) { return true }
                    if distinct { taken[p.group]?.remove(i) }
                }
                for t in option where t < 34 { counts[t] -= 1 }
            }
            return false
        }
        let found = place(0)
        budget = max(steps, 0)
        if found { return .some(counts) }
        return steps < 0 ? nil : .some(nil)
    }
}

extension AustralianScorer.Variant {
    init(_ reading: HandPattern.Reading) {
        self.init(reading.pieces.map { p in
            AustralianScorer.Part(kind: p.kind == .pung ? .pung : p.kind == .chow ? .chow : .loose, options: p.options, group: p.group,
                                  repeats: p.repeats, word: p.word, ordered: p.ordered)
        }, run: reading.run)
    }
}

extension AustralianScorer {
    /// A complete hand of `hand`, picked at random among its readings, as tile counts. Nil if
    /// none turned up.
    static func sample(_ hand: AustralianHand, seat: Wind = .east, using rng: inout SeededRNG) -> [Int]? {
        let variants = hand.readings(seat)
        guard !variants.isEmpty else { return nil }
        for _ in 0..<40 {
            let v = variants[Int(rng.next() % UInt64(variants.count))]
            var counts = [Int](repeating: 0, count: 34)
            var taken: [Int: Set<Int>] = [:]
            var fits = true
            for p in v.parts {
                var pick = Int(rng.next() % UInt64(p.options.count))
                if p.group != 0 && !p.repeats {
                    // Parts that must differ: the next option not yet taken.
                    var tries = 0
                    while taken[p.group, default: []].contains(pick) && tries < p.options.count {
                        pick = (pick + 1) % p.options.count
                        tries += 1
                    }
                    if tries == p.options.count { fits = false; break }
                    taken[p.group, default: []].insert(pick)
                }
                for t in p.options[pick] { counts[t] += 1 }
            }
            var last = -1
            for r in v.run {
                var s = Int(rng.next() % 3)
                if s == last { s = (s + 1 + Int(rng.next() % 2)) % 3 }
                counts[s * 9 + r - 1] += 1
                last = s
            }
            if fits && counts.allSatisfy({ $0 <= 4 }) { return counts }
        }
        return nil
    }

    /// Whether two hands are the same tiles, however each was written: every hand that makes
    /// one makes the other. It is settled by trying hands of each against the other, a few to
    /// begin with (which tells nearly all different hands apart at once) and then many.
    public static func sameTiles(_ a: AustralianHand, _ b: AustralianHand) -> Bool {
        guard a.size == b.size, a.mask & b.mask != 0 else { return false }
        var rng = SeededRNG(seed: 20261227)
        func covers(_ x: AustralianHand, _ y: AustralianHand, _ n: Int) -> Bool {
            for _ in 0..<n {
                guard let counts = sample(x, using: &rng) else { return false }
                if reading(y, counts: counts, melds: []) == nil { return false }
            }
            return true
        }
        guard covers(a, b, 3), covers(b, a, 3) else { return false }
        return covers(a, b, 150) && covers(b, a, 150)
    }
}

extension HandChoice {
    /// American: the card a game with these sets is played from. The added hands are lines of
    /// it like any other, numbered after the game's own. Two lines are the same hand when
    /// they allow exactly the same fourteen tiles; the one in the higher set stands.
    public func playedCard() -> AmericanCard { HandCache.shared.card(self) }

    fileprivate func workCard() -> AmericanCard {
        let own = AmericanCard.standard
        var hands = own.hands
        var variants: [CardVariant] = []
        var off = Set<Int>()
        var leftOut: [(name: String, set: String, why: String)] = []
        var taken: [(title: String, key: Set<[CardGroup]>)] = []
        var names = Set<String>()
        let ownVariants = Dictionary(grouping: own.variants, by: \.handID)

        func key(_ list: [CardVariant]) -> Set<[CardGroup]> {
            Set(list.map { $0.groups.sorted { ($0.face, $0.count) < ($1.face, $1.count) } })
        }
        func fold(_ name: String) -> String {
            name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }
        }

        for at in 0...sets.count {
            if ownHandsAfter == at {
                for line in own.hands {
                    let list = ownVariants[line.id] ?? []
                    let k = key(list)
                    if let same = taken.first(where: { $0.key == k }) {
                        off.insert(line.id)
                        leftOut.append((line.category, "", "The same tiles as \(same.title), which is in a list above."))
                        continue
                    }
                    taken.append((line.category, k))
                    variants += list
                }
            }
            guard at < sets.count else { break }
            let set = sets[at]
            for hand in set.hands where hand.isOn {
                guard let value = hand.value(for: .american) else { continue }
                if names.contains(fold(hand.name)) {
                    leftOut.append((hand.name, set.name, "A hand of this name is in a list above."))
                    continue
                }
                do {
                    let patterns = try hand.patterns()
                    let id = hands.count
                    var list: [CardVariant] = []
                    for p in patterns { list += try p.cardVariants(handID: id) }
                    guard let first = list.first else { throw HandPattern.Problem("No tiles can make this hand.") }
                    let size = first.groups.reduce(0) { $0 + $1.count }
                    guard size == 14, list.allSatisfy({ $0.groups.reduce(0) { $0 + $1.count } == 14 }) else {
                        throw HandPattern.Problem("This hand is \(size) tiles, and these rules play with 14.")
                    }
                    let k = key(list)
                    if let same = taken.first(where: { $0.key == k }) {
                        leftOut.append((hand.name, set.name, "The same tiles as \(same.title), which is in a list above."))
                        continue
                    }
                    let printed = patterns.count == 1 ? patterns[0].cardNotation : nil
                    hands.append(CardHand(id: id, category: set.name, pattern: printed?.pattern ?? "", shift: printed?.slides ?? false,
                                          concealed: hand.play == .concealed, value: value.value,
                                          note: hand.note.isEmpty ? (printed == nil ? hand.words : "") : hand.note, name: hand.name))
                    names.insert(fold(hand.name))
                    taken.append((hand.name, k))
                    variants += list
                } catch let p as HandPattern.Problem {
                    leftOut.append((hand.name, set.name, p.message))
                } catch {
                    leftOut.append((hand.name, set.name, "The tiles cannot be read."))
                }
            }
        }
        if ownHandsAfter == nil { off.formUnion(own.hands.map(\.id)) }
        return AmericanCard(definition: CardDefinition(name: own.definition.name, hands: hands, pairsCategory: own.definition.pairsCategory),
                            variants: variants, off: off, leftOut: leftOut, ownCount: own.hands.count)
    }
}

/// Keeps the sheet worked out for each choice of sets, which is asked for at every turn.
final class HandCache: @unchecked Sendable {
    static let shared = HandCache()
    private let lock = NSLock()
    private var kept: [(stamp: UUID, rules: RuleSet, played: PlayedHands)] = []

    func played(_ choice: HandChoice, rules: RuleSet, own: [AustralianHand], keep: [AustralianHand]) -> PlayedHands {
        lock.lock()
        if let hit = kept.first(where: { $0.stamp == choice.stamp && $0.rules == rules }) {
            lock.unlock()
            return hit.played
        }
        lock.unlock()
        let played = choice.work(rules: rules, own: own, keep: keep)
        lock.lock()
        kept.append((choice.stamp, rules, played))
        if kept.count > 12 { kept.removeFirst() }
        lock.unlock()
        return played
    }

    private var sheets: [(stamp: UUID?, rules: RuleSet, minimum: Int, plain: Int?, hands: [AustralianHand])] = []

    /// The hands of `all` that can go out where a hand must be worth `minimum`, kept for the
    /// choice of sets they came from (or for the game's own hands, for none).
    func hands(_ all: [AustralianHand], of choice: HandChoice?, rules: RuleSet, atLeast minimum: Int, plain: Int?) -> [AustralianHand] {
        guard minimum > 0 else { return all }
        lock.lock()
        if let hit = sheets.first(where: { $0.stamp == choice?.stamp && $0.rules == rules && $0.minimum == minimum && $0.plain == plain }) {
            lock.unlock()
            return hit.hands
        }
        lock.unlock()
        let hands = all.played(atLeast: minimum, plain: plain)
        lock.lock()
        sheets.append((choice?.stamp, rules, minimum, plain, hands))
        if sheets.count > 8 { sheets.removeFirst() }
        lock.unlock()
        return hands
    }

    private var floored: [(stamp: UUID?, minimum: Int, card: AmericanCard)] = []

    /// The card for a choice of sets (or the game's own, for none) where a hand must be
    /// worth `minimum` to go out.
    func card(_ choice: HandChoice?, atLeast minimum: Int) -> AmericanCard {
        let whole = choice.map { card($0) } ?? .standard
        guard minimum > 0 else { return whole }
        lock.lock()
        if let hit = floored.first(where: { $0.stamp == choice?.stamp && $0.minimum == minimum }) {
            lock.unlock()
            return hit.card
        }
        lock.unlock()
        let card = whole.played(atLeast: minimum)
        lock.lock()
        floored.append((choice?.stamp, minimum, card))
        if floored.count > 6 { floored.removeFirst() }
        lock.unlock()
        return card
    }

    private var cards: [(stamp: UUID, card: AmericanCard)] = []

    func card(_ choice: HandChoice) -> AmericanCard {
        lock.lock()
        if let hit = cards.first(where: { $0.stamp == choice.stamp }) {
            lock.unlock()
            return hit.card
        }
        lock.unlock()
        let card = choice.workCard()
        lock.lock()
        cards.append((choice.stamp, card))
        if cards.count > 6 { cards.removeFirst() }
        lock.unlock()
        return card
    }
}
