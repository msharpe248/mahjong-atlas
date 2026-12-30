import SwiftUI
import Observation

/// A colour stored as plain numbers so themes can live in JSON files.
public struct RGBA: Codable, Hashable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double

    public init(_ hex: UInt32, alpha: Double = 1) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
        a = alpha
    }

    public var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    public func opacity(_ o: Double) -> Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a * o) }
}

/// The look of the table: felt, panels and text.
public struct TableTheme: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var feltCenter: RGBA
    public var feltEdge: RGBA
    public var panel: RGBA
    public var text: RGBA
    public var secondaryText: RGBA
    public var accent: RGBA
    public var onAccent: RGBA
    /// The colour of buttons, switches and highlights on the app's plain pages and cards, which
    /// are white or black whatever the theme: a deep shade for the light ones and a brighter one
    /// for the dark. The accent will not do, being chosen to stand out on the felt. A pack may
    /// leave these out, and then has the app's own green.
    public var highlight: RGBA?
    public var highlightDark: RGBA?

    /// The highlight for a light or a dark page, whichever it is put on.
    public var highlightColor: Color {
        let light = highlight ?? Self.usualHighlight, dark = highlightDark ?? highlight ?? Self.usualHighlightDark
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { look in
            NSColor(look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark.color : light.color)
        })
        #else
        return Color(uiColor: UIColor { UIColor($0.userInterfaceStyle == .dark ? dark.color : light.color) })
        #endif
    }

    /// The same as `AccentColor` in the apps' asset catalogues.
    static let usualHighlight = RGBA(0x1F7A54), usualHighlightDark = RGBA(0x4AC78F)

    public static let jade = TableTheme(
        id: "jade", name: "Jade Felt", feltCenter: RGBA(0x2E7D5B), feltEdge: RGBA(0x14402F),
        panel: RGBA(0x0B261C, alpha: 0.55), text: RGBA(0xF4F1E6), secondaryText: RGBA(0xB9D3C5),
        accent: RGBA(0xF2C14E), onAccent: RGBA(0x2A2104),
        highlight: usualHighlight, highlightDark: usualHighlightDark)
    public static let midnight = TableTheme(
        id: "midnight", name: "Midnight", feltCenter: RGBA(0x243B63), feltEdge: RGBA(0x0D1729),
        panel: RGBA(0x060C18, alpha: 0.6), text: RGBA(0xEEF2FA), secondaryText: RGBA(0xA9B8D4),
        accent: RGBA(0x7FD1FF), onAccent: RGBA(0x04233A),
        highlight: RGBA(0x24599E), highlightDark: RGBA(0x4F9BE6))
    public static let rosewood = TableTheme(
        id: "rosewood", name: "Rosewood", feltCenter: RGBA(0x7A2E2A), feltEdge: RGBA(0x341110),
        panel: RGBA(0x1E0807, alpha: 0.6), text: RGBA(0xFBEFE3), secondaryText: RGBA(0xE0BFAF),
        accent: RGBA(0xF0C987), onAccent: RGBA(0x33200A),
        highlight: RGBA(0x8C322D), highlightDark: RGBA(0xD9786B))
    public static let sandstone = TableTheme(
        id: "sandstone", name: "Sandstone", feltCenter: RGBA(0xE9DFC8), feltEdge: RGBA(0xBFAE8A),
        panel: RGBA(0xFFFFFF, alpha: 0.6), text: RGBA(0x2B2418), secondaryText: RGBA(0x6B5E46),
        accent: RGBA(0x1F6F78), onAccent: RGBA(0xFFFFFF),
        highlight: RGBA(0x1F6F78), highlightDark: RGBA(0x3A9FAB))

    public static let builtIn: [TableTheme] = [.jade, .midnight, .rosewood, .sandstone]
}

/// Gives buttons, switches and highlights the colour of the theme in use. Put on the top of each
/// window and each sheet; what is inside asks for `.tint`, never `Color.accentColor`, which is
/// always the app's green (or, on a Mac, the colour chosen in System Settings).
private struct ThemeTint: ViewModifier {
    @Environment(AppModel.self) private var app
    func body(content: Content) -> some View { content.tint(app.theme.highlightColor) }
}

extension View {
    func themeTint() -> some View { modifier(ThemeTint()) }
}

/// The look of the tiles themselves. A "tile set" in the app is one of these.
public struct TileStyle: Codable, Identifiable, Hashable, Sendable {
    public enum Glyphs: String, Codable, Sendable {
        /// Chinese characters and the classic dot and bamboo patterns.
        case traditional
        /// Large numerals and letters, for players who are still learning the tiles.
        case simple
    }

    public var id: String
    public var name: String
    public var glyphs: Glyphs
    public var face: RGBA
    public var faceShade: RGBA
    public var back: RGBA
    public var backAccent: RGBA
    public var ink: RGBA
    public var red: RGBA
    public var green: RGBA
    public var blue: RGBA

    public static let ivory = TileStyle(
        id: "ivory", name: "Classic Ivory", glyphs: .traditional, face: RGBA(0xFBF7EA), faceShade: RGBA(0xEDE4CC),
        back: RGBA(0x1F7A54), backAccent: RGBA(0x2E9A6C), ink: RGBA(0x1D2A44), red: RGBA(0xC2272D),
        green: RGBA(0x1E8449), blue: RGBA(0x1F4E9C))
    public static let bone = TileStyle(
        id: "bone", name: "Bone & Bamboo", glyphs: .traditional, face: RGBA(0xF6EEDB), faceShade: RGBA(0xE4D6B4),
        back: RGBA(0xB9822F), backAccent: RGBA(0xD3A04E), ink: RGBA(0x2A2118), red: RGBA(0xB3261E),
        green: RGBA(0x2F7D32), blue: RGBA(0x27508F))
    public static let lacquer = TileStyle(
        id: "lacquer", name: "Night Lacquer", glyphs: .traditional, face: RGBA(0x23262E), faceShade: RGBA(0x15171C),
        back: RGBA(0x8E1B1B), backAccent: RGBA(0xB93030), ink: RGBA(0xF1EADA), red: RGBA(0xFF6B5E),
        green: RGBA(0x5FD08A), blue: RGBA(0x6FB3FF))
    public static let simple = TileStyle(
        id: "simple", name: "Easy Read", glyphs: .simple, face: RGBA(0xFFFFFF), faceShade: RGBA(0xEEF1F5),
        back: RGBA(0x2B5DA8), backAccent: RGBA(0x4A7FCC), ink: RGBA(0x1B1F27), red: RGBA(0xD0312D),
        green: RGBA(0x1E8E4A), blue: RGBA(0x2456B8))

    public static let builtIn: [TileStyle] = [.ivory, .bone, .lacquer, .simple]
}

/// A downloadable bundle of table themes and tile sets (a small JSON file).
public struct ThemePack: Codable, Sendable {
    public var name: String
    public var themes: [TableTheme]
    public var tileStyles: [TileStyle]
}

/// Built-in looks plus any packs found in the app's Application Support folder.
///
/// Version 1.0 does not offer a way to add a pack: the Settings screen for it, and the
/// download from a web address, were taken out so that the app needs no network access and
/// no access to the player's files. The loader stays so that packs can come back.
@MainActor @Observable
public final class ThemeStore {
    public private(set) var themes: [TableTheme] = TableTheme.builtIn
    public private(set) var tileStyles: [TileStyle] = TileStyle.builtIn
    public private(set) var packNames: [String] = []

    private let folder: URL

    public init(folder: URL? = nil) {
        let base = folder ?? (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory).appendingPathComponent("Mahjong/Packs", isDirectory: true)
        self.folder = base
        reload()
    }

    public func theme(_ id: String) -> TableTheme { themes.first { $0.id == id } ?? .jade }
    public func tileStyle(_ id: String) -> TileStyle { tileStyles.first { $0.id == id } ?? .ivory }

    private func reload() {
        var themes = TableTheme.builtIn
        var styles = TileStyle.builtIn
        var names: [String] = []
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file), let pack = try? JSONDecoder().decode(ThemePack.self, from: data) else { continue }
            names.append(pack.name)
            for t in pack.themes where !themes.contains(where: { $0.id == t.id }) { themes.append(t) }
            for s in pack.tileStyles where !styles.contains(where: { $0.id == s.id }) { styles.append(s) }
        }
        self.themes = themes
        self.tileStyles = styles
        self.packNames = names
    }

    /// Installs a pack from its JSON data. Returns the pack's name.
    @discardableResult
    public func install(_ data: Data) throws -> String {
        let pack = try JSONDecoder().decode(ThemePack.self, from: data)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let safe = pack.name.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }
        try data.write(to: folder.appendingPathComponent(String(safe) + ".json"), options: .atomic)
        reload()
        return pack.name
    }

    public func removeAllPacks() {
        try? FileManager.default.removeItem(at: folder)
        reload()
    }
}
