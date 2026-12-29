import SwiftUI
import Observation
import MahjongCore

/// The player's own hand lists, kept on the device, beside the ones the game comes with.
@MainActor @Observable
public final class HandSetLibrary {
    /// The sets the player has made, pasted in or copied, in the order they were added.
    public private(set) var mine: [HandSet]
    /// Whether changes are written to disk. A demo or a test starts empty and saves nothing.
    let saves: Bool

    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Mahjong/handsets.json")
    }

    public init(saves: Bool = true) {
        self.saves = saves
        if saves, let data = try? Data(contentsOf: Self.url), let sets = try? JSONDecoder().decode([HandSet].self, from: data) {
            mine = sets
        } else {
            mine = []
        }
    }

    /// Every list there is to add to a game: the ones the game comes with, then the player's own.
    public var all: [HandSet] { HandSet.builtIn + mine }

    /// Any list by its identity, the games' own hands among them.
    public func set(_ id: String) -> HandSet? { (all + HandSet.gamesOwn).first { $0.id == id } }

    private func write() {
        guard saves, let data = try? JSONEncoder().encode(mine) else { return }
        try? FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: Self.url, options: .atomic)
    }

    /// Adds a set, or replaces the one with the same identity. The sets the game comes with
    /// cannot be changed.
    public func save(_ set: HandSet) {
        guard !set.isBuiltIn else { return }
        if let at = mine.firstIndex(where: { $0.id == set.id }) { mine[at] = set } else { mine.append(set) }
        write()
    }

    public func remove(_ id: String) {
        mine.removeAll { $0.id == id }
        write()
    }

    /// A name no other set has: the name itself, or with a number after it.
    public func freeName(_ name: String) -> String {
        let taken = Set((all + HandSet.gamesOwn).map { $0.name.lowercased() })
        guard taken.contains(name.lowercased()) else { return name }
        var n = 2
        while taken.contains("\(name) \(n)".lowercased()) { n += 1 }
        return "\(name) \(n)"
    }

    /// A copy of a set that can be changed, added to the player's own.
    @discardableResult
    public func copy(_ set: HandSet) -> HandSet {
        var made = HandSet(name: freeName(set.name + " copy"), about: set.about, hands: set.hands, minimums: set.minimums)
        for i in made.hands.indices { made.hands[i].id = UUID() }
        save(made)
        return made
    }

    /// A new, empty set.
    @discardableResult
    public func new() -> HandSet {
        let made = HandSet(name: freeName("My hands"))
        save(made)
        return made
    }

    /// Reads a set from pasted text and adds it. Throws what is wrong with the text.
    @discardableResult
    public func add(text: String) throws -> HandSet {
        var made = try HandSet(text: text)
        made.name = freeName(made.name)
        save(made)
        return made
    }
}

/// The sets chosen for one set of rules, remembered between games: which are switched on, in
/// what order, and whether the game's own hands are played.
public struct HandPick: Codable, Equatable, Sendable {
    /// Stands for the game's own hands in `order`.
    public static let own = "own"

    /// The sets switched on, highest first, with `HandPick.own` among them.
    public var order: [String] = [HandPick.own]
    /// Whether the game's own hands are played. They can be left out only where the game is
    /// played from a sheet or a card.
    public var ownOn = true

    public init() {}

    public var isUsual: Bool { self == HandPick() }

    /// The choice to deal with, or nil for the game as it comes.
    public func choice(from library: [HandSet], rules: RuleSet) -> HandChoice? {
        var sets: [HandSet] = []
        var ownAfter: Int?
        for id in order {
            if id == HandPick.own {
                ownAfter = sets.count
            } else if let set = library.first(where: { $0.id == id }), set.count(for: rules) > 0 {
                sets.append(set)
            }
        }
        let keepsOwn = ownOn || !rules.playsFromASheet
        guard !sets.isEmpty else { return nil }
        return HandChoice(sets: sets, ownHandsAfter: keepsOwn ? ownAfter ?? sets.count : nil)
    }
}

extension RuleSet {
    /// The games in which a hand must be one of a list: the Australian sheet, the American
    /// card. Only there can the game's own hands be left out.
    public var playsFromASheet: Bool { self == .australian || self == .american }
}
