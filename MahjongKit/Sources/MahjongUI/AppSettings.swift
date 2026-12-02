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

    public func stats(for rules: RuleSet) -> RuleStats { stored.stats[rules.rawValue] ?? RuleStats() }

    public func updateStats(for rules: RuleSet, _ change: (inout RuleStats) -> Void) {
        var s = stats(for: rules)
        change(&s)
        stored.stats[rules.rawValue] = s
        save()
    }

    public func resetStats() {
        stored.stats = [:]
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
