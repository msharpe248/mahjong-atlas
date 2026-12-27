import SwiftUI
import Observation
import MahjongCore

public enum GameSpeed: String, Codable, CaseIterable, Identifiable, Sendable {
    case relaxed, normal, fast

    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    /// Seconds a computer player takes over its turn.
    var botDelay: Double { self == .relaxed ? 1.2 : self == .normal ? 0.7 : 0.25 }
    /// Seconds an advanced player gets to call each discard before play moves on.
    var callWindow: Double { self == .relaxed ? 6 : self == .normal ? 4 : 2.5 }
}

/// How the discards are laid out in the middle of the table.
public enum DiscardStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    /// The latest (ten, or seven on a narrow screen) lie loose in the order thrown; earlier ones are sorted, one of each tile with a count.
    case tidy
    /// Every discard in one loose pile, in the order thrown.
    case pile
    /// Each player's discards in front of them.
    case byPlayer

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .tidy: "Tidy"
        case .pile: "Loose pile"
        case .byPlayer: "By player"
        }
    }
}

/// The voice a player's calls are said in, if they are said at all.
public enum CallVoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, female, male

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: "Silent"
        case .female: "Woman's voice"
        case .male: "Man's voice"
        }
    }

    var recorded: SoundPlayer.Voice? {
        switch self {
        case .none: nil
        case .female: .female
        case .male: .male
        }
    }

    /// You, then the three other players in the order they are named in New Game. The others'
    /// voices suit the names they start with (Mei, Arthur, Sofia); your own calls are silent
    /// until you choose a voice.
    public static let defaults: [CallVoice] = [.none, .female, .male, .female]
}

public struct RuleStats: Codable, Sendable, Equatable {
    public var handsPlayed = 0
    public var handsWon = 0
    public var wallGames = 0
    public var matchesPlayed = 0
    public var matchesWon = 0
    public var bestPoints = 0
    public var bestHand = ""
    public var totalScore = 0
}

/// One of the player's best winning hands under a rule set, kept with everything needed to
/// show it again: the tiles set by set and what each line scored.
public struct BestHand: Codable, Sendable, Identifiable, Equatable {
    public var id = UUID()
    public var date: Date
    public var rules: RuleSet
    /// What the hand was worth, in the rules' own unit, and what was collected for it.
    public var points: Int
    public var collected: Int
    public var headline: String
    public var sheet: HandSheet
    /// Who threw the winning tile, if anyone did.
    public var from: String?
    /// The game had hand lists added, or scored hands at values of the player's choosing: such
    /// hands are kept apart from the rest.
    public var withSets: Bool?

    public init(date: Date, rules: RuleSet, points: Int, collected: Int, headline: String, sheet: HandSheet, from: String?) {
        self.date = date
        self.rules = rules
        self.points = points
        self.collected = collected
        self.headline = headline
        self.sheet = sheet
        self.from = from
    }

    /// The hand `seat` won in `result`, if they did win it and its tiles were kept.
    public init?(winning result: HandResult, seat: Seat, rules: RuleSet, names: [String], date: Date = Date()) {
        guard let sheet = result.sheets?.first(where: { $0.seat == seat && $0.won }) else { return nil }
        self.init(date: date, rules: rules, points: sheet.value ?? result.points, collected: result.payments[seat],
                  headline: sheet.headline ?? result.headline, sheet: sheet,
                  from: result.loser.flatMap { names.indices.contains($0) ? names[$0] : nil })
    }

    /// How many hands are kept for each rule set.
    public static let kept = 10

    /// Whether this hand ranks above `other`: worth more, or collected more for the same
    /// worth. Between equals the earlier hand keeps its place.
    public func ranksAbove(_ other: BestHand) -> Bool {
        (points, collected) > (other.points, other.collected)
    }
}

/// Everything the player can configure, saved in UserDefaults.
@MainActor @Observable
public final class AppSettings {
    private struct Stored: Codable {
        var themeID = "jade"
        var tileStyleID = "ivory"
        var showIndices = false
        /// Superseded by `discardStyle`; still read so an earlier choice carries over.
        var separateDiscards = false
        var discardStyle = DiscardStyle.tidy
        var sound = true
        var spokenCalls = true
        var voices = CallVoice.defaults
        var haptics = true
        var speed = GameSpeed.normal
        var showHelper = true
        var autoSort = true
        var doubleTapToDiscard = true
        var advancedCalls = false
        var falseCallPenalty = false
        var config = MatchConfig(rules: .chinese)
        var stats: [String: RuleStats] = [:]
        var best: [String: [BestHand]] = [:]
        /// The hand lists chosen for each set of rules, by `RuleSet.rawValue`.
        var handPicks: [String: HandPick] = [:]

        init() {}

        /// Reads whatever was saved and keeps the default for anything missing, so settings and
        /// statistics survive an update that adds a new option.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
                (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
            }
            themeID = read(.themeID, themeID)
            tileStyleID = read(.tileStyleID, tileStyleID)
            showIndices = read(.showIndices, showIndices)
            separateDiscards = read(.separateDiscards, separateDiscards)
            discardStyle = read(.discardStyle, separateDiscards ? .byPlayer : .tidy)
            sound = read(.sound, sound)
            spokenCalls = read(.spokenCalls, spokenCalls)
            voices = read(.voices, voices)
            if voices.count != 4 { voices = CallVoice.defaults }
            haptics = read(.haptics, haptics)
            speed = read(.speed, speed)
            showHelper = read(.showHelper, showHelper)
            autoSort = read(.autoSort, autoSort)
            doubleTapToDiscard = read(.doubleTapToDiscard, doubleTapToDiscard)
            advancedCalls = read(.advancedCalls, advancedCalls)
            falseCallPenalty = read(.falseCallPenalty, falseCallPenalty)
            config = read(.config, config)
            stats = read(.stats, stats)
            best = read(.best, best)
            handPicks = read(.handPicks, handPicks)
        }
    }

    private var stored: Stored
    private let defaults: UserDefaults
    private static let key = "mahjong.settings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key), let s = try? JSONDecoder().decode(Stored.self, from: data) {
            stored = s
        } else {
            stored = Stored()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(stored) { defaults.set(data, forKey: Self.key) }
    }

    public var themeID: String { get { stored.themeID } set { stored.themeID = newValue; save() } }
    public var tileStyleID: String { get { stored.tileStyleID } set { stored.tileStyleID = newValue; save() } }
    /// English numbers on the suit tiles and N/E/S/W on the winds, in the corner of each tile.
    public var showIndices: Bool { get { stored.showIndices } set { stored.showIndices = newValue; save() } }
    /// How the discards are laid out on the table.
    public var discardStyle: DiscardStyle { get { stored.discardStyle } set { stored.discardStyle = newValue; save() } }
    public var sound: Bool { get { stored.sound } set { stored.sound = newValue; save() } }
    /// The players say their calls aloud (when sound effects are on).
    public var spokenCalls: Bool { get { stored.spokenCalls } set { stored.spokenCalls = newValue; save() } }
    /// The voice of each player, counted round the table from you: 0 is you, 1 the player on
    /// your right, 2 the player opposite, 3 the player on your left.
    public func voice(_ player: Int) -> CallVoice { stored.voices.indices.contains(player) ? stored.voices[player] : .none }
    public func setVoice(_ voice: CallVoice, for player: Int) {
        guard stored.voices.indices.contains(player) else { return }
        stored.voices[player] = voice
        save()
    }
    public var haptics: Bool { get { stored.haptics } set { stored.haptics = newValue; save() } }
    public var speed: GameSpeed { get { stored.speed } set { stored.speed = newValue; save() } }
    /// Show the "closest hands" strip above your tiles.
    public var showHelper: Bool { get { stored.showHelper } set { stored.showHelper = newValue; save() } }
    public var autoSort: Bool { get { stored.autoSort } set { stored.autoSort = newValue; save() } }
    /// Double-tapping a raised tile discards it.
    public var doubleTapToDiscard: Bool { get { stored.doubleTapToDiscard } set { stored.doubleTapToDiscard = newValue; save() } }
    /// Advanced play: the game never points out a chow, pung, kong or mahjong. The player has
    /// to spot it and call it.
    public var advancedCalls: Bool { get { stored.advancedCalls } set { stored.advancedCalls = newValue; save() } }
    /// Advanced play: a call that cannot be made costs points.
    public var falseCallPenalty: Bool { get { stored.falseCallPenalty } set { stored.falseCallPenalty = newValue; save() } }
    /// The set-up used for the most recent match, offered again next time.
    public var config: MatchConfig { get { stored.config } set { stored.config = newValue; save() } }

    /// The hand lists last chosen for `rules`.
    public func handPick(for rules: RuleSet) -> HandPick { stored.handPicks[rules.rawValue] ?? HandPick() }

    public func setHandPick(_ pick: HandPick, for rules: RuleSet) {
        stored.handPicks[rules.rawValue] = pick.isUsual ? nil : pick
        save()
    }

    /// Games with hand lists added are counted apart from the rest, under their own heading:
    /// their hands are worth whatever the sets say, which would swamp the others.
    private static func key(_ rules: RuleSet, _ withSets: Bool) -> String { rules.rawValue + (withSets ? "+sets" : "") }

    public func stats(for rules: RuleSet, withSets: Bool = false) -> RuleStats { stored.stats[Self.key(rules, withSets)] ?? RuleStats() }

    public func updateStats(for rules: RuleSet, withSets: Bool = false, _ change: (inout RuleStats) -> Void) {
        var s = stats(for: rules, withSets: withSets)
        change(&s)
        stored.stats[Self.key(rules, withSets)] = s
        save()
    }

    /// The player's best winning hands under `rules`, best first.
    public func bestHands(for rules: RuleSet, withSets: Bool = false) -> [BestHand] { stored.best[Self.key(rules, withSets)] ?? [] }

    /// Puts a winning hand among the best if it belongs there, and drops whatever falls off the end.
    public func recordBest(_ hand: BestHand) {
        let apart = hand.withSets == true
        var list = bestHands(for: hand.rules, withSets: apart)
        let place = list.firstIndex { hand.ranksAbove($0) } ?? list.count
        guard place < BestHand.kept else { return }
        list.insert(hand, at: place)
        stored.best[Self.key(hand.rules, apart)] = Array(list.prefix(BestHand.kept))
        save()
    }

    /// Clears the statistics and the best hands.
    public func resetStats() {
        stored.stats = [:]
        stored.best = [:]
        save()
    }
}

/// Saves the match in progress so it can be resumed after the app is closed.
enum MatchStore {
    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Mahjong/match.json")
    }

    static func save(_ match: Match) {
        guard let data = try? JSONEncoder().encode(match) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    static func load() -> Match? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Match.self, from: data)
    }

    static func clear() { try? FileManager.default.removeItem(at: url) }
}
